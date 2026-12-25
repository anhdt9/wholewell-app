// Món nhà nấu (đặc tả home-recipes): ghép nguyên liệu theo gam thành món thư viện ước tính.
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/home_recipe_food.dart';

import '../helpers/pump_app.dart';

FoodDetail _food(String id, List<FoodNutrientPer100g> n, {bool sugarKnown = true, bool folateUnsep = false}) =>
    FoodDetail(
      id: id,
      kind: FoodKind.usdaSr,
      nameVi: id,
      isEstimate: false,
      addedSugarKnown: sugarKnown,
      niacinFortifiedUnseparated: false,
      folateUnseparated: folateUnsep,
      defaultPortionId: 'g',
      portions: const [FoodPortion(id: 'g', labelVi: 'g', grams: 1)],
      nutrientsPer100g: n,
    );

const _protein = 'protein';

final _a = _food('usda:a', const [
  FoodNutrientPer100g(nutrientId: _protein, source: IntakeSource.food, amount: 20, unit: 'g'),
  FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 200, unit: 'kcal'),
  FoodNutrientPer100g(nutrientId: 'folate', source: IntakeSource.food, amount: 50, unit: 'µg'),
  FoodNutrientPer100g(nutrientId: 'vitaminE', source: IntakeSource.fortified, amount: 4, ulAmount: 6, unit: 'mg'),
]);

final _b = _food('usda:b', const [
  FoodNutrientPer100g(nutrientId: _protein, source: IntakeSource.food, amount: 5, unit: 'g'),
  FoodNutrientPer100g(nutrientId: 'folicAcid', source: IntakeSource.fortified, amount: 100, unit: 'µg'),
  FoodNutrientPer100g(nutrientId: 'vitaminE', source: IntakeSource.fortified, amount: 2, unit: 'mg'),
]);

FoodNutrientPer100g _line(FoodDetail f, String id, [IntakeSource source = IntakeSource.food]) =>
    f.nutrientsPer100g.singleWhere((n) => n.nutrientId == id && n.source == source);

void main() {
  final recipe = buildHomeRecipeFood(
    foodRef: 'home:1',
    name: 'Canh',
    servings: 2,
    ingredients: [(food: _a, grams: 200), (food: _b, grams: 100)],
  );

  test('món là ước tính, một phần = tổng gam / số phần', () {
    expect(recipe.id, 'home:1');
    expect(recipe.isEstimate, isTrue);
    expect(recipe.kind, FoodKind.recipe);
    expect(recipe.defaultPortionId, homeServingId);
    expect(recipe.portions.single.labelVi, homeServingLabel);
    expect(recipe.portions.single.grams, 150);
  });

  test('một phần = tổng của nguyên liệu chia số phần', () {
    // Đạm cả nồi: 200 g × 20/100 + 100 g × 5/100 = 45 g; một phần 22,5 g.
    final lines = computeFoodIntakeLines(recipe, 150, pack: testPack);
    final protein = lines.singleWhere((l) => l.nutrientId == _protein);
    expect(protein.amounts[_protein], closeTo(22.5, 1e-9));
    final kcal = lines.singleWhere((l) => l.nutrientId == 'energyKcal');
    expect(kcal.amounts['energyKcal'], closeTo(200, 1e-9));
    // 1,5 phần = 1,5 × một phần.
    final more = computeFoodIntakeLines(recipe, 225, pack: testPack);
    expect(more.singleWhere((l) => l.nutrientId == _protein).amounts[_protein], closeTo(33.75, 1e-9));
  });

  test('không gộp dạng khác nhau: folate tự nhiên và axit folic tăng cường là hai dòng', () {
    expect(_line(recipe, 'folate').amount, closeTo(200 * 50 / 300, 1e-9));
    expect(_line(recipe, 'folicAcid', IntakeSource.fortified).amount, closeTo(100 * 100 / 300, 1e-9));
  });

  test('lượng tính giới hạn: cộng lượng riêng, nguyên liệu không ghi riêng lấy lượng thường', () {
    final e = _line(recipe, 'vitaminE', IntakeSource.fortified);
    // Thường: (200×4 + 100×2)/300 mỗi 100 g; giới hạn: (200×6 + 100×2)/300.
    expect(e.amount, closeTo(1000 / 300, 1e-9));
    expect(e.ulAmount, closeTo(1400 / 300, 1e-9));
    expect(_line(recipe, _protein).ulAmount, isNull);
  });

  test('một nguyên liệu chưa rõ đường bổ sung thì món chưa rõ; cờ chưa tách lấy theo bất kỳ', () {
    final r = buildHomeRecipeFood(
      foodRef: 'home:2',
      name: 'X',
      servings: 1,
      ingredients: [
        (food: _a, grams: 100),
        (food: _food('usda:c', const [], sugarKnown: false, folateUnsep: true), grams: 50),
      ],
    );
    expect(r.addedSugarKnown, isFalse);
    expect(r.folateUnseparated, isTrue);
    expect(recipe.addedSugarKnown, isTrue);
  });

  test('nguyên liệu thiếu số (kiểm toán 24/12/2026, D10): món giữ phần đã biết và ghi rõ chưa phải tổng', () {
    // _b có đạm nhưng nguồn không có số năng lượng, béo, bột đường.
    expect(_line(recipe, 'energyKcal').amount, closeTo(200 * 200 / 300, 1e-9));
    expect(_line(recipe, 'energyKcal').partial, isTrue);
    expect(_line(recipe, _protein).partial, isFalse);
    // Chất khác không phân biệt được "0" và "thiếu số": giữ như cũ.
    expect(_line(recipe, 'folate').partial, isFalse);
    expect([for (final id in mainFoodAmounts) recipe.knows(id)], [false, true, false, false]);

    final lines = computeFoodIntakeLines(recipe, 150, pack: testPack);
    expect(lines.where((l) => l.uncertain).map((l) => l.nutrientId), ['energyKcal']);
  });

  test('mọi nguyên liệu đủ số thì món đủ số; không nguyên liệu nào có số thì món không có dòng đó', () {
    HomeIngredient ing(FoodDetail f) => (food: f, grams: 100);
    FoodDetail build(List<FoodDetail> foods) =>
        buildHomeRecipeFood(foodRef: 'home:5', name: 'X', servings: 1, ingredients: [for (final f in foods) ing(f)]);
    final full = build([_a, _a]);
    expect(mainFoodAmounts.every(full.knows), isTrue);
    expect(full.nutrientsPer100g.any((n) => n.partial), isFalse);

    final none = build([_b, _b]);
    expect(none.displayAmountPer100g('energyKcal'), isNull);
    expect(none.knows('energyKcal'), isFalse);
    expect(none.knows(_protein), isTrue);
  });

  test('không có nguyên liệu thì báo lỗi', () {
    expect(
      () => buildHomeRecipeFood(foodRef: 'home:3', name: 'X', servings: 1, ingredients: const []),
      throwsArgumentError,
    );
  });

  test('món ước tính: công thức mẫu và món nhà nấu', () {
    expect(isEstimateFoodRef('recipe:pho-bo'), isTrue);
    expect(isEstimateFoodRef('home:4'), isTrue);
    expect(isEstimateFoodRef('usda:123'), isFalse);
    expect(isEstimateFoodRef(null), isFalse);
  });
}
