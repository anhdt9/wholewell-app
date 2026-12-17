// Lần uống hôm nay và sheet Đến giờ uống (PR 6.6b): ViewModel và màn, dùng bản giả repository. Luồng thật từ thông
// báo (hộp hết hạn, báo vượt giới hạn) nằm ở test/schedule_reminders_test.dart.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/supplement_dose_repository.dart';
import 'package:wholewell/ui/schedule/view_models/reminder_confirm_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/today_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/reminder_confirm_sheet.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';
import 'package:wholewell/ui/schedule/widgets/today_doses_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/golden.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 29, 8, 30);
final _today = dayKey(_now);
final _yesterday = dayKey(_now.subtract(const Duration(days: 1)));

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);
const _vitC = Product(5, 'Vitamin C', CountUnit.tablet, 2);

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

Schedule _at(int id, int productId, int minutes, {double servings = 1}) =>
    Schedule(id, productId, minutes, servings, '2026-11-01', null);

class _Fakes {
  _Fakes({List<Product> products = const [_zinc, _vitC]})
    : supplements = FakeSupplementRepository((
        products: [for (final p in products) _summary(p)],
        ingredients: const <int, List<ProductIngredient>>{},
      ));

  final schedules = FakeScheduleRepository();
  final FakeSupplementRepository supplements;
  final journalDay = FakeJournalDayRepository();
  final doses = FakeSupplementDoseRepository();
  final notifications = FakeNotificationService();

  TodayDosesViewModel todayDoses() {
    final vm = TodayDosesViewModel(
      schedules: schedules,
      supplements: supplements,
      settings: FakeSettingsRepository(SettingsData.empty),
      journalDay: journalDay,
      doses: doses,
      pack: testPack,
      now: () => _now,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  ReminderConfirmViewModel reminder(int minutes, {List<int> ids = const []}) {
    final vm = ReminderConfirmViewModel(
      schedules: schedules,
      supplements: supplements,
      journalDay: journalDay,
      doses: doses,
      notifications: notifications,
      pack: testPack,
      timeOfDay: minutes,
      scheduleIds: ids,
      now: () => _now,
    );
    addTearDown(vm.dispose);
    return vm;
  }
}

void main() {
  test('rà soát P1-2: Hoàn tác lần uống theo lịch chạy được sau khi đối tượng giữ thao tác đã hủy', () async {
    final journalDay = FakeJournalDayRepository();
    final actions = ScheduledDoseActions(doses: FakeSupplementDoseRepository(), journalDay: journalDay);
    final undo = actions.undoFor(7);
    actions.dispose(); // như ReminderConfirmViewModel bị hủy khi thông báo nhỏ còn hiện
    await undo();
    await pumpEventQueue();
    expect(journalDay.deleted, ['dose:7']);
  });

  test('ViewModel: nhóm theo giờ, pha từng lần, lần uống đã ghi, bỏ qua và hủy bỏ qua', () async {
    final f = _Fakes();
    final s1 = _at(1, 4, 8 * 60);
    final s2 = _at(2, 5, 8 * 60);
    final s3 = _at(3, 4, 21 * 60);
    f.schedules.setDay(_today, (
      schedules: [s3, s1, s2],
      occurrences: [
        Occurrence(1, _today, OccurrenceStatus.taken, 7),
        Occurrence(2, _today, OccurrenceStatus.skipped, null),
      ],
    ));
    final dose = DoseEntry(
      id: 7,
      at: DateTime(2026, 11, 29, 8, 5),
      day: _today,
      productId: 4,
      name: 'Kẽm 15',
      kind: DoseKind.scheduled,
      servings: 1,
      packVersion: 'test',
      lines: const [],
      deductions: const [],
    );
    f.journalDay.setDay(_now, DayJournalData(foods: [], doses: [dose], workouts: [], last7: [], workouts7: []));

    final vm = f.todayDoses();
    expect(vm.times, [8 * 60, 21 * 60]);
    expect(vm.schedulesAt(8 * 60).map((s) => s.id), [1, 2]);
    expect(vm.phaseOf(s1, _now), ScheduleWindowPhase.taken);
    expect(vm.phaseOf(s2, _now), ScheduleWindowPhase.skipped);
    expect(vm.phaseOf(s3, _now), ScheduleWindowPhase.early);
    expect(vm.doseOf(s1)?.id, 7);
    expect(vm.doseOf(s2), isNull);
    expect(vm.productOf(5)?.name, 'Vitamin C');
    expect(vm.productOf(99), isNull);

    await vm.skip.execute(OccurrenceRef(3, _today));
    await vm.clearSkip.execute(OccurrenceRef(2, _today));
    expect(f.schedules.calls, ['skip:3:$_today', 'clear:2:$_today']);
  });

  test('ViewModel: trạng thái chung của từng giờ cho dấu trên dòng thời gian', () {
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [
        _at(1, 4, 5 * 60), // đã uống
        _at(2, 4, 5 * 60 + 30), // bỏ qua
        _at(3, 5, 5 * 60 + 30), // đã uống
        _at(4, 4, 6 * 60), // đã uống
        _at(5, 5, 6 * 60), // quá giờ
        _at(6, 4, 8 * 60), // trong khung
        _at(7, 4, 21 * 60), // đã uống sớm
        _at(8, 5, 21 * 60), // chưa tới giờ
      ],
      occurrences: [
        for (final id in [1, 3, 4, 7]) Occurrence(id, _today, OccurrenceStatus.taken, id),
        Occurrence(2, _today, OccurrenceStatus.skipped, null),
      ],
    ));
    final vm = f.todayDoses();
    expect(
      [for (final t in vm.times) vm.slotStatusAt(t, _now)],
      [DoseSlotStatus.taken, DoseSlotStatus.settled, DoseSlotStatus.due, DoseSlotStatus.due, DoseSlotStatus.upcoming],
    );
  });

