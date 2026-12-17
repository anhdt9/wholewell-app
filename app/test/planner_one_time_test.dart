// Lịch kế hoạch đợt 2 (docs/specs/planner.md, thiết kế docs/design/planner.md): đặt nhắc uống một lần ở Ghi lần uống.
// Phần ViewModel chạy với repository thật trên nhật ký bộ nhớ; phần màn dùng bản giả. Công thức ngày hết kiểm ở
// packages/journal_db/test/stock_forecast_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/timetable.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/supplement_dose_screen.dart';

import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

/// Thứ bảy 05/12/2026 19:30.
final _now = DateTime(2026, 12, 5, 19, 30);
const _today = '2026-12-05';
const _tomorrow = '2026-12-06';
const _evening = 20 * 60;
const _lateEvening = 21 * 60 + 30;

const _productB = Product(4, 'Sản phẩm B', CountUnit.tablet, 1);

Schedule _s(int id, {String from = _today, String? to, int time = _lateEvening}) => Schedule(id, 1, time, 1, from, to);

/// Nhật ký bộ nhớ có sản phẩm 40 viên, kèm lịch hằng ngày [daily] viên lúc 20:00 nếu có.
Future<({AppBootstrap app, int product})> _journal({double? daily}) async {
  final app = testApp();
  final pid = await app.journal.addProduct('Sản phẩm B', CountUnit.tablet, 1);
  await app.journal.addBox(pid, 40);
  if (daily != null) await app.journal.addSchedule(pid, _evening, daily, validFrom: '2026-12-01');
  return (app: app, product: pid);
}

SupplementDoseViewModel _vm(
  AppBootstrap app,
  int product, {
  DateTime? viewedDay,
  DoseEntry? existing,
  DosePrefill? prefill,
  int? productId,
}) {
  final vm = SupplementDoseViewModel(
    supplements: app.supplementRepository,
    doses: app.supplementDoseRepository,
    journalDay: app.journalDayRepository,
    viewedDay: InMemoryViewedDayRepository(initialDay: viewedDay ?? DateTime(2026, 12, 5)),
    schedules: app.scheduleRepository,
    settings: app.settingsRepository,
    pack: app.pack,
    initialProductId: existing == null && prefill == null ? (productId ?? product) : null,
    existing: existing,
    prefill: prefill,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await pumpEventQueue();
  }
}

Future<int> _remind(SupplementDoseViewModel vm, [String amount = '1']) async {
  await vm.remind.execute(amount);
  final result = vm.remind.result! as Ok<int>;
  vm.remind.clearResult();
  return result.value;
}

/// Màn Ghi lần uống mở từ một màn khác: đóng màn thì thông báo nhỏ hiện ở màn trước, như trong app.
Future<void> _openFromHost(WidgetTester tester, SupplementDoseViewModel vm) async {
  await pumpScreen(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SupplementDoseScreen(viewModel: vm))),
          child: const Text('Mở'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở'));
  await tester.pumpAndSettle();
}

