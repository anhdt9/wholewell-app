// Thời gian biểu uống nước, PR 2 (docs/specs/water-schedule.md, docs/design/water-schedule.md): màn thời gian biểu,
// Tạo nhanh, Thêm giờ, Sửa giờ; nút theo giờ hẹn; bật tắt, xóa có Hoàn tác; máy 320 dp và chữ 200% không tràn.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/water_schedule_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/water/view_models/water_create_view_model.dart';
import 'package:wholewell/ui/water/view_models/water_schedule_view_model.dart';
import 'package:wholewell/ui/water/view_models/water_slot_view_model.dart';
import 'package:wholewell/ui/water/widgets/water_create_screen.dart';
import 'package:wholewell/ui/water/widgets/water_schedule_screen.dart';
import 'package:wholewell/ui/water/widgets/water_slot_screen.dart';

import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

/// 12:05 ngày 10/12/2026: 07:00 đã uống, 09:00 quá giờ, 11:00 trong khung, 13:00 trong 1 giờ trước, 15:00 đã bỏ qua.
final _noon = DateTime(2026, 12, 10, 12, 5);
const _day = '2026-12-10';

List<WaterSlotInput> _every2h({double ml = 250}) => [
  for (var t = 7 * 60; t <= 21 * 60; t += 120) (timeOfDay: t, ml: ml),
];

class _Env {
  _Env({SettingsData settings = SettingsData.empty})
    : journal = memoryJournalRepository(),
      settings = FakeSettingsRepository(settings) {
    final db = MemoryJournalDbService(journal);
    water = CachedWaterScheduleRepository(db);
    days = CachedJournalDayRepository(db);
  }

  final DriftJournalRepository journal;
  final FakeSettingsRepository settings;
  late final CachedWaterScheduleRepository water;
  late final CachedJournalDayRepository days;

  WaterScheduleViewModel scheduleVm() =>
      WaterScheduleViewModel(waterSchedule: water, journalDay: days, settings: settings, pack: testPack);

  Future<int> slotAt(int timeOfDay) async =>
      (await journal.waterSchedule())!.slots.firstWhere((s) => s.timeOfDay == timeOfDay).id;

  /// Thời gian biểu 07:00 tới 21:00 tạo lúc 6 giờ; 07:00 đã uống lúc 07:05, 15:00 đã bỏ qua.
  Future<void> seedNoon() async {
    await journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
    await journal.logScheduledWater(await slotAt(420), day: _day, at: DateTime(2026, 12, 10, 7, 5));
    await journal.skipWaterSlot(await slotAt(900), _day);
  }
}

