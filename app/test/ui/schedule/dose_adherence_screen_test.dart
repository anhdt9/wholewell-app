// Màn Xem lại lịch uống (thiết kế dose-adherence): tổng, khối theo lịch, lưới ngày đọc được bằng trình đọc màn hình,
// đổi 7 · 30 ngày, trống, lỗi; chuỗi mới không chấm điểm.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart' show DayStatusGrid, PillSegmented;
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:wholewell/ui/schedule/view_models/dose_adherence_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/dose_adherence_screen.dart';

import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../helpers/pump_app.dart';

/// Thứ sáu 11/12/2026 09:00: 7 ngày qua là 4/12 tới 10/12.
final _now = DateTime(2026, 12, 11, 9);

ProductSummary _summary(int id, String name) => ProductSummary(
  product: Product(id, name, CountUnit.tablet, 1),
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

FakeScheduleRepository _repo() => FakeScheduleRepository()
  ..adherence = (
    schedules: const [
      Schedule(1, 1, 8 * 60, 1, '2026-11-01', null),
      Schedule(2, 2, 22 * 60, 1, '2026-11-20', '2026-12-08'),
    ],
    occurrences: [
      for (final d in ['2026-12-04', '2026-12-05', '2026-12-06', '2026-12-08', '2026-12-10'])
        Occurrence(1, d, OccurrenceStatus.taken, null),
      const Occurrence(1, '2026-12-07', OccurrenceStatus.skipped, null),
      const Occurrence(1, '2026-12-11', OccurrenceStatus.taken, null),
    ],
    doses: const [],
    products: [_summary(1, 'Magie'), _summary(2, 'Kẽm')],
  );

DoseAdherenceViewModel _vm(FakeScheduleRepository repo) {
  DoseAdherenceViewModel.resetRememberedDays();
  final vm = DoseAdherenceViewModel(schedules: repo);
  addTearDown(vm.dispose);
  return vm;
}

const _newKeys = [
  'adherenceTitle',
  'adherence30Days',
  'adherenceRange',
  'adherenceTotal',
  'adherenceSub',
  'adherenceExtra',
  'adherenceToday',
  'adherenceBySchedule',
  'adherenceRowCounts',
  'adherenceEnded',
  'adherencePaused',
  'adherencePausedNow',
  'adherenceLegendTaken',
  'adherenceLegendSkipped',
  'adherenceLegendUnmarked',
  'adherenceLegendNotDue',
  'adherenceCellTaken',
  'adherenceCellSkipped',
  'adherenceCellUnmarked',
  'adherenceCellUnmarkedTap',
  'adherenceCellNotDue',
  'adherenceEmpty',
  'adherenceLoadFailed',
];

void main() {
  testWidgets('7 ngày: tổng, hôm nay riêng, khối theo giờ, lịch đã kết thúc, ô đọc được và ô chưa đánh dấu là nút', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1600));
    await withClock(Clock.fixed(_now), () async {
      final vm = _vm(_repo());
      await pumpScreen(tester, DoseAdherenceScreen(viewModel: vm));

      expect(find.text('04/12–10/12 · tính tới hôm qua'), findsOneWidget);
      // Magie 5/7; Kẽm 4/12–7/12 đến hạn, chưa đánh dấu.
      expect(find.text('Đã uống 5 / 11 lần đến hạn (45%)'), findsOneWidget);
      expect(find.text('Bỏ qua 1 · Chưa đánh dấu 5'), findsOneWidget);
      expect(find.text('Hôm nay: 1 / 1 lần đã đánh dấu'), findsOneWidget);
      expect(find.text('08:00  Magie'), findsOneWidget);
      expect(find.text('Đã uống 5 · Bỏ qua 1 · Chưa 1'), findsOneWidget);
      expect(find.text('22:00  Kẽm'), findsOneWidget);
      expect(find.text('Đã kết thúc 07/12'), findsOneWidget);
      expect(tester.getTopLeft(find.text('08:00  Magie')).dy, lessThan(tester.getTopLeft(find.text('22:00  Kẽm')).dy));
      expect(find.byType(DayStatusGrid), findsNWidgets(2));

      expect(find.bySemanticsLabel('T6 04/12: đã uống'), findsWidgets);
      expect(find.bySemanticsLabel('T2 07/12: bỏ qua'), findsOneWidget);
      final open = tester.getSemantics(find.bySemanticsLabel('T4 09/12: chưa đánh dấu, chạm để đánh dấu'));
      expect(open.flagsCollection.isButton, isTrue);
      expect(find.bySemanticsLabel('T3 08/12: không đến hạn'), findsOneWidget);
    });
  });

  testWidgets('đổi sang 30 ngày: khoảng 11/11–10/12, lưới theo tuần; nhớ lựa chọn khi mở lại', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 2400));
    await withClock(Clock.fixed(_now), () async {
      final repo = _repo();
      final vm = _vm(repo);
      await pumpScreen(tester, DoseAdherenceScreen(viewModel: vm));
      await tester.tap(find.text('30 ngày'));
      await tester.pumpAndSettle();
      expect(find.text('11/11–10/12 · tính tới hôm qua'), findsOneWidget);
      // Ô quá 7 ngày không mở được màn "Lần chưa đánh dấu".
      final old = tester.getSemantics(find.bySemanticsLabel('T6 20/11: chưa đánh dấu').first);
      expect(old.flagsCollection.isButton, isFalse);
      final reopened = DoseAdherenceViewModel(schedules: repo);
      addTearDown(reopened.dispose);
      expect(reopened.days, 30);
      expect(tester.widget<PillSegmented<int>>(find.byType(PillSegmented<int>)).selected, 30);
    });
  });

  testWidgets('không có lịch nào đến hạn: chữ trống; đọc lỗi: Thử lại', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final empty = FakeScheduleRepository();
      await pumpScreen(tester, DoseAdherenceScreen(viewModel: _vm(empty)));
      expect(find.text('Chưa có lịch uống nào trong 7 ngày qua.'), findsOneWidget);

      final failing = FakeScheduleRepository()..adherenceError = Exception('x');
      await pumpScreen(tester, DoseAdherenceScreen(viewModel: _vm(failing)));
      expect(find.text('Chưa đọc được lịch uống.'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });

  test('chuỗi mới không chấm điểm (không "tốt", "kém", "chuỗi", "huy hiệu")', () {
    final arb = jsonDecode(File('lib/l10n/app_vi.arb').readAsStringSync()) as Map<String, dynamic>;
    for (final key in _newKeys) {
      final text = (arb[key] as String).toLowerCase();
      for (final word in const ['tốt', 'kém', 'chuỗi', 'huy hiệu']) {
        expect(text.contains(word), isFalse, reason: '$key: "$text" có "$word"');
      }
    }
  });
}