void main() {
  group('lịch chỉ có hôm nay (miền)', () {
    test('nhận ra lịch một lần; lịch hằng ngày kết thúc hôm nay là "đến hết hôm nay"', () {
      final once = _s(1, to: _tomorrow);
      final ending = _s(2, from: '2026-11-01', to: _tomorrow);
      expect(isOnlyToday(once, _today), isTrue);
      expect(isOnlyToday(ending, _today), isFalse);
      expect(isOnlyToday(_s(3), _today), isFalse);

      final t = buildTimetable([_s(10, time: 480, from: '2026-11-01'), once, ending], _today);
      expect(t.stateOf(1), ScheduleRowState.onlyToday);
      expect(t.stateOf(2), ScheduleRowState.untilToday);
      expect(
        [for (final s in t.slots) s.timeOfDay],
        [480, _lateEvening],
        reason: 'lịch chỉ hôm nay không vào "Mỗi ngày"',
      );
      expect([for (final r in t.onlyToday) r.schedule.id], [1]);
      expect(t.runningProducts, {1}, reason: 'không tạm dừng được lịch chỉ hôm nay');
      expect(t.editableAt(_lateEvening), isEmpty);
    });
  });

  group('Đặt nhắc (ViewModel, dữ liệu thật)', () {
    test('giờ chưa tới: không ghi nhật ký, không trừ kho; lịch chỉ hôm nay; hôm sau không còn', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await _journal();
        final vm = _vm(app, product);
        await _settle();
        expect(vm.remindsInstead, isFalse, reason: 'giờ hiện tại chưa phải giờ chưa tới');
        vm.setMinutes(_lateEvening);
        expect(vm.timeNotYet, isTrue);
        expect(vm.remindsInstead, isTrue);

        final id = await _remind(vm);
        await _settle();
        final schedules = await app.journal.schedulesOn(_today);
        expect(
          [for (final s in schedules) (s.id, s.productId, s.timeOfDay, s.servings)],
          [(id, product, _lateEvening, 1.0)],
        );
        expect(schedules.single.validTo, _tomorrow);
        expect(await app.journal.schedulesOn(_tomorrow), isEmpty);
        expect(await app.journal.dosesOn(_today), isEmpty);
        final summary = (await app.journal.listProducts()).single;
        expect(summary.validRemaining, 40);
        expect(summary.forecast, isNull, reason: 'chỉ có lịch một lần: không coi là uống hằng ngày');
      });
    });

    test('Hoàn tác: bỏ lịch vừa đặt', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await _journal();
        final vm = _vm(app, product);
        await _settle();
        vm.setMinutes(_lateEvening);
        final id = await _remind(vm);
        await _settle();
        await vm.undoReminder(id)();
        await _settle();
        expect(await app.journal.schedulesOn(_today), isEmpty);
      });
    });

    test('ngày hết: lần một lần chỉ trừ vào hôm nay; đánh dấu hay bỏ qua thì không trừ nữa', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await _journal(daily: 4);
        Future<String?> lastDay() async => (await app.journal.listProducts()).single.forecast!.lastDay;
        expect(await lastDay(), '2026-12-14', reason: '40 viên, 4 viên mỗi ngày từ hôm nay: đủ đến hết D+9');

        final vm = _vm(app, product);
        await _settle();
        vm.setMinutes(_lateEvening);
        final id = await _remind(vm, '3');
        await _settle();
        expect(await lastDay(), '2026-12-13', reason: '33 viên sau hôm nay: đủ D+1..D+8');

        await app.journal.skipOccurrence(OccurrenceRef(id, _today));
        expect(await lastDay(), '2026-12-14');
      });
    });

    test('chỉ áp dụng khi ghi mới cho hôm nay một sản phẩm trong kho', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await _journal();
        // Ghi cho ngày mai (hiếm): giữ lỗi "Giờ này chưa tới.".
        final tomorrowVm = _vm(app, product, viewedDay: DateTime(2026, 12, 6))..setMinutes(_lateEvening);
        await _settle();
        expect(tomorrowVm.timeNotYet, isTrue);
        expect(tomorrowVm.remindsInstead, isFalse);

        // Ghi một lần (không chọn sản phẩm): giữ lỗi.
        final oneOff = SupplementDoseViewModel(
          supplements: app.supplementRepository,
          doses: app.supplementDoseRepository,
          journalDay: app.journalDayRepository,
          viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 5)),
          schedules: app.scheduleRepository,
          settings: app.settingsRepository,
          pack: app.pack,
        );
        addTearDown(oneOff.dispose);
        oneOff
          ..startOneOff()
          ..setMinutes(_lateEvening);
        expect(oneOff.timeNotYet, isTrue);
        expect(oneOff.remindsInstead, isFalse);

        // Ghi bù một lần theo lịch: giữ lỗi.
        final prefilled = _vm(
          app,
          product,
          prefill: (scheduleId: 1, day: '2026-12-04', productId: product, timeOfDay: _lateEvening, servings: 1),
        );
        await _settle();
        expect(prefilled.remindsInstead, isFalse);

        // Giờ đã qua: ghi bình thường.
        final past = _vm(app, product)..setMinutes(18 * 60);
        expect(past.timeNotYet, isFalse);
        expect(past.remindsInstead, isFalse);
      });
    });

    test('lượng sai: không đặt nhắc', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await _journal();
        final vm = _vm(app, product)..setMinutes(_lateEvening);
        await _settle();
        await vm.remind.execute('0');
        expect(vm.remind.result, isA<Err<int>>());
        expect(await app.journal.schedulesOn(_today), isEmpty);
      });
    });
  });

  group('Đặt nhắc (màn)', () {
    SupplementDoseViewModel make(FakeScheduleRepository schedules, {SettingsData settings = SettingsData.empty}) {
      final supplements = FakeSupplementRepository((products: const [], ingredients: const {}))
        ..setDetail(const ProductDetail(product: _productB, ingredients: [], boxes: []));
      final vm = SupplementDoseViewModel(
        supplements: supplements,
        doses: FakeSupplementDoseRepository(),
        journalDay: FakeJournalDayRepository(),
        viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 5)),
        schedules: schedules,
        settings: FakeSettingsRepository(settings),
        pack: testPack,
        initialProductId: _productB.id,
      );
      addTearDown(vm.dispose);
      return vm;
    }

    testWidgets('giờ chưa tới: lời báo thay cho lỗi, nút "Đặt nhắc"; giờ đã qua: như cũ', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final vm = make(FakeScheduleRepository());
        await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
        expect(find.text('Đặt nhắc'), findsNothing);
        expect(find.widgetWithText(TextButton, 'Lưu'), findsOneWidget);

        vm.setMinutes(_lateEvening);
        await tester.pumpAndSettle();
        expect(find.text('Giờ này chưa tới.'), findsNothing);
        expect(
          find.text(
            'Chưa tới giờ này. Lưu thì app nhắc bạn lúc 21:30 hôm nay; chưa ghi vào nhật ký, kho hay lượng chất đã nạp.',
          ),
          findsOneWidget,
        );
        expect(find.widgetWithText(TextButton, 'Đặt nhắc'), findsOneWidget);
        expect(find.widgetWithText(TextButton, 'Lưu'), findsNothing);

        vm.setMinutes(18 * 60);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(TextButton, 'Lưu'), findsOneWidget);
      });
    });

    testWidgets('Đặt nhắc: lưu lịch một lần, không ghi nhật ký; nhắc giờ tắt thì nói rõ; Hoàn tác bỏ lịch', (
      tester,
    ) async {
      await withClock(Clock.fixed(_now), () async {
        final schedules = FakeScheduleRepository();
        final vm = make(schedules)..setMinutes(_lateEvening);
        await _openFromHost(tester, vm);
        await tester.tap(find.widgetWithText(TextButton, 'Đặt nhắc'));
        await tester.pumpAndSettle();
        expect(schedules.calls, ['once:4:$_lateEvening:1.0:$_today']);
        expect(find.text('Đã đặt lúc 21:30. Nhắc giờ đang tắt nên sẽ không có thông báo.'), findsOneWidget);

        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect(schedules.calls.last, startsWith('end:'));
      });
    });

    testWidgets('đã bật nhắc giờ: thông báo nhỏ ngắn gọn', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final consent = SettingsData(notificationConsent: HealthConsentStatus('notif-1', _now));
        final vm = make(FakeScheduleRepository(), settings: consent)..setMinutes(_lateEvening);
        await _openFromHost(tester, vm);
        await tester.tap(find.widgetWithText(TextButton, 'Đặt nhắc'));
        await tester.pumpAndSettle();
        expect(find.text('Đã đặt nhắc lúc 21:30'), findsOneWidget);
      });
    });
  });
}