/// Mở [screen] trên một màn nền để nút lưu (đóng màn) trở về được.
Future<void> _push(WidgetTester tester, Widget screen) async {
  await pumpScreen(tester, const Scaffold(body: SizedBox.shrink()));
  Navigator.of(tester.element(find.byType(Scaffold))).push(MaterialPageRoute<void>(builder: (_) => screen)).ignore();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('chưa có: lời giới thiệu, "Tạo nhanh", "Thêm từng giờ"', (tester) async {
    final env = _Env();
    final vm = env.scheduleVm();
    addTearDown(vm.dispose);
    await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
    expect(find.text('Thời gian biểu uống nước'), findsOneWidget);
    expect(find.textContaining('Đặt các giờ uống nước trong ngày.'), findsOneWidget);
    expect(find.text('Tạo nhanh'), findsOneWidget);
    expect(find.text('Thêm từng giờ'), findsOneWidget);
  });

  testWidgets('Hôm nay lúc 12:05: nút đúng theo từng giờ; "Đã uống" ghi 250 ml, Hoàn tác bỏ', (tester) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      await env.seedNoon();
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
      final glow = tester.widget<AmbientTopGlow>(find.byType(AmbientTopGlow));
      expect(glow.color, tester.element(find.byType(AmbientTopGlow)).dsColors.series4.color);
      expect(glow.opacity, 0.8);

      expect(find.text('8 giờ · 2.000 ml/ngày'), findsOneWidget);
      expect(find.text('Không có thông báo'), findsOneWidget, reason: 'nhắc giờ ở tab Tôi chưa bật');
      expect(find.textContaining('Nhắc giờ đang tắt nên tới giờ không có thông báo.'), findsOneWidget);
      expect(find.text('Đã uống 07:05'), findsOneWidget);
      expect(find.text('Chưa đánh dấu'), findsOneWidget, reason: '09:00 quá 2 giờ');
      expect(
        find.widgetWithText(FilledButton, 'Đã uống'),
        findsNWidgets(2),
        reason: '09:00 quá giờ, 11:00 trong khung',
      );
      expect(find.text('Uống sớm?'), findsOneWidget, reason: '13:00 trong 1 giờ tới');
      expect(find.text('Đã bỏ qua'), findsOneWidget);
      expect(find.text('Hủy bỏ qua'), findsOneWidget);
      // 09:00, 11:00, 13:00, 17:00, 19:00, 21:00 có "Bỏ qua".
      expect(find.text('Bỏ qua'), findsNWidgets(6));

      // 09:00 đã quá giờ: ghi ngay đúng 09:00, không hỏi giờ (chủ dự án yêu cầu 02/01/2027).
      await tester.tap(find.widgetWithText(FilledButton, 'Đã uống').first);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);
      final water = await env.journal.waterOn(_day);
      expect([for (final w in water) (w.ml, w.scheduled)], [(250.0, true), (250.0, true)]);
      expect([for (final w in water) w.at], contains(DateTime(2026, 12, 10, 9)));
      expect(find.text('Đã thêm 250 ml · tổng 500 ml'), findsOneWidget);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(await env.journal.waterOn(_day), hasLength(1));
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsNWidgets(2), reason: '09:00 trở lại chưa đánh dấu');
    });
  });

  testWidgets('Hôm nay: tổng thật đã uống và các lần ngoài thời gian biểu tách khỏi tổng của lịch (mục 4.2)', (
    tester,
  ) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      await env.seedNoon();
      await env.journal.addWater(DateTime(2026, 12, 10, 8, 15), 50);
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
      final glow = tester.widget<AmbientTopGlow>(find.byType(AmbientTopGlow));
      expect(glow.color, tester.element(find.byType(AmbientTopGlow)).dsColors.series4.color);
      expect(glow.opacity, 0.8);
      expect(find.text('Đã uống hôm nay: 300 ml'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ngoài thời gian biểu'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ngoài thời gian biểu'), findsOneWidget);
      expect(find.text('50 ml'), findsOneWidget);
    });
  });

  testWidgets('chế độ thận trọng có dòng nhắc chung; màn không có phần trăm hay thanh tiến độ', (tester) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env(
        settings: const SettingsData(
          consentProfile: (
            ageYears: 30,
            ageEnteredOn: '2026-12-01',
            sex: null,
            caution: true,
            cautionAnsweredOn: '2026-12-01',
          ),
        ),
      );
      await env.seedNoon();
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
      expect(find.textContaining('Các mức trong app dành cho người khỏe mạnh.'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.byWidgetPredicate((w) => w is ProgressIndicator), findsNothing);
    });
  });

  testWidgets('"Đã uống" ghi đúng giờ hẹn, không phải lúc bấm', (tester) async {
    var now = DateTime(2026, 12, 10, 11, 5);
    await withClock(Clock(() => now), () async {
      final env = _Env();
      await env.journal.createWaterSchedule(const [(timeOfDay: 660, ml: 250)], now: DateTime(2026, 12, 10, 6));
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));
      now = DateTime(2026, 12, 10, 11, 45);
      await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
      await tester.pumpAndSettle();
      expect((await env.journal.waterOn(_day)).single.at, DateTime(2026, 12, 10, 11));
    });
  });

  testWidgets('tắt: không còn hai mục, các giờ vẫn sửa được; bật lại có thông báo nhỏ', (tester) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      await env.seedNoon();
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect((await env.journal.waterSchedule())!.enabled, isFalse);
      expect(find.text('Đang tắt, không nhắc'), findsOneWidget);
      expect(find.text('Hôm nay'), findsNothing);
      expect(find.text('Các giờ'), findsNothing);
      expect(find.text('07:00'), findsOneWidget, reason: 'danh sách giờ');
      expect(find.text('Thêm giờ'), findsOneWidget);
      expect(find.text('Đã tắt thời gian biểu uống nước'), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Đã bật. Hôm nay nhắc từ 13:00'), findsOneWidget);
      expect(find.text('Hôm nay'), findsOneWidget);
    });
  });

  testWidgets('xóa (hỏi trước) rồi Hoàn tác: đủ giờ và dấu', (tester) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      await env.seedNoon();
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterScheduleScreen(viewModel: vm));

      await tester.tap(find.byTooltip('Tùy chọn thời gian biểu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa thời gian biểu'));
      await tester.pumpAndSettle();
      expect(find.text('Xóa thời gian biểu uống nước?'), findsOneWidget);
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(await env.journal.waterSchedule(), isNull);
      expect(find.text('Tạo nhanh'), findsOneWidget);
      expect(find.text('Đã xóa thời gian biểu uống nước'), findsOneWidget);

      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect((await env.journal.waterSchedule())!.slots, hasLength(8));
      expect(await env.journal.waterOccurrencesOn(_day), hasLength(2));
      expect(find.text('Đã uống 07:05'), findsOneWidget);
    });
  });

  for (final (width, scale) in [(320.0, 1.0), (360.0, 2.0)]) {
    testWidgets('Hôm nay ở $width dp, chữ ${(scale * 100).round()}%: không tràn', (tester) async {
      await withClock(Clock.fixed(_noon), () async {
        usePhoneViewport(tester, size: Size(width, 800));
        final env = _Env();
        await env.seedNoon();
        final vm = env.scheduleVm();
        addTearDown(vm.dispose);
        await pumpScreen(
          tester,
          MediaQuery(
            data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale)),
            child: WaterScheduleScreen(viewModel: vm),
          ),
        );
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(find.text('Các giờ'), 200, scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text('Các giờ'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('Tạo nhanh: sẵn giờ thức dậy, giờ đi ngủ, cách 2 giờ; chọn 200 ml thì xem trước có tổng; tạo được', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 5)), () async {
      final env = _Env(settings: const SettingsData(dayTimes: DayTimesSettings(wake: 420, sleep: 1290)));
      final vm = WaterCreateViewModel(waterSchedule: env.water, settings: env.settings);
      addTearDown(vm.dispose);
      await _push(tester, WaterCreateScreen(viewModel: vm));
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('21:30'), findsOneWidget);
      expect(find.text('8 giờ'), findsOneWidget, reason: 'chưa chọn lượng thì chỉ có số giờ');
      expect(find.text('07:00 · 09:00 · 11:00 · 13:00 · 15:00 · 17:00 · 19:00 · 21:00'), findsOneWidget);
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Tạo')).onPressed, isNull);

      await tester.tap(find.text('200'));
      await tester.pumpAndSettle();
      expect(find.text('8 giờ · 1.600 ml/ngày'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Tạo'));
      await tester.pumpAndSettle();
      final s = (await env.journal.waterSchedule())!;
      expect((s.enabled, s.slots.length, s.totalMl), (true, 8, 1600));
    });
  });

  testWidgets('Tạo nhanh: "Đến" sớm hơn "Từ" thì báo lỗi, không tạo được; số khác sai thì báo', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 5)), () async {
      final env = _Env(settings: const SettingsData(dayTimes: DayTimesSettings(wake: 420, sleep: 1290)));
      final vm = WaterCreateViewModel(waterSchedule: env.water, settings: env.settings);
      addTearDown(vm.dispose);
      await pumpScreen(tester, WaterCreateScreen(viewModel: vm));
      vm.setTo(360);
      await tester.pumpAndSettle();
      expect(find.text('Giờ “Đến” sớm hơn giờ “Từ”.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '6000');
      await tester.pumpAndSettle();
      expect(find.text('Nhập lượng nước từ 1 đến 5.000 ml.'), findsOneWidget);
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Tạo')).onPressed, isNull);
    });
  });

  testWidgets('Thêm giờ: trùng giờ thì báo; giờ đã qua tính từ mai; Sửa giờ bỏ được giờ, giờ cuối thì xóa cả', (
    tester,
  ) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      await env.journal.createWaterSchedule(const [(timeOfDay: 420, ml: 250)], now: DateTime(2026, 12, 10, 6));
      final add = WaterSlotViewModel(waterSchedule: env.water);
      addTearDown(add.dispose);
      await _push(tester, WaterSlotScreen(viewModel: add));
      expect(find.text('Chọn giờ'), findsOneWidget);
      add.setTime(420);
      await tester.tap(find.text('150'));
      await tester.pumpAndSettle();
      expect(find.text('Đã có giờ 07:00.'), findsOneWidget);
      add.setTime(600);
      await tester.pumpAndSettle();
      expect(find.text('10:00 hôm nay đã qua, tính từ ngày mai.'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Thêm'));
      await tester.pumpAndSettle();
      expect([for (final s in (await env.journal.waterSchedule())!.slots) s.timeOfDay], [420, 600]);

      final slot = (await env.journal.waterSchedule())!.slots.last;
      final edit = WaterSlotViewModel(waterSchedule: env.water, editing: slot);
      addTearDown(edit.dispose);
      await _push(tester, WaterSlotScreen(viewModel: edit));
      expect(find.text('Sửa giờ 10:00'), findsOneWidget);
      await tester.tap(find.text('Bỏ giờ này'));
      await tester.pumpAndSettle();
      expect(find.text('Bỏ giờ 10:00?'), findsOneWidget);
      await tester.tap(find.text('Bỏ giờ'));
      await tester.pumpAndSettle();
      expect((await env.journal.waterSchedule())!.slots, hasLength(1));

      final last = (await env.journal.waterSchedule())!.slots.single;
      final editLast = WaterSlotViewModel(waterSchedule: env.water, editing: last);
      addTearDown(editLast.dispose);
      await _push(tester, WaterSlotScreen(viewModel: editLast));
      await tester.tap(find.text('Bỏ giờ này'));
      await tester.pumpAndSettle();
      expect(find.text('Xóa thời gian biểu uống nước?'), findsOneWidget, reason: 'giờ cuối cùng');
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(await env.journal.waterSchedule(), isNull);
    });
  });

  testWidgets('Tạo nhanh, Thêm giờ: chưa đổi gì thì đóng ngay, đã đổi thì hỏi "Bỏ thay đổi?"', (tester) async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      final create = WaterCreateViewModel(waterSchedule: env.water, settings: env.settings);
      final add = WaterSlotViewModel(waterSchedule: env.water);
      addTearDown(create.dispose);
      addTearDown(add.dispose);
      for (final (screen, change) in <(Widget, VoidCallback)>[
        (WaterCreateScreen(viewModel: create), () => create.setInterval(180)),
        (WaterSlotScreen(viewModel: add), () => add.setTime(600)),
      ]) {
        await _push(tester, screen);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byType(screen.runtimeType), findsNothing);

        await _push(tester, screen);
        change();
        await tester.pump();
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
        expect(find.text('Bỏ thay đổi?'), findsOneWidget);
        await tester.tap(find.text('Ở lại'));
        await tester.pumpAndSettle();
        expect(find.byType(screen.runtimeType), findsOneWidget);
      }
    });
  });

  test('ViewModel: giờ đầu còn nhắc hôm nay; công tắc gạt ngay trong lúc lưu', () async {
    await withClock(Clock.fixed(_noon), () async {
      final env = _Env();
      await env.seedNoon();
      final vm = env.scheduleVm();
      addTearDown(vm.dispose);
      await pumpEventQueue();
      expect(vm.firstRemainingToday, 13 * 60);
      expect(vm.todaySlots.map((s) => s.phase), [
        ScheduleWindowPhase.taken,
        ScheduleWindowPhase.overdue,
        ScheduleWindowPhase.inWindow,
        ScheduleWindowPhase.early,
        ScheduleWindowPhase.skipped,
        ScheduleWindowPhase.early,
        ScheduleWindowPhase.early,
        ScheduleWindowPhase.early,
      ]);
      final off = vm.setEnabled.execute(false);
      expect(vm.enabled, isFalse, reason: 'gạt ngay, không chờ lưu xong');
      await off;
      await pumpEventQueue();
      expect(vm.enabled, isFalse);
    });
  });
}