  testWidgets('màn: dòng thời gian, mỗi giờ một dấu và đường nối; giờ ngang tên và đọc trước lần uống', (tester) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [_at(1, 4, 5 * 60), _at(2, 5, 6 * 60), _at(3, 4, 8 * 60), _at(4, 5, 21 * 60)],
      occurrences: [
        Occurrence(1, _today, OccurrenceStatus.taken, 7),
        Occurrence(2, _today, OccurrenceStatus.skipped, null),
      ],
    ));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));

    // 05:00 đã uống, 06:00 bỏ qua, 08:00 đến giờ; 21:00 chưa tới giờ là vòng viền, không biểu tượng.
    // Dấu trên dòng thời gian cỡ 14, khác biểu tượng đầu nút ("Uống sớm?" cũng dùng đồng hồ).
    Finder mark(IconData icon) => find.byWidgetPredicate((w) => w is Icon && w.icon == icon && w.size == 14);
    expect(mark(AppIcons.markDone), findsOneWidget);
    expect(mark(AppIcons.markSkipped), findsOneWidget);
    expect(mark(AppIcons.markDue), findsOneWidget);
    // Đường nối liền giữa hai giờ: đoạn dưới dấu của giờ này tiếp đoạn ngay trên giờ sau.
    final lines = find.byType(VerticalDivider);
    expect(lines, findsNWidgets(6));
    for (final (i, time) in ['06:00', '08:00', '21:00'].indexed) {
      final below = tester.getRect(lines.at(2 * i));
      final above = tester.getRect(lines.at(2 * i + 1));
      expect(below.bottom, moreOrLessEquals(above.top), reason: time);
      expect(above.bottom, lessThan(tester.getTopLeft(find.text(time)).dy), reason: time);
    }
    expect(tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => t.leading), everyElement(isNull));

    final names = find.textContaining(' viên');
    for (final (i, time) in ['05:00', '06:00', '08:00', '21:00'].indexed) {
      final label = tester.getRect(find.text(time));
      final name = tester.getRect(names.at(i));
      expect(label.center.dy, moreOrLessEquals(name.center.dy, epsilon: 2), reason: time);
      expect(label.right, lessThan(name.left), reason: time);
    }

    // Cụm giờ và dấu vừa đúng hai dòng chữ của dòng danh sách, nên cách đều mép trên và mép dưới.
    final dot = find.ancestor(of: find.byIcon(AppIcons.markDone), matching: find.byType(Container)).first;
    expect(tester.getSize(dot), const Size.square(18), reason: 'dấu cao bằng một dòng phụ (13/18)');
    final row = tester.getRect(find.byType(ListTile).first);
    expect(
      tester.getTopLeft(names.first).dy - row.top,
      moreOrLessEquals(row.bottom - tester.getRect(dot).bottom, epsilon: 1.5),
    );

    final handle = tester.ensureSemantics();
    await tester.pump();
    final spoken = [for (final n in tester.semantics.simulatedAccessibilityTraversal()) n.label];
    final order = [
      for (final text in ['05:00', 'Kẽm 15', '06:00', 'Vitamin C', '08:00']) spoken.indexWhere((l) => l.contains(text)),
    ];
    expect(order, everyElement(isNonNegative), reason: '$spoken');
    expect(order, [...order]..sort(), reason: '$spoken');
    handle.dispose();
  });

  testWidgets('màn: Đã uống ghi lần theo lịch, bấm hai lần khi đang ghi chỉ ghi một lần', (tester) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (schedules: [_at(1, 4, 8 * 60)], occurrences: const []));
    final gate = Completer<void>();
    f.doses.gate = gate.future;
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.text('Kẽm 15 · 1 viên'), findsOneWidget);

    await tester.tap(find.text('Đã uống'));
    await tester.pump();
    await tester.tap(find.text('Đã uống'), warnIfMissed: false);
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(f.doses.calls, ['take:1:$_today:08:30:ask']);
  });

  testWidgets('màn: chỉ còn hộp hết hạn thì hỏi rồi ghi lại với lựa chọn; ghi lỗi báo snack', (tester) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (schedules: [_at(1, 4, 8 * 60)], occurrences: const []));
    f.doses.outcomes.add(const Result.ok(DoseNeedsExpiredChoice()));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));

    await tester.tap(find.text('Đã uống'));
    await tester.pumpAndSettle();
    expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
    await tester.tap(find.text('Trừ'));
    await tester.pumpAndSettle();
    expect(f.doses.calls, ['take:1:$_today:08:30:ask', 'take:1:$_today:08:30:deduct']);

    f.doses.outcomes.add(const Result.error(StorageException('đầy')));
    await tester.tap(find.text('Đã uống'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
  });

  testWidgets(
    'màn: nút theo giờ như thẻ ở Hôm nay: sớm hơn 1 giờ không có nút, trong 1 giờ trước "Uống sớm?", từ đúng giờ '
    '"Đã uống", quá 2 giờ "Đánh dấu"',
    (tester) async {
      final f = _Fakes();
      // Bây giờ 08:30: 10:00 còn 1 giờ 30 phút; 09:20 còn 50 phút; 08:00 đã quá 30 phút; 06:00 đã quá 2 giờ 30 phút.
      f.schedules.setDay(_today, (
        schedules: [_at(1, 4, 6 * 60), _at(2, 4, 8 * 60), _at(3, 5, 9 * 60 + 20), _at(4, 5, 10 * 60)],
        occurrences: const [],
      ));
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
      expect(find.text('Uống sớm?'), findsOneWidget, reason: 'chỉ lần 09:20');
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget, reason: 'chỉ lần 08:00');
      expect(find.text('Đánh dấu'), findsOneWidget, reason: 'chỉ lần 06:00');
      expect(find.text('Bỏ qua'), findsNWidgets(4), reason: 'mọi lần đều bỏ qua được');
    },
  );

  testWidgets('màn: uống sớm hỏi theo lịch hay lần uống thêm; bỏ qua lỗi báo snack', (tester) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (schedules: [_at(3, 5, 9 * 60)], occurrences: const []));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.text('Vitamin C · 2 viên'), findsOneWidget);

    await tester.tap(find.text('Uống sớm?'));
    await tester.pumpAndSettle();
    expect(find.text('Ghi cho lần 09:00 theo lịch hay lần uống thêm?'), findsOneWidget);
    expect(find.text('Uống sớm'), findsOneWidget);
    // Chạm dòng là ghi ngay: không có mũi tên › như dòng mở màn khác.
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.byType(ListTile)), findsNWidgets(2));
    expect(find.descendant(of: sheet, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
    // Đóng bảng thì không ghi.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Lần uống thêm'), findsNothing);
    expect(f.doses.calls, isEmpty);

    await tester.tap(find.text('Uống sớm?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lần uống thêm'));
    await tester.pumpAndSettle();
    expect(f.doses.calls, ['take:3:$_today:08:30:extra:ask']);

    f.schedules.nextWriteError = const StorageException('lỗi');
    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
  });

  testWidgets('màn: có sản phẩm mà chưa có lịch thì mời lập thời gian biểu (đặc tả planner, đợt 1)', (tester) async {
    await pumpScreen(tester, TodayDosesScreen(viewModel: _Fakes().todayDoses()));
    expect(find.text('Chưa có lịch uống.'), findsOneWidget);
    expect(find.text('Lập thời gian biểu'), findsOneWidget);
    expect(find.byTooltip('Thời gian biểu uống'), findsOneWidget);
    expect(find.text('Thêm sản phẩm'), findsNothing);
  });

  testWidgets('màn: lịch một lần (đặt nhắc) ghi "Chỉ hôm nay"; lịch hằng ngày thì không (đặc tả planner, đợt 2)', (
    tester,
  ) async {
    final f = _Fakes();
    final tomorrow = dayKey(DateTime(_now.year, _now.month, _now.day + 1));
    final daily = _at(1, _zinc.id, 8 * 60);
    final once = Schedule(2, _vitC.id, 21 * 60 + 30, 1, _today, tomorrow);
    f.schedules.setDay(_today, (schedules: [daily, once], occurrences: const []));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.text('Chỉ hôm nay'), findsOneWidget);
    expect(
      find.descendant(of: find.widgetWithText(ListTile, 'Vitamin C · 2 viên'), matching: find.text('Chỉ hôm nay')),
      findsOneWidget,
    );
  });

  testWidgets('màn: có thời gian biểu mà không cái nào chạy thì nói chưa có thời gian biểu nào chạy', (tester) async {
    final f = _Fakes();
    f.schedules.setSets(const [ScheduleSet(1, 'Bộ cũ', enabled: false)]);
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.text('Chưa có thời gian biểu nào đang chạy'), findsOneWidget);
    expect(find.text('Mở thời gian biểu'), findsOneWidget);
    expect(find.text('Chưa có lịch uống.'), findsNothing);
  });

  testWidgets('màn: mọi lịch đang tạm dừng thì nói ngày uống lại', (tester) async {
    final f = _Fakes();
    final today = DateTime.parse(_today);
    final resume = dayKey(DateTime(today.year, today.month, today.day + 7));
    f.schedules.setFrom(_today, [Schedule(6, 4, 8 * 60, 1, resume, null)]);
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.textContaining('Lịch uống đang tạm dừng. Uống lại từ'), findsOneWidget);
    expect(find.text('Mở thời gian biểu'), findsOneWidget);
  });

  testWidgets('màn: mọi lịch tạm dừng chưa rõ ngày thì nói chưa rõ ngày uống lại', (tester) async {
    final f = _Fakes();
    f.schedules.setFrom(_today, [const Schedule(6, 4, 8 * 60, 1, indefiniteResumeDay, null)]);
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.text('Lịch uống đang tạm dừng, chưa rõ ngày uống lại.'), findsOneWidget);
    expect(find.textContaining('2999'), findsNothing);
    expect(find.text('Mở thời gian biểu'), findsOneWidget);
  });

  testWidgets('màn: Kho trống thì màn trống có nút Thêm sản phẩm (rà soát UX 04/12, mục 14)', (tester) async {
    await pumpScreen(tester, TodayDosesScreen(viewModel: _Fakes(products: const []).todayDoses()));
    expect(find.text('Thêm sản phẩm'), findsOneWidget);
  });

  testWidgets('màn: Đánh dấu lần quá giờ không nhận giờ chưa tới (rà soát UX 04/12, mục 5)', (tester) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (schedules: [_at(6, 4, 5 * 60)], occurrences: const []));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));

    await tester.tap(find.text('Đánh dấu'));
    await tester.pumpAndSettle();
    await typePickedTime(tester, 9, 0);
    expect(find.text('Giờ này chưa tới.'), findsOneWidget);
    expect(f.doses.calls, isEmpty);

    await tester.tap(find.text('Đánh dấu'));
    await tester.pumpAndSettle();
    await typePickedTime(tester, 5, 10);
    expect(f.doses.calls, ['take:6:$_today:05:10:ask']);
  });

  testWidgets('màn: nút ghi cả giờ, từ hai lần chưa đánh dấu: trong khung "Đã uống cả N", quá giờ "Đánh dấu cả N"', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [_at(1, 4, 8 * 60), _at(2, 5, 8 * 60), _at(6, 4, 5 * 60), _at(7, 5, 5 * 60)],
      occurrences: const [],
    ));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));

    // 08:00 đang trong khung: ghi cả hai cùng giờ lúc chạm, một giao dịch.
    expect(find.text('Đã uống cả 2'), findsOneWidget);
    expect(find.text('Đánh dấu cả 2'), findsOneWidget);
    await tester.tap(find.text('Đã uống cả 2'));
    await tester.pumpAndSettle();
    expect(f.doses.calls, ['takeAll:1,2:08:30:ask']);

    // 05:00 đã quá giờ: hỏi giờ đã uống một lần; giờ chưa tới thì không ghi.
    await tester.tap(find.text('Đánh dấu cả 2'));
    await tester.pumpAndSettle();
    await typePickedTime(tester, 9, 0);
    expect(find.text('Giờ này chưa tới.'), findsOneWidget);
    expect(f.doses.calls, hasLength(1));
    await tester.tap(find.text('Đánh dấu cả 2'));
    await tester.pumpAndSettle();
    await typePickedTime(tester, 5, 10);
    expect(f.doses.calls, ['takeAll:1,2:08:30:ask', 'takeAll:6,7:05:10:ask']);
  });

  testWidgets('màn: không hiện nút ghi cả giờ khi chỉ còn một lần chưa đánh dấu, chưa tới giờ, hoặc đã bỏ qua', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [
        _at(1, 4, 5 * 60), // đã uống
        _at(2, 5, 5 * 60), // quá giờ: một lần còn lại
        _at(3, 4, 8 * 60), // trong khung
        _at(4, 5, 8 * 60), // bỏ qua
        _at(5, 4, 21 * 60), // chưa tới giờ
        _at(6, 5, 21 * 60), // chưa tới giờ
      ],
      occurrences: [
        Occurrence(1, _today, OccurrenceStatus.taken, 7),
        Occurrence(4, _today, OccurrenceStatus.skipped, null),
      ],
    ));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.textContaining('Đã uống cả'), findsNothing);
    expect(find.textContaining('Đánh dấu cả'), findsNothing);
  });

  testWidgets(
    'màn: lịch hôm nay vượt giới hạn an toàn thì thẻ chi tiết nằm ngay đầu nội dung; không vượt thì không có',
    (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      ProductIngredient zinc(double mg) => ProductIngredient(
        id: 1,
        productId: 4,
        nutrientId: 'zinc',
        freeName: null,
        form: 'unknown',
        amountPerServing: mg,
        unit: 'mg',
        labelAmount: mg,
        labelUnit: 'mg',
        isCompound: false,
        origin: IngredientOrigin.manual,
        confirmed: true,
      );
      TodayDosesViewModel vmWith(double mg) {
        final f = _Fakes();
        f.schedules.setDay(_today, (schedules: [_at(1, 4, 8 * 60)], occurrences: const []));
        final vm = TodayDosesViewModel(
          schedules: f.schedules,
          supplements: FakeSupplementRepository((
            products: [_summary(_zinc)],
            ingredients: {
              4: [zinc(mg)],
            },
          )),
          settings: FakeSettingsRepository(
            const SettingsData(
              profile: Profile(
                ageYears: 30,
                sex: Sex.female,
                heightCm: 160,
                weightKg: 55,
                activityLevel: ActivityLevel.active,
              ),
            ),
          ),
          journalDay: f.journalDay,
          doses: f.doses,
          pack: testPack,
          now: () => _now,
        );
        addTearDown(vm.dispose);
        return vm;
      }

      // Kẽm 60 mg một ngày, giới hạn 40 mg: thẻ có chất, lượng theo lịch, giới hạn và mức vượt, nằm trên giờ đầu tiên.
      await pumpScreen(tester, TodayDosesScreen(viewModel: vmWith(60)));
      expect(find.text('Lịch hôm nay vượt giới hạn an toàn'), findsOneWidget);
      // Khung tóm tắt như Hôm nay (đặc tả ul-card-unify): tên, lượng theo lịch đỏ; giới hạn và mức vượt có đơn vị.
      final row = find.byType(UlFlagRow);
      expect(find.descendant(of: row, matching: find.text('Kẽm')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('60\u00a0mg')), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Giới hạn 40\u00a0mg/ngày · vượt 20\u00a0mg (50%)')),
        findsOneWidget,
        reason: 'có đơn vị, không số trần',
      );
      expect(find.textContaining('theo lịch'), findsNothing);
      expect(
        find.bySemanticsLabel('Kẽm, 60\u00a0mg, giới hạn 40\u00a0mg mỗi ngày, vượt 20\u00a0mg, 50%. Xem cảnh báo lịch'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Lịch hôm nay vượt giới hạn an toàn')).dy,
        lessThan(tester.getTopLeft(find.text('08:00')).dy),
      );
      // Chạm một chất mở bảng đầy đủ, chỉ để xem; chạm tiêu đề không mở.
      await tester.tap(find.text('Lịch hôm nay vượt giới hạn an toàn'));
      await tester.pumpAndSettle();
      expect(find.text('Lịch này vượt giới hạn an toàn'), findsNothing);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Lịch này vượt giới hạn an toàn'), findsOneWidget);
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Giới hạn 40\u00a0mg/ngày · vượt 20\u00a0mg (50%)')),
        findsOneWidget,
      );
      expect(find.descendant(of: sheet, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();

      await pumpScreen(tester, TodayDosesScreen(viewModel: vmWith(10)));
      expect(find.text('Lịch hôm nay vượt giới hạn an toàn'), findsNothing);
    },
  );

  test('sheet Đến giờ uống: lần chưa đánh dấu của hôm nay theo giờ và lịch; không có thì của hôm qua', () async {
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [_at(1, 4, 8 * 60), _at(2, 5, 8 * 60), _at(3, 4, 21 * 60)],
      occurrences: [Occurrence(2, _today, OccurrenceStatus.skipped, null)],
    ));
    f.schedules.setDay(_yesterday, (schedules: [_at(9, 4, 23 * 60 + 30)], occurrences: const []));

    final morning = f.reminder(8 * 60);
    await morning.load.execute();
    expect(morning.items.map((it) => (it.schedule.id, it.day, it.product?.name)), [(1, _today, 'Kẽm 15')]);
    expect(morning.selectedCount, 1);

    final byId = f.reminder(21 * 60, ids: [99]);
    await byId.load.execute();
    expect(byId.items, isEmpty);

    final lateNight = f.reminder(23 * 60 + 30);
    await lateNight.load.execute();
    expect(lateNight.items.map((it) => (it.schedule.id, it.day)), [(9, _yesterday)]);
  });

  testWidgets('sheet Đến giờ uống: không còn lần nào cần ghi thì báo, không mở bảng (rà soát UX 04/12, mục 7)', (
    tester,
  ) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [_at(1, 4, 8 * 60)],
      occurrences: [Occurrence(1, _today, OccurrenceStatus.taken, 7)],
    ));
    final vm = f.reminder(8 * 60);
    late BuildContext ctx;
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    unawaited(showReminderConfirmSheet(ctx, vm));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Không còn lần uống nào cần ghi.'), findsOneWidget);
  });

  testWidgets('sheet Đến giờ uống: ghi các lần đã chọn theo giờ chọn; vượt giới hạn thì báo trên thông báo', (
    tester,
  ) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (schedules: [_at(1, 4, 8 * 60), _at(2, 5, 8 * 60)], occurrences: const []));
    f.doses.outcomes.add(
      const Result.ok(
        DoseLogged(
          FoodLogFeedback(
            summary: TextSummary('Đã ghi'),
            savedDoseId: 1,
            newUlFlags: [UlFlag('zinc', UlFlagKind.daily, 50, 40, UlScope.total)],
          ),
        ),
      ),
    );
    final vm = f.reminder(8 * 60);
    late BuildContext ctx;
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    unawaited(showReminderConfirmSheet(ctx, vm));
    await tester.pumpAndSettle();
    expect(find.text('Đến giờ uống · 08:00'), findsOneWidget);
    expect(find.text('Ghi đã chọn (2)'), findsOneWidget);
    // Màn thử thấp: danh sách cuộn trong bảng, nút ghim đáy.
    await tester.ensureVisible(find.text('Vitamin C'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vitamin C'));
    await tester.pumpAndSettle();
    expect(find.text('Ghi đã chọn (1)'), findsOneWidget);

    await tester.tap(find.text('Ghi đã chọn (1)'));
    await tester.pumpAndSettle();
    expect(f.doses.calls, ['take:1:$_today:08:30:ask']);
    expect(f.notifications.ulAlertCount, 1);
  });

  testWidgets('màn: mở với giờ uống thì khung giờ đó ở đầu vùng nhìn (rà soát UX 09/12/2026, U2)', (tester) async {
    final f = _Fakes();
    f.schedules.setDay(_today, (
      schedules: [for (var h = 5; h <= 20; h++) _at(h, h.isEven ? 4 : 5, h * 60)],
      occurrences: const [],
    ));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses(), initialTime: 12 * 60));
    final listTop = tester.getTopLeft(find.byType(ListView)).dy;
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, greaterThan(0));
    expect(tester.getTopLeft(find.text('12:00')).dy - listTop, inInclusiveRange(0, 32));
  });

  testWidgets('màn: mở với giờ không còn trong lịch hôm nay thì mở ở đầu (U2)', (tester) async {
    final f2 = _Fakes();
    f2.schedules.setDay(_today, (
      schedules: [for (var h = 5; h <= 20; h++) _at(h, h.isEven ? 4 : 5, h * 60)],
      occurrences: const [],
    ));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f2.todayDoses(), initialTime: 19 * 60 + 15));
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, 0);
    expect(find.text('05:00'), findsOneWidget);
  });

  testWidgets('màn: đọc lịch lỗi thì báo lỗi kèm Thử lại, không quay vòng tải mãi (rà soát sâu 09/12, P1-1)', (
    tester,
  ) async {
    final f = _Fakes()..schedules.dayReadError = Exception('đọc lỗi');
    f.schedules.setDay(_today, (schedules: [_at(6, 4, 9 * 60)], occurrences: const []));
    await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()));
    expect(find.text('Không tải được dữ liệu.'), findsOneWidget);
    expect(find.byType(DelayedProgress), findsNothing);

    f.schedules.dayReadError = null;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Không tải được dữ liệu.'), findsNothing);
    expect(find.text('09:00'), findsOneWidget);
  });

  testWidgets('màn: không hiện lưu ý lịch dưới từng giờ (đợt sửa lỗi 1, mục 1)', (tester) async {
    const calcium = ProductIngredient(
      id: 1,
      productId: 5,
      nutrientId: 'calcium',
      freeName: null,
      form: 'unknown',
      amountPerServing: 600,
      unit: 'mg',
      labelAmount: 600,
      labelUnit: 'mg',
      isCompound: false,
      origin: IngredientOrigin.manual,
      confirmed: true,
    );
    final f = _Fakes();
    final vm = TodayDosesViewModel(
      schedules: f.schedules,
      supplements: FakeSupplementRepository((
        products: [_summary(_zinc), _summary(_vitC)],
        ingredients: const {
          5: [calcium],
        },
      )),
      settings: FakeSettingsRepository(SettingsData.empty),
      journalDay: f.journalDay,
      doses: f.doses,
      pack: testPack,
      now: () => _now,
    );
    addTearDown(vm.dispose);
    f.schedules.setDay(_today, (schedules: [_at(1, 5, 480), _at(2, 4, 480)], occurrences: const []));
    await pumpScreen(tester, TodayDosesScreen(viewModel: vm));
    expect(find.textContaining('Vitamin C'), findsWidgets);
    expect(find.byType(SafetyNote), findsNothing);
    expect(find.textContaining('Canxi'), findsNothing);
  });

  group('kiểm giao diện 03/12/2026', () {
    // Đo bằng phông của app: phông thử (mỗi chữ là ô vuông) rộng gấp rưỡi chữ thật, làm thông báo nhỏ "Hoàn tác ✕"
    // tràn giả ở 200%. Nạp trước khi dựng cây để thông báo đổi phông không rơi vào giữa một test.
    setUpAll(loadAppFonts);

    final many = [for (var i = 0; i < 6; i++) Product(10 + i, 'Sản phẩm bổ sung số ${i + 1}', CountUnit.tablet, 1)];

    Future<void> openSheet(WidgetTester tester, Size size, double textScale) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final f = _Fakes(products: many);
      f.schedules.setDay(_today, (schedules: [for (final p in many) _at(p.id, p.id, 8 * 60)], occurrences: const []));
      final vm = f.reminder(8 * 60);
      late BuildContext ctx;
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.shrink();
            },
          ),
        ),
        settle: false,
      );
      await tester.pumpAndSettle();
      unawaited(showReminderConfirmSheet(ctx, vm));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Nút ghi luôn trong màn (cuộn tới nếu cần) và bấm được: ghi đủ 6 lần.
      final button = find.text('Ghi đã chọn (6)');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      // Cả 6 lần ghi trong một giao dịch (đặc tả audit-ux-2026-12, mục A).
      expect(f.doses.calls, [startsWith('takeAll:')]);
      expect(f.doses.calls.single.split(':')[1].split(','), hasLength(6));
    }

    testWidgets('sheet Đến giờ uống 6 sản phẩm, dọc, chữ 200%: không tràn, nút ghi bấm được', (tester) async {
      await openSheet(tester, const Size(360, 740), 2);
    });

    testWidgets('sheet Đến giờ uống 6 sản phẩm, xoay ngang, chữ 100%', (tester) async {
      await openSheet(tester, const Size(740, 360), 1);
    });

    testWidgets('sheet Đến giờ uống 6 sản phẩm, xoay ngang, chữ 200%', (tester) async {
      await openSheet(tester, const Size(740, 360), 2);
    });

    testWidgets('dòng thời gian 360 dp, chữ 200%, tên dài: giờ một dòng, các giờ không đè lên nhau', (tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const long = Product(4, 'Viên tổng hợp vitamin và khoáng chất cho người trưởng thành', CountUnit.tablet, 1);
      final f = _Fakes(products: [long]);
      f.schedules.setDay(_today, (
        schedules: [_at(1, 4, 5 * 60), _at(2, 4, 8 * 60), _at(3, 4, 21 * 60)],
        occurrences: [Occurrence(1, _today, OccurrenceStatus.taken, 7)],
      ));
      // Lần đã uống có mũi tên ở đuôi: dòng hẹp nhất, từng đè lên giờ sau (lỗi E5).
      final dose = DoseEntry(
        id: 7,
        at: DateTime(2026, 11, 29, 5, 5),
        day: _today,
        productId: 4,
        name: long.name,
        kind: DoseKind.scheduled,
        servings: 1,
        packVersion: 'test',
        lines: const [],
        deductions: const [],
      );
      f.journalDay.setDay(_now, DayJournalData(foods: [], doses: [dose], workouts: [], last7: [], workouts7: []));
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()), settle: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final tiles = find.byType(ListTile);
      expect(tiles, findsNWidgets(3));
      for (var i = 1; i < 3; i++) {
        expect(tester.getRect(tiles.at(i)).top, greaterThanOrEqualTo(tester.getRect(tiles.at(i - 1)).bottom));
      }
      final names = find.textContaining('Viên tổng hợp');
      for (final (i, time) in ['05:00', '08:00', '21:00'].indexed) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(time));
        final boxes = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 5));
        expect({for (final b in boxes) b.top.round()}, hasLength(1), reason: time);
        // Giờ canh giữa dòng tên đầu tiên (chữ 16 × 200%, cao dòng 1,5 → 48 dp).
        expect(
          tester.getRect(find.text(time)).center.dy,
          moreOrLessEquals(tester.getRect(names.at(i)).top + 24, epsilon: 3),
        );
      }
    });

    testWidgets('nút ghi cả giờ 360 dp, chữ 200%: nhãn một dòng, bấm được', (tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final f = _Fakes();
      f.schedules.setDay(_today, (
        schedules: [_at(1, 4, 8 * 60), _at(2, 5, 8 * 60), _at(3, 4, 5 * 60), _at(4, 5, 5 * 60)],
        occurrences: const [],
      ));
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()), settle: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final label in ['Đã uống cả 2', 'Đánh dấu cả 2']) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
        final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: label.length));
        expect({for (final b in boxes) b.top.round()}, hasLength(1), reason: '$label một dòng');
        expect(
          tester.getSize(find.ancestor(of: find.text(label), matching: find.byType(FilledButton))).height,
          greaterThanOrEqualTo(AppSize.minTarget),
        );
      }
    });

    testWidgets('dòng lần uống tên dài, rộng 390: tên không bị bóp quá 2 dòng', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const long = Product(4, 'Viên tổng hợp vitamin và khoáng chất cho người trưởng thành', CountUnit.tablet, 1);
      final f = _Fakes(products: [long]);
      f.schedules.setDay(_today, (schedules: [_at(1, 4, 8 * 60)], occurrences: const []));
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.todayDoses()), settle: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final name = find.textContaining('Viên tổng hợp');
      expect(name, findsOneWidget);
      // Nút luôn nằm dưới tên; tên dùng hết bề rộng dòng.
      final tile = find.ancestor(of: name, matching: find.byType(ListTile));
      final buttons = find.descendant(of: tile, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
      expect(buttons, findsNWidgets(2));
      for (final b in buttons.evaluate()) {
        expect(tester.getTopLeft(find.byWidget(b.widget)).dy, greaterThanOrEqualTo(tester.getBottomLeft(name).dy));
      }
      final box = tester.renderObject<RenderParagraph>(name);
      expect(box.constraints.maxWidth, greaterThanOrEqualTo(tester.getSize(tile).width - 16 - 24 - 40));
    });
  });
}
