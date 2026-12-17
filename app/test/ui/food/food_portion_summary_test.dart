// Chọn khẩu phần: thẻ tóm tắt, ẩn kcal.
// (Tách từ `secondary_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import '../../helpers/pump_app.dart';

import 'package:wholewell/ui/food/widgets/quantity_stepper.dart';

Future<AppBootstrap> _makeReadyState(ReferencePack pack, {bool hideCalories = false}) async {
  final repo = memoryJournalRepository();
  final state = testApp(pack: pack, repo: repo);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await state.setHideCalories(hideCalories);
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('FoodPortionScreen ghim thẻ tóm tắt, đổi số với AnimatedSwitcher và ẩn kcal khi bật Ẩn số calo', (
    tester,
  ) async {
    final state = await _makeReadyState(pack, hideCalories: false);
    addTearDown(state.dispose);

    const food = FoodDetail(
      id: 'rice_1',
      kind: FoodKind.usdaFoundation,
      nameVi: 'Cơm trắng',
      nameEn: 'White rice',
      isEstimate: false,
      addedSugarKnown: true,
      niacinFortifiedUnseparated: false,
      folateUnseparated: false,
      defaultPortionId: 'bowl',
      portions: [FoodPortion(id: 'bowl', labelVi: '1 bát vừa', grams: 150)],
      nutrientsPer100g: [
        FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 130, unit: 'kcal'),
        FoodNutrientPer100g(nutrientId: 'protein_g', source: IntakeSource.food, amount: 2.7, unit: 'g'),
        FoodNutrientPer100g(nutrientId: 'fat_g', source: IntakeSource.food, amount: 0.3, unit: 'g'),
        FoodNutrientPer100g(nutrientId: 'carb_g', source: IntakeSource.food, amount: 28, unit: 'g'),
      ],
    );

    await pumpApp(
      tester,
      state,
      testPortionScreen(state, food: food, initialMeal: Meal.lunch, initialAt: DateTime(2026, 11, 27, 12, 0)),
    );

    expect(find.descendant(of: find.byType(AppCard), matching: find.byType(AnimatedSwitcher)), findsOneWidget);
    expect(find.textContaining('kcal'), findsOneWidget);

    // Hàng chọn bữa có tiêu đề riêng, dưới số lượng, không chen giữa khẩu phần và số lượng.
    final meal = tester.getTopLeft(find.text('Bữa')).dy;
    expect(meal, greaterThan(tester.getBottomLeft(find.byType(QuantityStepper)).dy - 1));
    expect(tester.getTopLeft(find.byType(MealChips)).dy, greaterThan(meal));

    await state.setHideCalories(true);
    await tester.pumpAndSettle();
    expect(find.textContaining('kcal'), findsNothing);
    expect(find.textContaining('Đạm '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
