// Đường bổ sung trong sản phẩm bổ sung (đặc tả ui-fixes-batch-1, mục 4).
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/added_sugar.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';

ProductIngredient _ing(int id, String nutrientId, double amount, String unit) => ProductIngredient(
  id: id,
  productId: 1,
  nutrientId: nutrientId,
  freeName: null,
  form: NutrientForm.unknown,
  amountPerServing: amount,
  unit: unit,
  labelAmount: amount,
  labelUnit: unit,
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  test('dòng lần uống: đường bổ sung = nhãn × số khẩu phần, nguồn bổ sung; vi chất vẫn đổi đơn vị như cũ', () {
    final lines = doseLinesFromIngredients(pack, [_ing(1, addedSugarId, 3, 'g'), _ing(2, 'vitC', 60, 'mg')], 2);
    final sugar = lines.singleWhere((l) => l.nutrientId == addedSugarId);
    expect(sugar.amounts, {addedSugarId: 6});
    expect(sugar.source, IntakeSource.supplement);
    expect(sugar.labelUnit, 'g');
    expect(lines.singleWhere((l) => l.nutrientId == 'vitC').amounts['vitC'], 120);
  });

  test('engine cộng đường bổ sung của lần uống vào tổng ngày và vào bữa có món cách dưới 30 phút (chủ dự án duyệt '
      '17/12/2026)', () {
    IntakeItem dose(DateTime at) => itemFromLines(
      label: 'Kẹo dẻo vitamin',
      source: IntakeSource.supplement,
      at: at,
      lines: doseLinesFromIngredients(pack, [_ing(1, addedSugarId, 2, 'g')], 2),
    );
    final food = IntakeItem(
      label: 'Trà sữa',
      source: IntakeSource.food,
      meal: MealSlot.lunch,
      at: DateTime(2026, 12, 17, 12),
      nutrients: const {'energyKcal': 400, 'addedSugar': 8},
    );
    final near = sugarCheck(pack, [food, dose(DateTime(2026, 12, 17, 12, 20))]);
    expect(near.addedSugarG, 12);
    final alert = near.mealsOverLimit.single;
    expect((alert.meal, alert.grams), (MealSlot.lunch, 12.0));
    expect(alert.labels, ['Trà sữa', 'Kẹo dẻo vitamin']);
    final far = sugarCheck(pack, [food, dose(DateTime(2026, 12, 17, 15))]);
    expect(far.addedSugarG, 12);
    expect(far.mealsOverLimit, isEmpty, reason: 'uống lúc 15:00 là bữa phụ 4 g, bữa trưa 8 g');
  });

  test('đọc nhãn: nhận "Added Sugars", không nhận "Sugars" hay "Total Sugars"', () {
    final parsed = SupplementLabelParser.parseLines(const [
      'Total Sugars 4 g',
      'Includes 3 g Added Sugars',
      'Sugars 2 g',
    ]);
    final ids = [for (final p in parsed) p.nutrientId];
    expect(ids.where((id) => id == addedSugarId), hasLength(1));
    final added = parsed.singleWhere((p) => p.nutrientId == addedSugarId);
    expect(added.amount, 3);
    expect(added.unit, LabelUnit.g);
  });

  test('DSLD: dòng "Added Sugars" thành đường bổ sung (g)', () {
    const detail = DsldProductDetail(
      dsldId: 1,
      barcode: '000',
      productName: 'Gummy',
      brandName: 'Brand',
      servingSize: '2 Gummies',
      supplementForm: 'Gummy',
      suggestedUse: '',
      otherIngredients: '',
      facts: [
        DsldFact(ingredient: 'Added Sugars', category: 'sugar', amount: '3', unit: 'Gram(s)', dvGroup: ''),
        DsldFact(ingredient: 'Vitamin C', category: 'vitamin', amount: '60', unit: 'mg', dvGroup: ''),
      ],
    );
    final mapped = DsldIngredientMapper.mapProduct(detail, pack);
    final sugar = mapped.ingredients.singleWhere((l) => l.nutrientId == addedSugarId);
    expect(sugar.labelAmount, 3);
    expect(sugar.labelUnit, LabelUnit.g);
  });

  test('bản nháp thành phần: đường bổ sung giữ đơn vị g, xác nhận được; đơn vị khác g không hợp lệ', () {
    final draft = SupplementIngredientHelper.toDraft(
      pack,
      nutrientId: addedSugarId,
      freeName: null,
      form: NutrientForm.unknown,
      labelAmount: 3,
      labelUnit: LabelUnit.g,
      isCompound: false,
      origin: IngredientOrigin.manual,
      confirmed: true,
    );
    expect(
      (draft.nutrientId, draft.labelAmount, draft.labelUnit, draft.unit, draft.confirmed),
      (addedSugarId, 3.0, 'g', 'g', true),
    );
    bool compatible(LabelUnit u) => SupplementIngredientHelper.isUnitCompatible(
      pack,
      nutrientId: addedSugarId,
      form: NutrientForm.unknown,
      amount: 3,
      unit: u,
      isCompound: false,
    );
    expect(compatible(LabelUnit.g), isTrue);
    expect(compatible(LabelUnit.mg), isFalse);
  });

  test('kiểm giới hạn theo lịch và quy tắc lịch không lỗi khi sản phẩm có dòng đường bổ sung', () {
    final safety = ScheduleSafetyUseCase(pack);
    const product = Product(1, 'Kẹo dẻo', CountUnit.tablet, 1);
    final schedules = [const Schedule(1, 1, 480, 2, '2026-11-01', null)];
    final ingredients = {
      1: [_ing(1, addedSugarId, 3, 'g'), _ing(2, 'zinc', 15, 'mg')],
    };
    expect(
      () => safety.ulFlags(
        profile: const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65),
        schedules: schedules,
        products: const [
          ProductSummary(
            product: product,
            validRemaining: 30,
            expiredRemaining: 0,
            nearestExpiryMonth: null,
            estimatedDaysLeft: null,
            isLowStock: false,
          ),
        ],
        ingredients: ingredients,
      ),
      returnsNormally,
    );
    expect(
      () => safety.notices(
        day: '2026-12-11',
        schedules: schedules,
        ingredients: ingredients,
        dayTimes: const DayTimesSettings(),
      ),
      returnsNormally,
    );
  });
}
