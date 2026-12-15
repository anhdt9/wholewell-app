// Màn Ghi nước.
// (Tách từ `later_batch_1_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/models/food_data_coverage.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

Future<AppBootstrap> _makeState({FoodDataCoverage coverage = FoodDataCoverage.none}) async {
  final state = testApp(foodDataCoverage: coverage);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

void main() {
  group('mục 1: màn Ghi nước', () {
    bool isSelected(WidgetTester tester, String label) =>
        tester.widget<PillChip>(find.widgetWithText(PillChip, label)).selected;

    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'chữ ${scale == 1 ? '100' : '200'}%, 360 dp: Lưu trên thanh, thẻ chọn nhanh một dòng, thẳng lề ô số',
        (tester) async {
          usePhoneViewport(tester, size: const Size(360, 740));
          final state = await _makeState();
          addTearDown(state.dispose);
          await pumpApp(tester, state, testWaterLogScreen(state), textScale: scale);
          expect(tester.takeException(), isNull);

          expect(tester.getCenter(find.widgetWithText(TextButton, 'Lưu')).dy, lessThan(100), reason: 'Lưu trên thanh');
          expect(
            tester.getTopLeft(find.widgetWithText(PillChip, '50')).dx,
            closeTo(tester.getTopLeft(find.byType(TextField)).dx, 0.5),
          );
          // Bốn mức 50, 100, 150, 200 (đặc tả water-quick-add).
          expect(find.byType(PillChip), findsNWidgets(4));
          for (final l in ['50', '100', '150', '200']) {
            expect(tester.getSize(find.text(l)).height, lessThan(30 * scale), reason: 'nhãn "$l" một dòng');
          }
        },
      );
    }

    testWidgets('chọn thẻ rồi gõ số khác thì bỏ chọn thẻ; chọn lại thẻ thì xóa số khác', (tester) async {
      usePhoneViewport(tester, size: const Size(360, 740));
      final state = await _makeState();
      addTearDown(state.dispose);
      await pumpApp(tester, state, testWaterLogScreen(state));

      await tester.tap(find.text('100'));
      await tester.pump();
      expect(isSelected(tester, '100'), isTrue);
      expect(isSelected(tester, '200'), isFalse);

      await tester.enterText(find.byType(TextField), '330');
      await tester.pump();
      for (final l in ['100', '150', '200']) {
        expect(isSelected(tester, l), isFalse);
      }

      await tester.tap(find.text('150'));
      await tester.pump();
      expect(isSelected(tester, '150'), isTrue);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    });

    testWidgets('ghi cho ngày khác hôm nay: dòng "Đang ghi cho …" kèm icon lịch, chữ không đậm', (tester) async {
      final state = await _makeState();
      addTearDown(state.dispose);
      final day = clock.now().subtract(const Duration(days: 2));
      await state.setDay(day);
      await pumpApp(tester, state, testWaterLogScreen(state));
      final line = find.text('Đang ghi cho ${day.day}/${day.month}');
      expect(line, findsOneWidget);
      expect(tester.widget<Text>(line).style?.fontWeight, isNot(FontWeight.bold));
      final row = find.ancestor(of: line, matching: find.byType(Row)).first;
      expect(find.descendant(of: row, matching: find.byIcon(AppIcons.calendar)), findsOneWidget);
    });
  });
}
