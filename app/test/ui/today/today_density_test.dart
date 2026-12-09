// Rà mật độ thông tin 09/12/2026 (docs/design/audit-density-2026-12-09.md), PR 1 ở màn Hôm nay: D1 lề trên danh sách 8,
// D3 vòng calo cạnh số ở 360 dp, D4 dòng vi chất đệm dọc 8, D6 lưu ý cuối trang hai dòng kèm nút "Nguồn số liệu". D2
// (thanh trên) kiểm ở date_bar_title_test, front_screens_refresh_test. Đo bằng phông thật của app (số dòng, bề ngang).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository, OnboardingStep;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/data_viz.dart';
import 'package:wholewell/ui/me/widgets/sources_screen.dart';
import 'package:wholewell/ui/today/widgets/nutrient_group_list.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';

import '../../helpers/golden.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);
const _disclaimer = 'Chỉ để tham khảo, không thay chẩn đoán hay tư vấn của bác sĩ.';

Future<AppBootstrap> _state() async {
  final repo = InMemoryJournalRepository();
  await repo.saveProfile(_profile);
  await repo.saveHideCalories(false);
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  await state.addItem(
    const IntakeItem(
      label: 'Cơm trưa',
      source: IntakeSource.food,
      meal: MealSlot.lunch,
      nutrients: {'energyKcal': 1000, 'protein': 50, 'fat': 30, 'carbohydrate': 132.5},
    ),
  );
  return state;
}

/// Màn Hôm nay rộng [width], cao đủ để dựng mọi thẻ.
Future<AppBootstrap> _pumpToday(WidgetTester tester, {double width = 360, double textScale = 1}) async {
  usePhoneViewport(tester, size: Size(width, 4000));
  final state = await _state();
  await pumpApp(tester, state, testTodayScreen(state), textScale: textScale);
  return state;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('D1: danh sách Hôm nay đệm trên 8 như tab Bổ sung; đáy 16 cộng phần thanh tab (floating-nav)', (
    tester,
  ) async {
    await _pumpToday(tester);
    final list = tester.widget<ListView>(
      find.descendant(of: find.byType(TodayScreen), matching: find.byType(ListView)).first,
    );
    final padding = list.padding! as EdgeInsets;
    expect(padding.top, 8);
    // Ngoài màn chính không có thanh tab nên MediaQuery đáy là 0; trong màn chính MediaQuery cộng chiều cao thanh.
    expect(padding.bottom, 16);
  });

  group('D3: vòng calo', () {
    Rect gauge(WidgetTester tester) => tester.getRect(find.byType(EnergyArcGauge));
    Rect goal(WidgetTester tester) => tester.getRect(find.text('Mục tiêu calo'));

    testWidgets('360 dp, chữ 100%: vòng 104 dp đặt cạnh số', (tester) async {
      await _pumpToday(tester);
      expect(tester.widget<EnergyArcGauge>(find.byType(EnergyArcGauge)).size, 104);
      expect(goal(tester).left, greaterThan(gauge(tester).right), reason: 'số bên phải vòng');
      expect(goal(tester).top, lessThan(gauge(tester).bottom), reason: 'cùng hàng với vòng');
      expect(tester.takeException(), isNull);
    });

    testWidgets('412 dp: vòng 128 dp cạnh số', (tester) async {
      await _pumpToday(tester, width: 412);
      expect(tester.widget<EnergyArcGauge>(find.byType(EnergyArcGauge)).size, 128);
      expect(goal(tester).left, greaterThan(gauge(tester).right));
    });

    testWidgets('360 dp, chữ 130%: vòng trên, số dưới, không tràn', (tester) async {
      await _pumpToday(tester, textScale: 1.3);
      expect(goal(tester).top, greaterThan(gauge(tester).bottom));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('D4: dòng chất và dòng nhóm đệm dọc 8; dòng vẫn cao từ 48 dp', (tester) async {
    await _pumpToday(tester);
    void expectRow(Finder row, Finder name, String reason) {
      final r = tester.getRect(row);
      expect(tester.getRect(name).top - r.top, moreOrLessEquals(8, epsilon: 0.5), reason: reason);
      expect(r.height, greaterThanOrEqualTo(48), reason: reason);
    }

    final nutrientRow = find.byType(NutrientRow).first;
    expectRow(nutrientRow, find.descendant(of: nutrientRow, matching: find.byType(Text)).first, 'dòng chất');
    final groupName = find.text('Vitamin tổng hợp');
    expectRow(find.ancestor(of: groupName, matching: find.byType(InkWell)).first, groupName, 'dòng nhóm');
  });

  group('D6: lưu ý cuối trang', () {
    testWidgets('chữ 100%, 360 dp và 412 dp: câu lưu ý hai dòng, nút "Nguồn số liệu ›" cùng hàng', (tester) async {
      for (final width in [360.0, 412.0]) {
        await _pumpToday(tester, width: width);
        final note = tester.getRect(find.text(_disclaimer));
        final button = tester.getRect(find.widgetWithText(TextButton, 'Nguồn số liệu ›'));
        // bodySmall cao 16 dp mỗi dòng; trước đây bốn dòng có cả tên nguồn.
        expect(note.height, lessThanOrEqualTo(2 * 16 + 0.5), reason: '$width dp');
        expect(button.left, greaterThanOrEqualTo(note.right), reason: '$width dp');
        expect(button.center.dy, moreOrLessEquals(note.center.dy, epsilon: 1), reason: '$width dp');
      }
      expect(find.textContaining('NASEM'), findsNothing, reason: 'tên nguồn đầy đủ ở màn Nguồn số liệu');
      // Trình đọc màn hình đọc "Nguồn số liệu", không đọc dấu ›.
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Nguồn số liệu'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('360 dp, chữ 200%: nút xuống dưới câu lưu ý, không tràn', (tester) async {
      await _pumpToday(tester, textScale: 2);
      final note = tester.getRect(find.text(_disclaimer));
      final button = tester.getRect(find.widgetWithText(TextButton, 'Nguồn số liệu ›'));
      expect(button.top, greaterThanOrEqualTo(note.bottom));
      expect(button.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });

    testWidgets('chạm "Nguồn số liệu" mở màn Nguồn số liệu', (tester) async {
      usePhoneViewport(tester);
      final state = await _state();
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final button = find.widgetWithText(TextButton, 'Nguồn số liệu ›');
      await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(SourcesScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
