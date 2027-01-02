// Nhắc uống nước (docs/specs/water-schedule.md, PR 3): app báo phần Android các giờ và dấu hôm nay; nút "Đã uống" trên
// thông báo ghi đúng giờ, đúng lượng khi app đang chạy và khi app đã đóng; máy chưa cho nhắc đúng giờ thì có thẻ báo.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/config/reminder_log_worker.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/water_schedule_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/domain/use_cases/log_reminder_doses_use_case.dart' show reminderLogFailed;
import 'package:wholewell/domain/use_cases/log_reminder_water_use_case.dart';
import 'package:wholewell/ui/water/view_models/water_schedule_view_model.dart';
import 'package:wholewell/ui/water/widgets/water_schedule_screen.dart';

import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _day = '2026-12-10';

/// 12:05 ngày 10/12/2026.
final _noon = DateTime(2026, 12, 10, 12, 5);

List<WaterSlotInput> _every2h() => [for (var t = 7 * 60; t <= 21 * 60; t += 120) (timeOfDay: t, ml: 250)];

ReminderLogRequest _request(int slotId, DateTime tappedAt, {String day = _day, int id = 1, int minutes = 660}) =>
    ReminderLogRequest(
      id: id,
      day: day,
      timeOfDayMinutes: minutes,
      scheduleIds: const [],
      tappedAt: tappedAt,
      deadline: tappedAt.add(const Duration(seconds: 8)),
      waterSlotId: slotId,
    );

