// "Đã uống" trên thông báo ghi ngay, không mở app (đặc tả notification-log-dose): use case, đúng ngày của lần nhắc, app
// đang chạy, ghi nền khi app đã đóng.
import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/config/reminder_log_worker.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/domain/ul_seen.dart';
import 'package:wholewell/domain/use_cases/log_reminder_doses_use_case.dart';
import 'package:wholewell/ui/schedule/view_models/reminder_confirm_view_model.dart';

import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import 'helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);
const _evening = 21 * 60 + 15;
final _now = DateTime(2026, 12, 4, 21, 15, 30);

const _magnesium = IngredientDraft(
  nutrientId: 'magnesium',
  form: 'unknown',
  amountPerServing: 400,
  unit: 'mg',
  labelAmount: 400,
  labelUnit: 'mg',
  origin: IngredientOrigin.manual,
  confirmed: true,
);

Future<AppBootstrap> _ready(FakeNotificationService notifications) async {
  final s = testApp(notifications: notifications);
  addTearDown(s.dispose);
  await s.start();
  await s.completeFirstConsent(ageYears: 30, caution: false);
  await s.saveOnboardingBodyProfile(_profile);
  await s.grantNotificationConsent('notif-1');
  return s;
}

Future<({int product, int schedule})> _scheduled(
  AppBootstrap s,
  String name, {
  int minutes = _evening,
  List<IngredientDraft> ingredients = const [],
  String? expiry,
  String validFrom = '2026-12-01',
}) async {
  final product = await s.createProductWithIngredientsAndBox(
    name: name,
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: ingredients,
    initialBoxRemaining: 30,
    initialBoxExpiryMonth: expiry,
  );
  return (product: product, schedule: await s.addSchedule(product, minutes, 1, validFrom: validFrom));
}

ReminderLogRequest _request(List<int> ids, {String? day, int minutes = _evening, DateTime? at, Duration? limit}) {
  final tappedAt = at ?? _now;
  return ReminderLogRequest(
    id: 1,
    day: day ?? dayKey(tappedAt),
    timeOfDayMinutes: minutes,
    scheduleIds: ids,
    tappedAt: tappedAt,
    deadline: tappedAt.add(limit ?? const Duration(seconds: 8)),
  );
}

LogReminderDosesUseCase _useCase(AppBootstrap s, FakeNotificationService n, {DateTime? now}) => LogReminderDosesUseCase(
  schedules: s.scheduleRepository,
  doses: s.supplementDoseRepository,
  notifications: n,
  now: () => now ?? _now,
);

Future<double> _remaining(AppBootstrap s, int product) async =>
    (await s.journal.productDetail(product)).boxes.single.remaining;

/// Đã ghi, thông báo của giờ nhắc báo [count] lần vừa ghi (0: không báo).
ReminderLogOutcome _logged(int count) => (result: ReminderLogResult.logged, confirmCount: count);

const ReminderLogOutcome _nothing = (result: ReminderLogResult.nothingToLog, confirmCount: 0);
const ReminderLogOutcome _needsChoice = (result: ReminderLogResult.needsExpiredChoice, confirmCount: 0);

