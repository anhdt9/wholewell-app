// Hôm nay, mục vi chất: nút chọn "Hôm nay · 7 ngày" (đặc tả nutrients-7-day-view, thiết kế đã duyệt 09/12/2026). Chế độ
// 7 ngày dùng trung bình của các ngày có ghi (`averageReport`, cùng số với Chi tiết chất); cảnh báo không đổi theo chế độ.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/domain/use_cases/daily_report_use_case.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';
import 'package:wholewell/ui/today/widgets/nutrient_section.dart';
import 'package:wholewell/ui/common/warnings_box.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

/// Đếm số lần đọc món và lần uống trong một khoảng ngày (đổi chế độ không được đọc thêm).
class _CountingJournal extends DriftJournalRepository {
  _CountingJournal() : super(memoryJournalDatabase());

  int rangeReads = 0;

  @override
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay) {
    rangeReads++;
    return super.foodsBetween(fromDay, toDay);
  }

  @override
  Future<List<DoseEntry>> dosesBetween(String fromDay, String toDay) {
    rangeReads++;
    return super.dosesBetween(fromDay, toDay);
  }
}

Future<AppBootstrap> _state({DriftJournalRepository? repo, bool caution = false}) async {
  final journal = repo ?? memoryJournalRepository();
  await journal.saveHideCalories(false);
  await journal.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: journal);
  addTearDown(state.dispose);
  await state.start();
  if (caution) {
    await state.completeFirstConsent(ageYears: 35, caution: true);
    await state.saveProfileFromSettings(_profile, caution: true);
  } else {
    await state.saveProfile(_profile);
  }
  return state;
}

/// Món ăn [nutrients] lúc 12:00 của ngày cách ngày đang xem [daysBefore] ngày.
Future<void> _food(AppBootstrap state, int daysBefore, Map<String, double> nutrients) {
  final d = state.day;
  return state.addItem(
    IntakeItem(
      label: 'Món $daysBefore',
      source: IntakeSource.food,
      meal: MealSlot.lunch,
      nutrients: nutrients,
      at: DateTime(d.year, d.month, d.day - daysBefore, 12),
    ),
  );
}

String _dm(DateTime d, [int minusDays = 0]) {
  final x = DateTime(d.year, d.month, d.day - minusDays);
  return '${x.day}/${x.month}';
}

Finder _semantics(String pattern) => find.bySemanticsLabel(RegExp(pattern));

Finder _inSection(Finder f) => find.descendant(of: find.byType(TodayNutrientSection), matching: f);