Future<AppBootstrap> _ready(FakeNotificationService notifications) async {
  final state = testApp(repo: memoryJournalRepository(), notifications: notifications);
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  group('ghi từ nút "Đã uống"', () {
    late DriftJournalRepository journal;
    late LogReminderWaterUseCase useCase;
    var now = _noon;

    setUp(() async {
      now = _noon;
      journal = memoryJournalRepository();
      addTearDown(journal.close);
      useCase = LogReminderWaterUseCase(
        water: CachedWaterScheduleRepository(MemoryJournalDbService(journal)),
        now: () => now,
      );
      await journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
    });

    Future<int> slotAt(int timeOfDay) async =>
        (await journal.waterSchedule())!.slots.firstWhere((s) => s.timeOfDay == timeOfDay).id;

    test('ghi lượng của giờ đúng giờ hẹn, đánh dấu ngày của lần nhắc; bấm lại không ghi thêm', () async {
      final slot = await slotAt(660);
      final done = await useCase.log(_request(slot, _noon));
      expect(done, (result: ReminderLogResult.logged, confirmCount: 1));
      final water = (await journal.waterOn(_day)).single;
      expect((water.ml, water.at), (250, DateTime(2026, 12, 10, 11)));
      expect((await journal.waterOccurrencesOn(_day)).single.slotId, slot);
      expect(
        (await useCase.log(_request(slot, _noon))).result,
        ReminderLogResult.nothingToLog,
        reason: 'đã đánh dấu trong app hay bấm hai lần',
      );
      expect(await journal.waterOn(_day), hasLength(1));
    });

    test('bấm sau nửa đêm: dấu và nước đều thuộc giờ của hôm qua', () async {
      final slot = await slotAt(1260);
      now = DateTime(2026, 12, 11, 0, 20);
      final done = await useCase.log(_request(slot, now, minutes: 1260));
      expect(done.result, ReminderLogResult.logged);
      expect((await journal.waterOccurrencesOn(_day)).single.slotId, slot);
      expect((await journal.waterOn(_day)).single.at, DateTime(2026, 12, 10, 21));
      expect(await journal.waterOn('2026-12-11'), isEmpty);
    });

    test('quá hạn, giờ đã bỏ, thiếu mã giờ: chưa ghi được, không ném lỗi', () async {
      final slot = await slotAt(660);
      now = _noon.add(const Duration(seconds: 9));
      expect(await useCase.log(_request(slot, _noon)), reminderLogFailed);
      now = _noon;
      await journal.removeWaterSlot(slot);
      expect(await useCase.log(_request(slot, _noon)), reminderLogFailed);
      final none = ReminderLogRequest(
        id: 1,
        day: _day,
        timeOfDayMinutes: 660,
        scheduleIds: const [],
        tappedAt: _noon,
        deadline: _noon.add(const Duration(seconds: 8)),
      );
      expect(await useCase.log(none), reminderLogFailed);
      expect(await journal.waterOn(_day), isEmpty);
    });
  });

  testWidgets(
    'app báo phần Android: các giờ, lượng, giờ đã đánh dấu hôm nay; tắt thì hủy; chưa đồng ý thì không nhắc',
    (tester) async {
      await withClock(Clock.fixed(_noon), () async {
        final n = FakeNotificationService();
        final state = await _ready(n);
        await state.journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        expect(n.water?.enabled, isFalse, reason: 'chưa bật nhắc giờ');

        await state.grantNotificationConsent('notif-1');
        await tester.pumpAndSettle();
        final sent = n.water!;
        expect(sent.enabled, isTrue);
        expect(sent.day, _day);
        expect([for (final s in sent.slots) s.timeOfDayMinutes], [420, 540, 660, 780, 900, 1020, 1140, 1260]);
        expect({for (final s in sent.slots) s.amountText}, {'250 ml'});
        expect(sent.handledSlotIds, isEmpty);

        final slot = (await state.journal.waterSchedule())!.slots.first.id;
        await state.journal.logScheduledWater(slot, day: _day, at: DateTime(2026, 12, 10, 7, 5));
        await tester.pumpAndSettle();
        expect(n.water!.handledSlotIds, [slot]);
        final syncs = n.waterSyncs;
        await state.journal.addWater(_noon, 50);
        await tester.pumpAndSettle();
        expect(n.waterSyncs, syncs, reason: 'ghi nước thường không đặt lại chuông');

        await state.journal.setWaterScheduleEnabled(false, now: _noon);
        await tester.pumpAndSettle();
        expect(n.water?.enabled, isFalse);
        expect(n.water!.slots, isEmpty);
      });
    },
  );

  testWidgets('app đang chạy: bấm "Đã uống" trên thông báo thì ghi; chạm thông báo mở thời gian biểu uống nước', (
    tester,
  ) async {
    await withClock(Clock.fixed(_noon), () async {
      final n = FakeNotificationService();
      final state = await _ready(n);
      await state.grantNotificationConsent('notif-1');
      await state.journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      final slot = (await state.journal.waterSchedule())!.slots[2].id;
      n.emitLogRequest(_request(slot, _noon));
      await tester.pumpAndSettle();
      expect(n.completedLogs, [(id: 1, result: ReminderLogResult.logged, confirmCount: 1)]);
      expect((await state.journal.waterOn(_day)).single.scheduled, isTrue);

      n.emitAction(const NotificationAction(kind: NotificationActionKind.openWaterSchedule));
      await tester.pumpAndSettle();
      expect(find.byType(WaterScheduleScreen), findsOneWidget);

      n.emitAction(const NotificationAction(kind: NotificationActionKind.openWaterSchedule));
      await tester.pumpAndSettle();
      expect(
        find.byType(WaterScheduleScreen, skipOffstage: false),
        findsOneWidget,
        reason: 'đang ở màn đó rồi thì không mở thêm màn trùng',
      );
    });
  });

  group('app đã đóng', () {
    late Directory dir;
    final keys = FakeSecureKeyStore();
    DbOpener opener() =>
        DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);

    setUp(() => dir = Directory.systemTemp.createTempSync('ww_water_log_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('mở CSDL mã hóa, ghi nước và dấu, đóng rồi báo hết việc', () async {
      final created = await opener().createNew(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
      ) as Opened;
      await created.repository.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      final slot = (await created.repository.waterSchedule())!.slots[2].id;
      await created.repository.close();
      final at = clock.now();
      final n = FakeNotificationService()..logRequests.add(_request(slot, at, day: dayKey(at)));

      await runReminderLogWorker(
        notifications: n,
        loadPack: () async => testPack,
        createDb: () async => DriftJournalDbService(opener()),
      );

      expect(n.completedLogs, [(id: 1, result: ReminderLogResult.logged, confirmCount: 1)]);
      expect(n.finishedBackgroundLogs, 1);
      final reopened = await opener().open() as Opened;
      expect((await reopened.repository.waterOccurrencesOn(dayKey(at))).single.slotId, slot);
      expect((await reopened.repository.waterOn(dayKey(at))).single.ml, 250);
      await reopened.repository.close();
    });
  });

  testWidgets('máy chưa cho nhắc đúng giờ: thẻ báo có nút mở cài đặt; được rồi thì hết', (tester) async {
    await withClock(Clock.fixed(_noon), () async {
      final journal = memoryJournalRepository();
      await journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      final db = MemoryJournalDbService(journal);
      final n = FakeNotificationService(exactAlarmsGranted: false);
      final vm = WaterScheduleViewModel(
        waterSchedule: CachedWaterScheduleRepository(db),
        journalDay: CachedJournalDayRepository(db),
        settings: FakeSettingsRepository(
          SettingsData(notificationConsent: HealthConsentStatus('notif-1', DateTime(2026, 12))),
        ),
        pack: testPack,
        notifications: n,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
      expect(find.text('Cho phép nhắc đúng giờ'), findsOneWidget);
      n.exactAlarmsGranted = true;
      await tester.tap(find.text('Cho phép nhắc đúng giờ'));
      await tester.pumpAndSettle();
      expect(n.openedExactAlarmSettingsCount, 1);
      expect(find.text('Cho phép nhắc đúng giờ'), findsNothing);
    });
  });

  testWidgets('máy chặn thông báo của app: không ghi "Tới giờ máy nhắc", có nút mở cài đặt; cho lại thì hết', (
    tester,
  ) async {
    await withClock(Clock.fixed(_noon), () async {
      final journal = memoryJournalRepository();
      await journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      final db = MemoryJournalDbService(journal);
      final n = FakeNotificationService(granted: false);
      final vm = WaterScheduleViewModel(
        waterSchedule: CachedWaterScheduleRepository(db),
        journalDay: CachedJournalDayRepository(db),
        settings: FakeSettingsRepository(
          SettingsData(notificationConsent: HealthConsentStatus('notif-1', DateTime(2026, 12))),
        ),
        pack: testPack,
        notifications: n,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
      expect(find.text('Tới giờ máy nhắc'), findsNothing);
      expect(find.text('Không có thông báo'), findsOneWidget);
      n.granted = true;
      await tester.tap(find.text('Mở cài đặt'));
      await tester.pumpAndSettle();
      expect(find.text('Tới giờ máy nhắc'), findsOneWidget);
      expect(find.text('Mở cài đặt'), findsNothing);
    });
  });
}