void main() {
  group('ghi từ nút "Đã uống"', () {
    test('hai loại cùng giờ: ghi cả hai đúng giờ lịch, trừ kho, báo chuông các lịch đã đánh dấu', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15');
      final vitC = await _scheduled(s, 'Vitamin C');

      expect(await _useCase(s, n).log(_request([zinc.schedule, vitC.schedule])), _logged(2));

      final doses = await s.journal.dosesOn('2026-12-04');
      expect(doses.map((d) => d.productId), unorderedEquals([zinc.product, vitC.product]));
      expect(doses.map((d) => d.at).toSet(), {DateTime(2026, 12, 4, 21, 15)});
      expect(await _remaining(s, zinc.product), 29);
      expect(await _remaining(s, vitC.product), 29);
      expect(n.handled?.day, '2026-12-04');
      expect(n.handled?.scheduleIds, [zinc.schedule, vitC.schedule]);
      expect(n.ulAlertCount, 0);
    });

    test('chỉ ghi lịch trên thông báo, lịch đã đánh dấu thì không ghi thêm', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15');
      final other = await _scheduled(s, 'Vitamin C');
      final useCase = _useCase(s, n);

      expect(await useCase.log(_request([zinc.schedule])), _logged(1));
      expect(await useCase.log(_request([zinc.schedule])), _nothing);

      expect((await s.journal.dosesOn('2026-12-04')).single.productId, zinc.product);
      expect(await _remaining(s, other.product), 30);
    });

    test('sản phẩm đã xóa hẳn khi thông báo còn trên màn: không ghi, không lỗi; loại khác cùng giờ vẫn ghi', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15');
      final vitC = await _scheduled(s, 'Vitamin C');
      await s.journal.deleteProduct(zinc.product);
      final useCase = _useCase(s, n);

      expect(await useCase.log(_request([zinc.schedule])), _nothing);
      expect(await s.journal.dosesOn('2026-12-04'), isEmpty);
      expect(await useCase.log(_request([zinc.schedule, vitC.schedule])), _logged(1));
    });

    test('đã đánh dấu bớt trong app: số trên thông báo xác nhận là số vừa ghi', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15');
      final vitC = await _scheduled(s, 'Vitamin C');
      final useCase = _useCase(s, n);
      await useCase.log(_request([zinc.schedule]));

      // Nút trên thông báo vẫn là "Đã uống cả 2".
      expect(await useCase.log(_request([zinc.schedule, vitC.schedule])), _logged(1));
    });

    test('một sản phẩm chỉ còn hộp hết hạn: không ghi loại nào', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15');
      final old = await _scheduled(s, 'Sắt', expiry: '2026-11');

      expect(await _useCase(s, n).log(_request([zinc.schedule, old.schedule])), _needsChoice);

      expect(await s.journal.dosesOn('2026-12-04'), isEmpty);
      expect(await _remaining(s, zinc.product), 30);
      expect(n.handled, isNull);
    });

    test('lần ghi làm vượt giới hạn an toàn: thông báo chung kèm dòng đã ghi, chất đó vẫn là chưa đọc', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final mg = await _scheduled(s, 'Magie Cao', ingredients: const [_magnesium]);

      // Đồng hồ trùng ngày ghi: chỉ lần ghi của hôm nay mới có thể bị ghi "đã đọc".
      final result = await withClock(Clock.fixed(_now), () => _useCase(s, n).log(_request([mg.schedule])));

      // Vẫn báo số lần vừa ghi để phần Android hiện Toast "Đã đánh dấu đã uống", kể cả khi có thông báo chung.
      expect(result, _logged(1));
      expect(n.ulAlertCount, 1);
      expect(n.ulAlertSaysLogged, isTrue);
      // Không có bảng phản hồi nên người dùng chưa thấy chất nào: thẻ và huy hiệu chuông ở Hôm nay phải còn.
      final seen = await s.journal.getUiState(UiStateKeys.seenUlNutrients);
      expect(seenUlIdsFor(seen, '2026-12-04'), isEmpty);
    });

    test('không gửi được thông báo chung: vẫn xác nhận đã ghi trên thông báo nhắc', () async {
      final n = FakeNotificationService()..ulAlertFails = true;
      final s = await _ready(n);
      final mg = await _scheduled(s, 'Magie Cao', ingredients: const [_magnesium]);

      expect(await withClock(Clock.fixed(_now), () => _useCase(s, n).log(_request([mg.schedule]))), _logged(1));
      expect(await s.journal.dosesOn('2026-12-04'), hasLength(1));
    });

    test('đã đọc, xóa lần ghi rồi vượt lại qua nút trên thông báo: chất đó thành chưa đọc', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final mg = await _scheduled(s, 'Magie Cao', ingredients: const [_magnesium]);
      // Hôm nay đã đọc magie (vd. bảng sau khi ghi) rồi xóa lần ghi đó: dấu còn lại, magie chưa vượt.
      await s.journal.setUiState(UiStateKeys.seenUlNutrients, encodeSeenUl('2026-12-04', const ['magnesium', 'zinc']));

      final result = await withClock(Clock.fixed(_now), () => _useCase(s, n).log(_request([mg.schedule])));

      expect(result.result, ReminderLogResult.logged);
      final seen = await s.journal.getUiState(UiStateKeys.seenUlNutrients);
      expect(seenUlIdsFor(seen, '2026-12-04'), {'zinc'}, reason: 'chỉ bỏ dấu của chất vượt lại');
    });

    test('chất đã đọc đang vượt, ghi thêm qua nút trên thông báo: vẫn là đã đọc', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final first = await _scheduled(s, 'Magie Cao', minutes: 8 * 60, ingredients: const [_magnesium]);
      final second = await _scheduled(s, 'Magie Tối', ingredients: const [_magnesium]);

      await withClock(Clock.fixed(_now), () async {
        // Ghi trong app, có bảng phản hồi: magie mới vượt tính là đã đọc.
        final schedules = (await s.scheduleRepository.readDay('2026-12-04')).schedules;
        await s.supplementDoseRepository.recordScheduledDoses(
          items: [(schedule: schedules.singleWhere((x) => x.id == first.schedule), day: '2026-12-04')],
          at: DateTime(2026, 12, 4, 8),
        );
        await _useCase(s, n).log(_request([second.schedule]));
      });

      final seen = await s.journal.getUiState(UiStateKeys.seenUlNutrients);
      expect(seenUlIdsFor(seen, '2026-12-04'), {'magnesium'}, reason: 'tăng thêm không báo lại (alerts-improve-1, D)');
    });

    test('quá hạn xử lý: không ghi', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15');
      final late = _useCase(s, n, now: _now.add(const Duration(seconds: 9)));

      expect(await late.log(_request([zinc.schedule])), reminderLogFailed);
      expect(await s.journal.dosesOn('2026-12-04'), isEmpty);
    });

    test('ghi lỗi: báo chưa ghi được', () async {
      final doses = FakeSupplementDoseRepository()..outcomes.add(Result.error(Exception('hỏng')));
      final schedules = FakeScheduleRepository()
        ..setDay('2026-12-04', (
          schedules: const [Schedule(1, 4, _evening, 1, '2026-12-01', null)],
          occurrences: const [],
        ));
      final useCase = LogReminderDosesUseCase(
        schedules: schedules,
        doses: doses,
        notifications: FakeNotificationService(),
        now: () => _now,
      );

      expect(await useCase.log(_request([1])), reminderLogFailed);
    });

    test('bấm sau nửa đêm: ghi vào lần của hôm qua, lần tối nay vẫn được nhắc', () async {
      final n = FakeNotificationService();
      final s = await _ready(n);
      final zinc = await _scheduled(s, 'Kẽm 15', minutes: 23 * 60);
      final tap = DateTime(2026, 12, 5, 0, 30);

      expect(
        await _useCase(s, n, now: tap).log(_request([zinc.schedule], day: '2026-12-04', minutes: 23 * 60, at: tap)),
        _logged(1),
      );

      expect((await s.journal.occurrencesOn('2026-12-04')).single.status, OccurrenceStatus.taken);
      expect(await s.journal.occurrencesOn('2026-12-05'), isEmpty);
      expect((await s.journal.dosesOn('2026-12-04')).single.at, DateTime(2026, 12, 4, 23));
      expect(await s.journal.dosesOn('2026-12-05'), isEmpty);
      expect(n.handled?.day, '2026-12-05');
      expect(n.handled?.scheduleIds, isEmpty);
    });
  });

  group('ngày của lần nhắc', () {
    test('thông báo không mang ngày: giờ nhắc chưa tới trong hôm nay thì là hôm qua', () {
      expect(reminderDayFor(DateTime(2026, 12, 5, 0, 30), 23 * 60), '2026-12-04');
      expect(reminderDayFor(DateTime(2026, 12, 4, 23), 23 * 60), '2026-12-04');
      expect(reminderDayFor(DateTime(2026, 12, 4, 8, 5), 8 * 60), '2026-12-04');
      expect(reminderDayFor(DateTime(2027, 1, 1, 0, 5), 22 * 60), '2026-12-31');
    });

    for (final day in [null, '2026-11-29']) {
      test(
        'bảng Đến giờ uống lúc 00:30 (${day == null ? 'không mang ngày' : 'mang ngày'}) ghi lần của hôm qua',
        () async {
          const schedule = Schedule(1, 4, 23 * 60, 1, '2026-11-01', null);
          final schedules = FakeScheduleRepository()
            ..setDay('2026-11-29', (schedules: const [schedule], occurrences: const []))
            ..setDay('2026-11-30', (schedules: const [schedule], occurrences: const []));
          final vm = ReminderConfirmViewModel(
            schedules: schedules,
            supplements: FakeSupplementRepository((products: const [], ingredients: const {})),
            journalDay: FakeJournalDayRepository(),
            doses: FakeSupplementDoseRepository(),
            pack: testPack,
            timeOfDay: 23 * 60,
            scheduleIds: const [1],
            day: day,
            now: () => DateTime(2026, 11, 30, 0, 30),
          );
          addTearDown(vm.dispose);

          await vm.load.execute();

          expect(vm.items.single.day, '2026-11-29');
        },
      );
    }
  });

  testWidgets('app đang chạy: ghi ngay yêu cầu đang chờ và yêu cầu mới, không mở bảng', (tester) async {
    final n = FakeNotificationService();
    final s = await _ready(n);
    final today = dayKey(clock.now());
    final zinc = await _scheduled(s, 'Kẽm 15', validFrom: today);
    final vitC = await _scheduled(s, 'Vitamin C', minutes: _evening + 15, validFrom: today);
    n.logRequests.add(_request([zinc.schedule], at: clock.now()));

    await pumpWholeWellApp(tester, s);
    await tester.pumpAndSettle();
    expect(n.completedLogs, [(id: 1, result: ReminderLogResult.logged, confirmCount: 1)]);

    n.emitLogRequest(_request([vitC.schedule], minutes: _evening + 15, at: clock.now()));
    await tester.pumpAndSettle();

    expect(n.completedLogs, hasLength(2));
    expect(await s.journal.occurrencesOn(today), hasLength(2));
    expect(find.textContaining('Đến giờ uống'), findsNothing);
  });

  group('app đã đóng', () {
    late Directory dir;
    final keys = FakeSecureKeyStore();
    DbOpener opener() =>
        DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);

    setUp(() => dir = Directory.systemTemp.createTempSync('ww_reminder_log_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('mở CSDL mã hóa, ghi, đóng rồi báo hết việc', () async {
      final now = clock.now();
      final today = dayKey(now);
      final created = await opener().createNew(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
      ) as Opened;
      final journal = created.repository;
      await journal.saveProfile(_profile);
      final product = await journal.addProduct('Kẽm 15', CountUnit.tablet, 1);
      await journal.addBox(product, 30);
      final schedule = await journal.addSchedule(product, _evening, 1, validFrom: today);
      await journal.close();
      final n = FakeNotificationService()..logRequests.add(_request([schedule], at: now));

      await runReminderLogWorker(
        notifications: n,
        loadPack: () async => testPack,
        createDb: () async => DriftJournalDbService(opener()),
      );

      expect(n.completedLogs, [(id: 1, result: ReminderLogResult.logged, confirmCount: 1)]);
      expect(n.finishedBackgroundLogs, 1);
      final reopened = await opener().open() as Opened;
      expect((await reopened.repository.occurrencesOn(today)).single.status, OccurrenceStatus.taken);
      await reopened.repository.close();
    });

    test('không mở được CSDL: mọi yêu cầu báo chưa ghi được', () async {
      final n = FakeNotificationService()..logRequests.add(_request([1], at: clock.now()));

      await runReminderLogWorker(
        notifications: n,
        loadPack: () async => testPack,
        createDb: () async => MemoryJournalDbService(),
      );

      expect(n.completedLogs, [(id: 1, result: ReminderLogResult.failed, confirmCount: 0)]);
      expect(n.finishedBackgroundLogs, 1);
    });

    test('mở app lúc đang ghi nền: chờ ghi xong mới mở CSDL', () async {
      final n = FakeNotificationService()..backgroundLog = Completer<void>();
      final reads = keys.reads;
      final s = testAppWithOpener(opener(), notifications: n);
      addTearDown(s.dispose);

      final starting = s.start();
      await pumpEventQueue();
      expect(keys.reads, reads);
      n.backgroundLog!.complete();
      await starting;

      expect(keys.reads, greaterThan(reads));
    });

    test('ReminderConfirmViewModel phân biệt đúng Uống sớm, Đến giờ uống và Chưa đánh dấu', () {
      final n = FakeNotificationService();
      final s = testApp(notifications: n);
      addTearDown(s.dispose);
      ReminderConfirmViewModel makeAt(DateTime at) => ReminderConfirmViewModel(
        schedules: s.scheduleRepository,
        supplements: s.supplementRepository,
        journalDay: s.journalDayRepository,
        doses: s.supplementDoseRepository,
        pack: testPack,
        timeOfDay: 7 * 60,
        day: '2026-12-19',
        now: () => at,
      );
      final early = makeAt(DateTime(2026, 12, 19, 6, 59));
      addTearDown(early.dispose);
      expect((early.isEarly, early.isOverdue), (true, false));

      final due = makeAt(DateTime(2026, 12, 19, 7, 0));
      addTearDown(due.dispose);
      expect((due.isEarly, due.isOverdue), (false, false));

      final stillDue = makeAt(DateTime(2026, 12, 19, 9, 0));
      addTearDown(stillDue.dispose);
      expect((stillDue.isEarly, stillDue.isOverdue), (false, false));

      final overdue = makeAt(DateTime(2026, 12, 19, 9, 1));
      addTearDown(overdue.dispose);
      expect((overdue.isEarly, overdue.isOverdue), (false, true));
    });
  });
}
