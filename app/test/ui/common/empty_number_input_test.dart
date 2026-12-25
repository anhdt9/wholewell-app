// Ô số chưa nhập.
// (Tách từ `audit_ux_2026_12_04_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/label_food_builder.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

/// 29/11/2026 lúc 09:30.
final _now = DateTime(2026, 11, 29, 9, 30);

Future<AppBootstrap> _state() async {
  final state = testApp();
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  addTearDown(state.dispose);
  return state;
}

/// Món tự tạo "Sữa chua nhà làm" (1 hộp) chỉ có các số [numbers].
Future<CustomFood> _custom(AppBootstrap state, Map<String, double> numbers, {String name = 'Sữa chua nhà làm'}) async {
  final id = await state.journal.saveCustomFood(
    CustomFoodInput(
      name: name,
      portionUnit: 'hộp',
      labelBasisQty: 1,
      labelBasisUnit: 'hộp',
      lines: [
        for (final e in numbers.entries)
          CustomFoodLine(
            nutrientId: e.key,
            labelAmount: e.value,
            labelUnit: switch (e.key) {
              'energyKcal' => 'kcal',
              'calcium' => 'mg',
              _ => 'g',
            },
            source: IntakeSource.food,
          ),
      ],
    ),
  );
  return (await state.journal.searchCustomFoods('')).firstWhere((c) => c.id == id);
}

Future<void> _eat(AppBootstrap state, CustomFood food) async {
  final r = await state.foodRepository.recordCustomFood(food, usedQty: 1, meal: Meal.lunch, at: state.atNow());
  expect(r, isA<Ok<Object?>>());
}

const _complete = {'energyKcal': 120.0, 'protein': 6.0, 'fat': 4.0, 'carbohydrate': 15.0};

void main() {
  group('mục 3: số chưa nhập', () {
    test(
      'bộ dựng món nhãn giữ số 0 đã gõ cho năng lượng, đạm, béo, carb; ô khác bằng 0 hay trống thì không có dòng',
      () {
        final built = LabelFoodBuilder.build(
          LabelFoodDraft(
            name: 'Nước lọc có ga',
            meal: Meal.lunch,
            at: _now,
            labelBasisQty: 100,
            labelBasisUnit: 'ml',
            usedQty: 100,
            energyKcal: 0,
            proteinG: 0,
            fatG: 0,
            carbG: 0,
            fiberG: 0,
            sodiumMg: 0,
          ),
          pack: testPack,
        );
        const four = ['energyKcal', 'protein', 'fat', 'carbohydrate'];
        expect(built.entryInput.lines.map((l) => l.nutrientId), four);
        expect(built.customFoodInput.lines.map((l) => l.nutrientId), four);
      },
    );

    testWidgets('khẩu phần của món chỉ có canxi: ghi "chưa rõ", không hiện 0', (tester) async {
      final state = await _state();
      final food = await _custom(state, {'calcium': 300});
      await pumpApp(tester, state, testPortionScreen(state, custom: food, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Năng lượng: chưa rõ'), findsOneWidget);
      expect(find.text('Đạm chưa rõ · Béo chưa rõ · Carb chưa rõ'), findsOneWidget);
    });

    testWidgets('khẩu phần của món nhập một phần: số đã nhập hiện, số còn lại "chưa rõ"; số 0 đã gõ hiện 0', (
      tester,
    ) async {
      final state = await _state();
      final partial = await _custom(state, {'energyKcal': 120, 'protein': 6});
      await pumpApp(tester, state, testPortionScreen(state, custom: partial, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Khoảng 120 kcal'), findsOneWidget);
      expect(find.text('Đạm 6 g · Béo chưa rõ · Carb chưa rõ'), findsOneWidget);

      final zero = await _custom(state, {'energyKcal': 0, 'protein': 0, 'fat': 0, 'carbohydrate': 0}, name: 'Trà');
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, state, testPortionScreen(state, custom: zero, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Khoảng 0 kcal'), findsOneWidget);
      expect(find.text('Đạm 0 g · Béo 0 g · Carb 0 g'), findsOneWidget);
    });

    testWidgets('khẩu phần khi ẩn calo: không có dòng năng lượng, đạm béo carb vẫn ghi "chưa rõ"', (tester) async {
      final state = await _state();
      await state.setHideCalories(true);
      final food = await _custom(state, {'calcium': 300});
      await pumpApp(tester, state, testPortionScreen(state, custom: food, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Năng lượng: chưa rõ'), findsNothing);
      expect(find.text('Đạm chưa rõ · Béo chưa rõ · Carb chưa rõ'), findsOneWidget);
    });

    testWidgets('sửa món chưa nhập năng lượng: "Năng lượng: chưa rõ"', (tester) async {
      final state = await _state();
      await _eat(state, await _custom(state, {'calcium': 300}));
      final entry = (await state.dayData()).foods.single;
      await pumpApp(tester, state, testEditFoodScreen(state, entry));
      expect(find.text('Năng lượng: chưa rõ'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });

    testWidgets('Hôm nay: không đánh giá tỷ lệ và nói lý do; năng lượng ghi rõ còn thiếu món nào', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await _eat(state, await _custom(state, {'energyKcal': 120, 'protein': 6}));
      await _eat(state, await _custom(state, {'calcium': 300}, name: 'Viên sữa'));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.text('Có 1 món chưa rõ hết năng lượng, số thật có thể cao hơn.'), findsOneWidget);
      expect(find.text('Chưa đánh giá tỷ lệ: 2 món chưa rõ hết đạm, béo, carb.'), findsOneWidget);
      expect(find.text('Thấp hơn'), findsNothing);
      expect(find.text('Cao hơn'), findsNothing);
    });

    testWidgets('Hôm nay khi ẩn calo: không có dòng năng lượng, vẫn nói lý do không đánh giá tỷ lệ', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await state.setHideCalories(true);
      await _eat(state, await _custom(state, {'calcium': 300}));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.textContaining('chưa rõ hết năng lượng'), findsNothing);
      expect(find.text('Chưa đánh giá tỷ lệ: 1 món chưa rõ hết đạm, béo, carb.'), findsOneWidget);
    });

    testWidgets('Hôm nay chỉ có món đủ số: tỷ lệ như thường', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await _eat(state, await _custom(state, _complete));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.textContaining('chưa rõ hết năng lượng'), findsNothing);
      expect(find.textContaining('Chưa đánh giá tỷ lệ'), findsNothing);
      // Bảng ("Đạm") hoặc, khi cả ba trong khoảng, hàng chú thích ("Đạm 20%"; đặc tả today-compact, phần 3).
      expect(find.textContaining(RegExp(r'^Đạm')), findsWidgets);
    });
  });
}
