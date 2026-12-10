// Thiết kế nutrient-picker-inline (chủ dự án duyệt 10/12/2026): tiêu đề "Vi chất" một dòng; nút chọn "Hôm nay · 7 ngày"
// cạnh tiêu đề khi đủ chỗ, không thì xuống dưới, hết bề ngang; nút không có ✓; đổi chế độ, đổi ngày không làm nút xê
// dịch. Đo bằng phông thật của app; `pumpApp` kiểm trợ năng (vùng chạm 48 dp, nhãn, tương phản) ở mọi trường hợp.
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository, OnboardingStep;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/core/beside_or_below.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/today/widgets/nutrient_section.dart';

import '../../helpers/golden.dart';
import '../../helpers/pump_app.dart';

Future<AppBootstrap> _pumpToday(WidgetTester tester, double width, double textScale) async {
  usePhoneViewport(tester, size: Size(width, 4000));
  final repo = InMemoryJournalRepository();
  await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  await state.addItem(const IntakeItem(label: 'Món thử', source: IntakeSource.food, nutrients: {'iron': 5}));
  await pumpApp(tester, state, testTodayScreen(state), textScale: textScale);
  return state;
}

Finder _inSection(Finder finder) => find.descendant(of: find.byType(TodayNutrientSection), matching: finder);
final _title = _inSection(find.text('Vi chất'));
final _picker = _inSection(find.byType(SegmentedButton<bool>));
bool _beside(WidgetTester tester) =>
    tester.renderObject<RenderBesideOrBelow>(_inSection(find.byType(BesideOrBelow))).beside;

void main() {
  setUpAll(loadAppFonts);

  // Chừa ít nhất 10 dp so với ngưỡng đo được (thiết kế, bảng "Khi nào cùng hàng") để test không hỏng vì lệch nhỏ.
  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.5), (411.0, 1.0), (320.0, 1.15)]) {
    testWidgets('${width.round()} dp, chữ ${(scale * 100).round()}%: nút chọn cạnh tiêu đề một dòng', (tester) async {
      await _pumpToday(tester, width, scale);
      expect(_beside(tester), isTrue);
      final title = tester.getRect(_title);
      final picker = tester.getRect(_picker);
      final paragraph = tester.renderObject<RenderParagraph>(_title);
      expect(
        paragraph.size.height,
        moreOrLessEquals(paragraph.getMaxIntrinsicHeight(double.infinity)),
        reason: 'tiêu đề một dòng',
      );
      expect(picker.right, width - 16, reason: 'nút sát lề phải');
      expect(picker.left - title.right, greaterThanOrEqualTo(8));
      expect(picker.height, AppSize.segmented);
      expect(picker.center.dy, moreOrLessEquals(title.center.dy, epsilon: 1), reason: 'cùng tâm dọc');
    });
  }

  for (final (width, scale) in [(360.0, 2.0), (320.0, 1.5)]) {
    testWidgets('${width.round()} dp, chữ ${(scale * 100).round()}%: nút chọn dưới tiêu đề, hết bề ngang', (
      tester,
    ) async {
      await _pumpToday(tester, width, scale);
      expect(_beside(tester), isFalse);
      final title = tester.getRect(_title);
      final picker = tester.getRect(_picker);
      expect(picker.top, greaterThanOrEqualTo(title.bottom));
      expect(picker.width, width - 32);
    });
  }

  testWidgets('đổi chế độ, đổi ngày: nút chọn giữ chỗ và kích thước trong hàng, không có ✓', (tester) async {
    final state = await _pumpToday(tester, 411, 1);
    // So với đầu hàng tiêu đề: xem ngày khác thì thẻ phía trên có thể ẩn, cả mục dời lên.
    Rect inRow() => tester.getRect(_picker).shift(-tester.getTopLeft(_inSection(find.byType(BesideOrBelow))));
    final at = inRow();
    expect(_inSection(find.byIcon(Symbols.check)), findsNothing);
    await tester.tap(_inSection(find.text('7 ngày')));
    await tester.pumpAndSettle();
    expect(tester.widget<SegmentedButton<bool>>(_picker).selected, {true});
    expect(inRow(), at, reason: 'đổi chế độ');
    expect(_inSection(find.byIcon(Symbols.check)), findsNothing);
    final today = state.day;
    final other = DateTime(today.year, today.month, today.day - 3);
    for (final (day, label) in [
      (DateTime(today.year, today.month, today.day - 1), 'Hôm qua'),
      (other, '${other.day}/${other.month}'),
    ]) {
      await state.setDay(day);
      await tester.pumpAndSettle();
      expect(_inSection(find.text(label)), findsOneWidget);
      expect(inRow(), at, reason: label);
      expect(_beside(tester), isTrue);
    }
  });

  testWidgets('trình đọc màn hình: "Vi chất" là tiêu đề; phần đang chọn đọc là đã chọn', (tester) async {
    await _pumpToday(tester, 360, 1);
    // Chỉ tiêu đề, không gộp chữ chú thích "Thực phẩm", "Bổ sung" bên dưới (trước đây gộp thành một tiêu đề).
    expect(tester.getSemantics(_title), isSemantics(label: 'Vi chất', isHeader: true));
    expect(tester.getSemantics(_inSection(find.text('Hôm nay'))), isSemantics(isSelected: true));
    expect(tester.getSemantics(_inSection(find.text('7 ngày'))), isSemantics(isSelected: false));
  });
}
