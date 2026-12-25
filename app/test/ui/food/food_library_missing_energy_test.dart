// Món thư viện thiếu số năng lượng: "chưa rõ", không phải 0 kcal.
// (Tách từ `audit_chat_luong_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/label_food_builder.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

FoodEntry _food(String? foodRef, List<IntakeLine> lines) => FoodEntry(
  id: 1,
  at: DateTime(2026, 12, 8, 12),
  day: '2026-12-08',
  meal: Meal.lunch,
  name: 'Món',
  foodRef: foodRef,
  portionUnit: 'g',
  portionQty: 100,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: 'test',
  lines: lines,
);

IntakeLine _l(String id, double v, {IntakeSource source = IntakeSource.food}) =>
    IntakeLine(nutrientId: id, source: source, amounts: {id: v});

void main() {
  final pack = testPack;

  group('mục 2: món thư viện thiếu số năng lượng', () {
    test('xem trước khẩu phần: không có dòng năng lượng là "chưa rõ"; 0 kcal nguồn ghi rõ giữ số 0', () {
      final oil = LabelFoodBuilder.previewFromLines([_l('fat', 9.37)], sugarKnown: true);
      expect(oil.kcal, isNull);
      expect(oil.fat, 9.37);
      // Thiếu năng lượng thì không biết dòng đạm, bột đường vắng là 0 g hay nguồn thiếu số (D10).
      expect((oil.protein, oil.carb), (null, null));
      expect(oil.partial, isEmpty);
      final water = LabelFoodBuilder.previewFromLines([_l('energyKcal', 0), _l('sodium', 5)], sugarKnown: true);
      expect((water.kcal, water.protein, water.fat, water.carb), (0, 0, 0, 0));
    });

    test('sửa khẩu phần món thư viện thiếu năng lượng: "chưa rõ", không phải 0 kcal', () {
      const oil = FoodDetail(
        id: 'usda:748608',
        kind: FoodKind.usdaFoundation,
        nameVi: 'Oil, olive, extra virgin',
        isEstimate: false,
        addedSugarKnown: true,
        niacinFortifiedUnseparated: false,
        folateUnseparated: false,
        portions: [],
        nutrientsPer100g: [FoodNutrientPer100g(nutrientId: 'fat', source: IntakeSource.food, amount: 93.7, unit: 'g')],
      );
      final entry = _food('usda:748608', [_l('fat', 9.37)]);
      expect(LabelFoodBuilder.previewEditEntryKcal(entry, qty: 20, unitLabel: 'g', libraryDetail: oil), isNull);
    });

    test('báo cáo ngày: món thiếu năng lượng được đếm là thiếu, món 0 kcal nguồn ghi rõ thì không', () {
      final report = dailyReport(pack, _profile, [
        ...intakeItemsOfFood(_food('usda:748608', [_l('fat', 9.37)])),
        ...intakeItemsOfFood(_food('usda:2710707', [_l('energyKcal', 0), _l('sodium', 10)])),
        ...intakeItemsOfFood(_food('recipe:com-trang', [_l('energyKcal', 195), _l('carbohydrate', 42)])),
      ]);
      expect(report.foodsMissingEnergy, 1);
      expect(report.foodsMissingMacros, 1);
      expect(report.energyInKcal, 195);
    });
  });
}
