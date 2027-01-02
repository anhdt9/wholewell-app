// Lịch kế hoạch đợt 0 (docs/specs/planner.md): kho đúng theo thực tế. Phần ghi, sửa lần uống theo lịch hay uống thêm
// và danh sách chưa đánh dấu chạy với repository thật trên nhật ký bộ nhớ; phần màn dùng bản giả. Công thức ngày hết
// kiểm ở packages/journal_db/test/stock_forecast_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart' show Profile, Sex;
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/supplement_dose_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/schedule/view_models/unmarked_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/unmarked_doses_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplement_dose_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../testing/fakes/fake_dsld_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

/// Thứ bảy 05/12/2026 19:30.
final _now = DateTime(2026, 12, 5, 19, 30);
const _today = '2026-12-05';
const _evening = 20 * 60;

const _productB = Product(4, 'Sản phẩm B', CountUnit.tablet, 1);
const _twoPerServing = Product(6, 'Sản phẩm C', CountUnit.tablet, 2);

const _zinc = ProductIngredient(
  id: 1,
  productId: 6,
  nutrientId: 'zinc',
  freeName: null,
  form: 'unknown',
  amountPerServing: 15,
  unit: 'mg',
  labelAmount: 15,
  labelUnit: 'mg',
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

/// Nhật ký bộ nhớ có một sản phẩm 40 viên và lịch [servings] viên mỗi ngày lúc [time] từ [from].
Future<({AppBootstrap app, int product, int schedule})> _journal({
  double servings = 4,
  int time = _evening,
  String from = _today,
}) async {
  final app = testApp();
  final j = app.journal;
  final pid = await j.addProduct('Sản phẩm B', CountUnit.tablet, 1);
  await j.addBox(pid, 40);
  final sid = await j.addSchedule(pid, time, servings, validFrom: from);
  return (app: app, product: pid, schedule: sid);
}

Future<FoodLogFeedback> _record(
  AppBootstrap app,
  int productId,
  double servings, {
  DateTime? at,
  DoseLink link = const DoseLinkAuto(),
}) async {
  final result = await app.supplementDoseRepository.recordDose(
    productId: productId,
    name: 'Sản phẩm B',
    servings: servings,
    at: at ?? clock.now(),
    lines: const [],
    summaryLabel: 'Sản phẩm B',
    link: link,
  );
  return ((result as Ok<DoseLogOutcome>).value as DoseLogged).feedback;
}

Future<DoseLinkCandidate?> _candidate(AppBootstrap app, int productId, DateTime at, {int? editing}) async =>
    (await app.supplementDoseRepository.linkCandidate(
      productId: productId,
      at: at,
      editingDoseId: editing,
    ) as Ok<DoseLinkCandidate?>).value;

SupplementDoseViewModel _doseVm(
  FakeSupplementDoseRepository doses, {
  Product product = _productB,
  List<ProductIngredient> ingredients = const [],
  DoseEntry? existing,
  DosePrefill? prefill,
}) {
  final supplements = FakeSupplementRepository((products: const [], ingredients: {product.id: ingredients}))
    ..setDetail(ProductDetail(product: product, ingredients: ingredients, boxes: const []));
  final vm = SupplementDoseViewModel(
    supplements: supplements,
    doses: doses,
    journalDay: FakeJournalDayRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 5)),
    schedules: FakeScheduleRepository(),
    settings: FakeSettingsRepository(),
    pack: testPack,
    initialProductId: existing == null && prefill == null ? product.id : null,
    existing: existing,
    prefill: prefill,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Lần ứng viên: lịch [id] lúc 20:00 hôm nay, 4 viên.
DoseLinkCandidate _evening4({int id = 1, String day = _today, bool linked = false}) =>
    (scheduleId: id, day: day, timeOfDay: _evening, servings: 4, linked: linked, anytime: false, reminds: true);

Future<void> _saveDose(SupplementDoseViewModel vm) async {
  await vm.save.execute((amountText: vm.amountText, name: '', expired: ExpiredBoxChoice.ask));
  vm.save.clearResult();
}

void main() {
  group('theo lịch hay uống thêm (repository)', () {
    test('1 viên, 30 phút trước lịch 4 viên: uống thêm, lịch vẫn chờ, kho đổi ngay', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product, schedule: _) = await _journal();
        final feedback = await _record(app, product, 1);
        expect(feedback.summary, isA<LinkedLoggedSummary>().having((s) => s.timeOfDay, 'giờ', isNull));
        expect(await app.journal.occurrencesOn(_today), isEmpty);
        final summary = (await app.journal.listProducts()).single;
        expect(summary.validRemaining, 39);
        // Hôm nay còn chờ 4 viên: 39 viên đủ đến hết 13/12, ngày 14/12 còn 3.
        expect((summary.forecast!.lastDay, summary.forecast!.leftoverUnits), ('2026-12-13', 3));
      });
    });

    test('đúng lượng lịch trong 2 giờ: tính theo lịch', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product, :schedule) = await _journal();
        final feedback = await _record(app, product, 4);
        expect(feedback.summary, isA<LinkedLoggedSummary>().having((s) => s.timeOfDay, 'giờ', _evening));
        final occurrence = (await app.journal.occurrencesOn(_today)).single;
        expect((occurrence.scheduleId, occurrence.status), (schedule, OccurrenceStatus.taken));
      });
    });

    test('xa giờ lịch thì ghi như thường; người dùng chọn thì theo lựa chọn', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product, :schedule) = await _journal();
        expect((await _record(app, product, 4, at: DateTime(2026, 12, 5, 12))).summary, isA<LoggedSummary>());
        expect((await _record(app, product, 4, link: const DoseLinkExtra())).summary, isA<LoggedSummary>());
        expect(await app.journal.occurrencesOn(_today), isEmpty);
        await _record(app, product, 1, link: DoseLinkScheduled((scheduleId: schedule, day: _today)));
        expect((await app.journal.occurrencesOn(_today)).single.status, OccurrenceStatus.taken);
      });
    });

    test('lịch 23:00 hôm qua là ứng viên của lần ghi 00:30', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 6, 0, 30)), () async {
        final (:app, :product, schedule: _) = await _journal(time: 23 * 60);
        final c = (await _candidate(app, product, clock.now()))!;
        expect((c.day, c.timeOfDay, c.linked), (_today, 23 * 60, false));
      });
    });

    test('sửa: giữ cách đang lưu; đổi giờ ra ngoài khung thì lịch trở lại chưa đánh dấu', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 5, 23)), () async {
        final (:app, :product, schedule: _) = await _journal();
        final linked = await _record(app, product, 4, at: DateTime(2026, 12, 5, 19, 30));
        final id = linked.savedDoseId!;
        expect((await _candidate(app, product, DateTime(2026, 12, 5, 19, 30), editing: id))!.linked, isTrue);

        Future<void> update(int doseId, double servings, DateTime at) async {
          await app.supplementDoseRepository.updateDose(
            doseId: doseId,
            productId: product,
            servings: servings,
            at: at,
            lines: const [],
            summaryLabel: 'Sản phẩm B',
          );
        }

        await update(id, 1, DateTime(2026, 12, 5, 19, 30));
        expect((await app.journal.occurrencesOn(_today)).single.doseEntryId, id);
        await update(id, 4, DateTime(2026, 12, 5, 12));
        expect(await app.journal.occurrencesOn(_today), isEmpty);

        // Lần uống thêm đúng lượng lịch: sửa mà không đổi giờ thì vẫn là uống thêm.
        final extra = await _record(app, product, 4, at: DateTime(2026, 12, 5, 19, 40), link: const DoseLinkExtra());
        await update(extra.savedDoseId!, 4, DateTime(2026, 12, 5, 19, 40));
        expect(await app.journal.occurrencesOn(_today), isEmpty);
      });
    });
  });

  // Rà soát logic các luồng 17/12/2026, mục 3.
  group('lịch không giờ cố định nhận lần ghi tay ở mọi giờ trong ngày', () {
    Future<({AppBootstrap app, int product, int schedule})> anytime({bool remind = true, double servings = 1}) async {
      final app = testApp();
      final pid = await app.journal.addProduct('Sản phẩm B', CountUnit.tablet, 1);
      await app.journal.addBox(pid, 40);
      final sid = await app.journal.addSchedule(
        pid,
        _evening,
        servings,
        validFrom: '2026-12-01',
        anytime: true,
        remind: remind,
      );
      return (app: app, product: pid, schedule: sid);
    }

    for (final remind in [true, false]) {
      test('nhắc 20:00 (${remind ? 'bật' : 'tắt'} nhắc), ghi 1 viên lúc 14:00: tính cho lịch', () async {
        final (:app, :product, :schedule) = await anytime(remind: remind);
        final fb = await _record(app, product, 1, at: DateTime(2026, 12, 5, 14));
        final occ = (await app.journal.occurrencesOn(_today)).single;
        expect((occ.scheduleId, occ.status, occ.doseEntryId), (schedule, OccurrenceStatus.taken, fb.savedDoseId));
        expect((await app.journal.dosesOn(_today)).single.kind, DoseKind.scheduled);
        expect(fb.summary, isA<LinkedLoggedSummary>().having((s) => s.anytime, 'trong ngày', isTrue));
        // Đã đánh dấu thì lần sau là uống thêm.
        await _record(app, product, 1, at: DateTime(2026, 12, 5, 16));
        expect(await app.journal.occurrencesOn(_today), hasLength(1));
      });
    }

    test('khác lượng lịch: vẫn là uống thêm, người dùng chọn được; sửa giờ trong ngày thì giữ lịch', () async {
      final (:app, :product, :schedule) = await anytime(servings: 2);
      await _record(app, product, 1, at: DateTime(2026, 12, 5, 14));
      expect(await app.journal.occurrencesOn(_today), isEmpty);
      final id = (await _record(app, product, 2, at: DateTime(2026, 12, 5, 7))).savedDoseId!;
      final c = await _candidate(app, product, DateTime(2026, 12, 5, 13), editing: id);
      expect((c!.scheduleId, c.linked, c.anytime), (schedule, true, true));
    });

    test('có cả lịch có giờ: trong ±2 giờ thì ưu tiên lịch có giờ, ngoài khung thì lịch không giờ', () async {
      final (:app, :product, :schedule) = await anytime();
      final timed = await app.journal.addSchedule(product, 8 * 60, 1, validFrom: '2026-12-01');
      expect((await _candidate(app, product, DateTime(2026, 12, 5, 9, 30)))!.scheduleId, timed);
      expect((await _candidate(app, product, DateTime(2026, 12, 5, 14)))!.scheduleId, schedule);
      // Sát giờ nhắc của lịch không giờ vẫn là lịch không giờ (lịch 8:00 ngoài khung).
      expect((await _candidate(app, product, DateTime(2026, 12, 5, 20)))!.scheduleId, schedule);
    });

    test('sát nửa đêm: chỉ tính cho lịch của đúng ngày ghi', () async {
      final (:app, :product, :schedule) = await anytime();
      for (final (at, day) in [
        (DateTime(2026, 12, 5, 23, 59), _today),
        (DateTime(2026, 12, 5, 0, 1), _today),
        (DateTime(2026, 12, 6, 0, 1), '2026-12-06'),
      ]) {
        final c = await _candidate(app, product, at);
        expect((c!.scheduleId, c.day), (schedule, day));
      }
    });
  });

  group('lần chưa đánh dấu của các ngày trước', () {
    test('7 ngày trước hôm nay, mới nhất trước; đã uống ghi đúng ngày giờ, bỏ qua không trừ kho', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product, :schedule) = await _journal(from: '2026-11-01');
        final j = app.journal;
        var unmarked = await loadUnmarkedDoses(j, _today);
        expect(unmarked.map((u) => u.day), [
          '2026-12-04',
          '2026-12-03',
          '2026-12-02',
          '2026-12-01',
          '2026-11-30',
          '2026-11-29',
          '2026-11-28',
        ]);
        expect((await j.listProducts()).single.validRemaining, 40, reason: 'chưa đánh dấu thì không trừ kho');

        await app.supplementDoseRepository.recordScheduledDose(
          schedule: unmarked.first.schedule,
          scheduleDay: unmarked.first.day,
          at: DateTime(2026, 12, 4, 20),
        );
        await app.scheduleRepository.skipOccurrence(OccurrenceRef(schedule, '2026-12-03'));
        unmarked = await loadUnmarkedDoses(j, _today);
        expect(unmarked.first.day, '2026-12-02');
        expect(unmarked, hasLength(5));
        expect((await j.dosesOn('2026-12-04')).single.at, DateTime(2026, 12, 4, 20));
        expect((await j.listProducts()).single.validRemaining, 36);

        await j.archiveProduct(product);
        expect(await loadUnmarkedDoses(j, _today), isEmpty);
      });
    });

    test('lịch bắt đầu hôm nay thì không có lần nào', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, product: _, schedule: _) = await _journal();
        expect(await loadUnmarkedDoses(app.journal, _today), isEmpty);
      });
    });
  });

  // Rà soát luồng màn hình 17/12/2026, mục 4.1.
  testWidgets('Xem lại lịch uống chạm một ô: Lần chưa đánh dấu chỉ có đúng ngày đó', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final app = testApp();
      addTearDown(app.dispose);
      await app.start();
      await app.completeFirstConsent(ageYears: 30, caution: false);
      await app.saveOnboardingBodyProfile(const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65));
      final pid = await app.journal.addProduct('Sản phẩm B', CountUnit.tablet, 1);
      await app.journal.addSchedule(pid, 480, 1, validFrom: '2026-12-01');
      await pumpWholeWellApp(tester, app);
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.push<void>(AppRoutes.unmarkedDosesFor(pid, day: '2026-12-03')).ignore();
      await tester.pumpAndSettle();
      expect(find.byType(UnmarkedDosesScreen), findsOneWidget);
      expect(find.text('Đã uống'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      router.push<void>(AppRoutes.unmarkedDosesFor(pid)).ignore();
      await tester.pumpAndSettle();
      expect(find.text('Đã uống'), findsWidgets);
      expect(tester.widgetList(find.text('Đã uống')).length, greaterThan(1));
    });
  });

  group('nhập theo viên và chọn sẵn (ViewModel)', () {
    test('2 viên mỗi khẩu phần: điền sẵn 2; nhập 1 viên là nửa khẩu phần', () async {
      await withClock(Clock.fixed(_now), () async {
        final doses = FakeSupplementDoseRepository();
        final vm = _doseVm(doses, product: _twoPerServing, ingredients: const [_zinc]);
        expect(vm.amountText, '2');
        vm.setAmountText('1');
        expect(vm.typedServings, 0.5);
        await _saveDose(vm);
        final call = doses.manual.single;
        expect(call.servings, 0.5);
        expect(call.lines.single.amounts['zinc'], 7.5);
      });
    });

    test('chọn sẵn theo lượng; người dùng đã chọn thì giữ; sang lần theo lịch khác thì chọn sẵn lại', () async {
      await withClock(Clock.fixed(_now), () async {
        final doses = FakeSupplementDoseRepository()
          ..candidate = (_, at, _, _) => at.hour >= 18 ? _evening4() : _evening4(id: 2);
        final vm = _doseVm(doses);
        await pumpEventQueue();
        expect(vm.linkCandidate!.scheduleId, 1);
        expect(vm.countsAsScheduled, isFalse, reason: '1 viên khác lượng lịch 4 viên');
        vm.setAmountText('4');
        expect(vm.countsAsScheduled, isTrue);
        vm
          ..chooseLink(scheduled: false)
          ..setAmountText('1')
          ..setAmountText('4');
        expect(vm.countsAsScheduled, isFalse);
        vm.setMinutes(12 * 60);
        await pumpEventQueue();
        expect(vm.linkCandidate!.scheduleId, 2);
        expect(vm.countsAsScheduled, isTrue);
        await _saveDose(vm);
        expect(doses.links.single, isA<DoseLinkScheduled>().having((l) => l.slot.scheduleId, 'lịch', 2));
      });
    });

    test('không có lần theo lịch trong khung: lưu là uống thêm', () async {
      await withClock(Clock.fixed(_now), () async {
        final doses = FakeSupplementDoseRepository();
        final vm = _doseVm(doses);
        await _saveDose(vm);
        expect(doses.links.single, isA<DoseLinkExtra>());
      });
    });

    test('ghi bù: điền sẵn ngày, giờ, lượng của lịch và chọn theo lịch', () async {
      await withClock(Clock.fixed(_now), () async {
        final doses = FakeSupplementDoseRepository()..candidate = (_, _, _, _) => _evening4(day: '2026-12-04');
        final vm = _doseVm(
          doses,
          prefill: (productId: 4, scheduleId: 1, day: '2026-12-04', timeOfDay: 1200, servings: 4),
        );
        await pumpEventQueue();
        expect((vm.minutes, vm.amountText, vm.loggingDay), (_evening, '4', '2026-12-04'));
        vm.setAmountText('2');
        expect(vm.countsAsScheduled, isTrue);
        await _saveDose(vm);
        expect(doses.manual.single.at, DateTime(2026, 12, 4, 20));
        expect(doses.manual.single.servings, 2);
        expect(doses.links.single, isA<DoseLinkScheduled>());
      });
    });
  });

  group('màn', () {
    testWidgets('Ghi lần uống: nhóm "Tính lần này là" đổi theo lượng đang gõ', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final doses = FakeSupplementDoseRepository()..candidate = (_, _, _, _) => _evening4();
        final vm = _doseVm(doses, ingredients: const [_zinc]);
        usePhoneViewport(tester, size: const Size(400, 1200));
        await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
        expect(find.text('Lượng uống'), findsOneWidget);
        expect(find.text('= 15\u00a0mg kẽm'), findsOneWidget);
        expect(find.text('Tính lần này là'), findsOneWidget);
        expect(find.text('Lần 20:00 theo lịch'), findsOneWidget);
        expect(find.text('Lịch 4 viên'), findsOneWidget);
        expect(find.text('Lịch 20:00 vẫn chờ và vẫn nhắc'), findsOneWidget);
        expect(vm.countsAsScheduled, isFalse);

        await tester.enterText(find.byType(TextField), '4');
        await tester.pumpAndSettle();
        expect(find.text('= 60\u00a0mg kẽm'), findsOneWidget);
        expect(vm.countsAsScheduled, isTrue);

        await tester.enterText(find.byType(TextField), '0');
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(find.text('Nhập lượng lớn hơn 0.'), findsOneWidget);
        expect(doses.manual, isEmpty);
      });
    });

    testWidgets('Chưa đánh dấu: nhóm theo ngày; Đã uống ghi đúng giờ lịch; Bỏ qua có Hoàn tác; trống', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        const schedule = Schedule(1, 4, _evening, 4, '2026-11-01', null);
        final schedules = FakeScheduleRepository()
          ..setUnmarked(const [(schedule: schedule, day: '2026-12-04'), (schedule: schedule, day: '2026-12-03')]);
        final doses = FakeSupplementDoseRepository();
        final vm = UnmarkedDosesViewModel(
          schedules: schedules,
          supplements: FakeSupplementRepository((
            products: const [
              ProductSummary(
                product: _productB,
                validRemaining: 40,
                expiredRemaining: 0,
                nearestExpiryMonth: null,
                estimatedDaysLeft: null,
                isLowStock: false,
              ),
            ],
            ingredients: const {},
          )),
          journalDay: FakeJournalDayRepository(),
          doses: doses,
          pack: testPack,
        );
        addTearDown(vm.dispose);
        final semantics = tester.ensureSemantics();
        await pumpScreen(tester, UnmarkedDosesScreen(viewModel: vm));
        expect(find.text('Chưa đánh dấu'), findsOneWidget);
        // Đặc tả ui-fixes-batch-3, mục C: nút đọc kèm tên sản phẩm và giờ.
        expect(find.bySemanticsLabel('Đã uống, Sản phẩm B, 20:00'), findsNWidgets(2));
        expect(find.bySemanticsLabel('Bỏ qua, Sản phẩm B, 20:00'), findsNWidgets(2));
        expect(find.bySemanticsLabel('Sửa, Sản phẩm B, 20:00'), findsNWidgets(2));
        semantics.dispose();
        expect(find.text('Lần theo lịch trong 7 ngày trước hôm nay. Chưa đánh dấu thì không trừ kho.'), findsOneWidget);
        expect(find.text('Hôm qua, thứ sáu 04/12'), findsOneWidget);
        expect(find.text('Thứ năm 03/12'), findsOneWidget);
        expect(find.text('Sản phẩm B · 4 viên'), findsNWidgets(2));

        await tester.tap(find.text('Đã uống').first);
        await tester.pumpAndSettle();
        expect(doses.calls, ['take:1:2026-12-04:20:00:ask']);

        await tester.tap(find.text('Bỏ qua').last);
        await tester.pumpAndSettle();
        expect(schedules.calls, ['skip:1:2026-12-03']);
        expect(find.text('Đã bỏ qua lần 20:00'), findsOneWidget);
        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect(schedules.calls.last, 'clear:1:2026-12-03');

        schedules.setUnmarked(const []);
        await tester.pumpAndSettle();
        expect(find.text('Không còn lần nào chưa đánh dấu.'), findsOneWidget);
      });
    });

    testWidgets('tab Bổ sung: dòng ngày hết, "Sắp hết" và thẻ chưa đánh dấu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        const schedule = Schedule(1, 4, _evening, 4, '2026-11-01', null);
        final schedules = FakeScheduleRepository()
          ..setUnmarked(const [(schedule: schedule, day: '2026-12-04'), (schedule: schedule, day: '2026-12-03')]);
        final summary = productStockSummary(
          product: _productB,
          boxes: const [StockBox(1, 4, 39, null)],
          schedules: const [schedule],
          markedToday: const {},
          recentDoses14Days: const [],
          now: _now,
        );
        final vm = SupplementsViewModel(
          supplements: FakeSupplementRepository((products: [summary], ingredients: const {})),
          schedules: schedules,
          settings: FakeSettingsRepository(SettingsData.empty),
          journalDay: FakeJournalDayRepository(),
          pack: testPack,
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
        expect(find.text('đến 13/12'), findsOneWidget);
        expect(find.text('2 lần chưa đánh dấu'), findsOneWidget);
        expect(find.text('Trong 7 ngày trước hôm nay'), findsOneWidget);
        // Cùng thẻ với dòng thời gian biểu, lần uống hôm nay (chủ dự án 21/12/2026), không còn thẻ riêng.
        final card = find.ancestor(of: find.text('2 lần chưa đánh dấu'), matching: find.byType(GroupCard));
        expect(card, findsOneWidget);
        expect(find.descendant(of: card, matching: find.byType(ListRow)).evaluate().length, greaterThan(1));
        // Chỉ dòng này nổi màu chú ý (chủ dự án yêu cầu 02/01/2027).
        final highlighted = [
          for (final row in tester.widgetList<ListRow>(find.byType(ListRow)))
            if (row.tone != null) row.title,
        ];
        expect(highlighted, ['2 lần chưa đánh dấu']);
        expect(find.text('Sắp hết'), findsNothing);
      });
    });

    testWidgets('Chi tiết sản phẩm: đủ uống tới ngày nào, ngày sau còn mấy, dòng chưa đánh dấu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        const schedule = Schedule(1, 4, _evening, 4, '2026-11-01', null);
        const boxes = [StockBox(1, 4, 39, null)];
        final summary = productStockSummary(
          product: _productB,
          boxes: boxes,
          schedules: const [schedule],
          markedToday: const {},
          recentDoses14Days: const [],
          now: _now,
        );
        final supplements = FakeSupplementRepository((products: [summary], ingredients: const {}))
          ..setDetail(const ProductDetail(product: _productB, ingredients: [], boxes: boxes));
        final schedules = FakeScheduleRepository()
          ..setDay(_today, (schedules: const [schedule], occurrences: const []))
          ..setUnmarked(const [(schedule: schedule, day: '2026-12-04')]);
        final vm = ProductDetailViewModel(
          productId: 4,
          supplements: supplements,
          schedules: schedules,
          settings: FakeSettingsRepository(SettingsData.empty),
          dsld: FakeDsldRepository(const {}),
          pack: testPack,
        );
        addTearDown(vm.dispose);
        usePhoneViewport(tester, size: const Size(400, 1600));
        await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
        expect(find.text('Đủ uống đến hết 13/12'), findsOneWidget);
        // Số lẻ còn lại của ngày kế không hiện (chủ dự án bỏ 20/12/2026).
        expect(find.textContaining('còn 3'), findsNothing);
        expect(find.text('1 lần chưa đánh dấu'), findsOneWidget);
        final unmarked = find.widgetWithText(ListRow, '1 lần chưa đánh dấu');
        expect(tester.widget<ListRow>(unmarked).tone, isNotNull, reason: 'nổi màu chú ý như ở tab Bổ sung');
        expect(find.text('Mỗi ngày 4 viên lúc 20:00'), findsOneWidget);
      });
    });
  });
}