/// Nút chọn trong [within] đang ở "7 ngày".
bool? _week(WidgetTester tester, Finder within) => tester
    .widget<PillSegmented<bool>>(find.descendant(of: within, matching: find.byType(PillSegmented<bool>)))
    .selected;

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('mặc định là ngày đang xem; chọn "7 ngày" với 3 ngày có ghi: trung bình các ngày có ghi, khớp '
      'averageReport; ngày không ghi không làm giảm; nhóm một chất không mở nguồn', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    await _food(state, 0, {'magnesium': 100});
    await state.recordDose('Magie Citrat', const [
      IntakeLine(nutrientId: 'magnesium', source: IntakeSource.supplement, amounts: {'magnesium': 50}),
    ]);
    await _food(state, 2, {'magnesium': 400});
    await _food(state, 5, {'magnesium': 600});
    await pumpApp(tester, state, testTodayScreen(state));

    final section = find.byType(TodayNutrientSection);
    expect(_week(tester, section), isFalse);
    expect(_inSection(find.text('Hôm nay')), findsOneWidget);
    expect(_semantics('Magie, 150/420 mg · 36%, đang đóng'), findsOneWidget, reason: 'hai nguồn: nhóm mở được');
    expect(find.textContaining('ngày có ghi'), findsNothing);

    await _tapVisible(tester, _inSection(find.text('7 ngày')));

    expect(_week(tester, section), isTrue);
    final d = state.day;
    expect(find.text('Trung bình 3 ngày có ghi, ${_dm(d, 6)}–${_dm(d)}'), findsOneWidget);
    // (150 + 400 + 600) / 3 ngày có ghi; bốn ngày không ghi không tính.
    expect(_semantics('Magie, 383/420 mg · 91%(?!, đang)'), findsOneWidget);
    final period = DailyReportUseCase(state.pack).period7(_profile, await state.dayData());
    expect(period.loggedDaysCount, 3);
    expect(period.nutrients.firstWhere((n) => n.nutrientId == 'magnesium').totalAmount, closeTo(1150 / 3, 1e-9));
    final magnesiumRow = find.ancestor(of: find.text('Magie'), matching: find.byType(InkWell)).first;
    expect(find.descendant(of: magnesiumRow, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    expect(find.descendant(of: magnesiumRow, matching: find.byIcon(AppIcons.chevronDown)), findsNothing);
    await expectA11yGuidelines(tester);

    await _tapVisible(tester, _inSection(find.text('Hôm nay')));
    expect(_semantics('Magie, 150/420 mg · 36%, đang đóng'), findsOneWidget);
    expect(find.textContaining('ngày có ghi'), findsNothing);
  });

  testWidgets(
    '7 ngày: ngày chỉ ghi viên thì ghi thêm số ngày có món ăn; cách chia trung bình không đổi (kiểm toán dinh '
    'dưỡng Q1)',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 3000));
      final state = await _state();
      await _food(state, 2, {'magnesium': 300});
      await state.recordDose('Magie Citrat', const [
        IntakeLine(nutrientId: 'magnesium', source: IntakeSource.supplement, amounts: {'magnesium': 100}),
      ]);
      await pumpApp(tester, state, testTodayScreen(state));
      await _tapVisible(tester, _inSection(find.text('7 ngày')));
      final d = state.day;
      expect(find.text('Trung bình 2 ngày có ghi, ${_dm(d, 6)}–${_dm(d)}. Có món ăn: 1\u00a0ngày.'), findsOneWidget);
      expect(_semantics('Magie, 200/420 mg'), findsOneWidget);
    },
  );

  testWidgets('bộ lọc ở chế độ 7 ngày xét theo trung bình; khung cảnh báo không đổi theo chế độ', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    // Hôm nay: sắt vượt giới hạn trong ngày, kẽm dưới mức. Trung bình 3 ngày: sắt 20 mg (không vượt), kẽm 40,7 mg (vượt).
    await _food(state, 0, {'iron': 50, 'zinc': 2});
    await _food(state, 1, {'iron': 10, 'zinc': 100});
    await _food(state, 2, {'zinc': 20});
    await pumpApp(tester, state, testTodayScreen(state));
    final warnings = find.descendant(of: find.byType(WarningsBox), matching: find.textContaining('Sắt'));
    expect(warnings, findsWidgets);

    await _tapVisible(tester, find.widgetWithText(PillChip, 'Dưới mức khuyến nghị'));
    expect(_inSection(find.text('Kẽm')), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(PillChip, 'Vượt giới hạn an toàn'));
    expect(_inSection(find.text('Sắt')), findsOneWidget);
    expect(_inSection(find.text('Kẽm')), findsNothing);

    await _tapVisible(tester, _inSection(find.text('7 ngày')));
    expect(_inSection(find.text('Kẽm')), findsOneWidget, reason: 'trung bình kẽm vượt giới hạn');
    expect(_inSection(find.text('Sắt')), findsNothing, reason: 'một ngày vượt nhưng trung bình không vượt');
    expect(warnings, findsWidgets, reason: 'khung cảnh báo của ngày giữ nguyên');

    await _tapVisible(tester, find.widgetWithText(PillChip, 'Dưới mức khuyến nghị'));
    expect(_inSection(find.text('Kẽm')), findsNothing, reason: 'thiếu hôm nay nhưng trung bình không thiếu');
  });

  testWidgets('xem ngày cũ: cửa sổ 7 ngày kết thúc ở ngày đang xem; đổi ngày vẫn giữ chế độ', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final state = await _state();
    final today = state.day;
    await state.setDay(DateTime(today.year, today.month, today.day - 4));
    final viewed = state.day;
    await _food(state, 7, {'magnesium': 1000});
    await _food(state, 6, {'magnesium': 200});
    await _food(state, 0, {'magnesium': 400});
    await pumpApp(tester, state, testTodayScreen(state));
    expect(_inSection(find.text(_dm(viewed))), findsOneWidget, reason: 'phần thứ nhất ghi ngày đang xem');

    await _tapVisible(tester, _inSection(find.text('7 ngày')));
    expect(find.text('Trung bình 2 ngày có ghi, ${_dm(viewed, 6)}–${_dm(viewed)}'), findsOneWidget);
    expect(_semantics('Magie, 300/420 mg'), findsOneWidget, reason: 'món trước cửa sổ không tính');

    await state.setDay(DateTime(viewed.year, viewed.month, viewed.day - 1));
    await tester.pumpAndSettle();
    expect(_week(tester, find.byType(TodayNutrientSection)), isTrue);
    expect(find.text('Trung bình 2 ngày có ghi, ${_dm(viewed, 7)}–${_dm(viewed, 1)}'), findsOneWidget);
    expect(_semantics('Magie, 600/420 mg'), findsOneWidget);
  });

  testWidgets(
    '7 ngày, không có ngày nào có ghi: không có dòng số ngày (chủ dự án bỏ 09/12/2026), danh sách chỉ có mục tiêu',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 3000));
      final state = await _state();
      await pumpApp(tester, state, testTodayScreen(state));
      await _tapVisible(tester, _inSection(find.text('7 ngày')));
      final d = state.day;
      expect(find.textContaining('${_dm(d, 6)}–${_dm(d)}'), findsNothing);
      expect(find.textContaining('Chưa có ngày nào'), findsNothing);
      expect(_semantics('Magie, 0/420 mg'), findsOneWidget);
    },
  );

  testWidgets('đổi chế độ không đọc thêm CSDL; chế độ thận trọng vẫn có dòng nhắc chung ở cả hai chế độ', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final journal = _CountingJournal();
    final state = await _state(repo: journal, caution: true);
    await _food(state, 1, {'magnesium': 300});
    await pumpApp(tester, state, testTodayScreen(state));
    expect(find.byType(SafetyNote), findsOneWidget);

    final reads = journal.rangeReads;
    await _tapVisible(tester, _inSection(find.text('7 ngày')));
    await _tapVisible(tester, _inSection(find.text('Hôm nay')));
    await _tapVisible(tester, _inSection(find.text('7 ngày')));
    expect(journal.rangeReads, reads);
    expect(find.byType(SafetyNote), findsOneWidget);
  });

  testWidgets('chạm một chất ở chế độ 7 ngày: Chi tiết chất mở sẵn 7 ngày, số khớp với Hôm nay', (tester) async {
    final state = await _state();
    await _food(state, 0, {'magnesium': 100});
    await _food(state, 3, {'magnesium': 500});
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    final toggle = _inSection(find.text('7 ngày'));
    await tester.dragUntilVisible(toggle, find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(_semantics('Magie, 300/420 mg'), findsOneWidget);
    await _tapVisible(tester, _inSection(find.text('Magie')));

    final detail = find.byType(NutrientDetailScreen);
    expect(detail, findsOneWidget);
    expect(
      tester
          .widget<PillSegmented<NutrientDetailMode>>(
            find.descendant(of: detail, matching: find.byType(PillSegmented<NutrientDetailMode>)),
          )
          .selected,
      NutrientDetailMode.sevenDays,
    );
    expect(find.text('Trung bình 2 ngày có ghi: 300 mg/ngày'), findsOneWidget);

    await _tapVisible(tester, find.descendant(of: detail, matching: find.text('Hôm nay')));
    expect(find.text('Tổng mọi nguồn: 100 mg'), findsOneWidget, reason: 'vẫn đổi được sang ngày');
  });
}
