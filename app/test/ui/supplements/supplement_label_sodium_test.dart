// Natri trên nhãn bổ sung (bộ đọc chữ, DSLD) tính vào giới hạn.
// (Tách từ `audit_chat_luong_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

DsldProductDetail _dsld(List<DsldFact> facts) => DsldProductDetail(
  dsldId: 1,
  barcode: '000',
  productName: 'Test',
  brandName: 'Brand',
  servingSize: '1 Tablet',
  supplementForm: 'Tablet',
  netContents: '60',
  suggestedUse: '',
  otherIngredients: '',
  facts: facts,
);

DsldFact _fact(String ingredient, String amount, String unit, {String category = 'mineral'}) =>
    DsldFact(ingredient: ingredient, category: category, amount: amount, unit: unit, dvPercent: '', dvGroup: '');

ProductIngredient _ingredient(EditableIngredient e) => ProductIngredient(
  id: 1,
  productId: 1,
  nutrientId: e.nutrientId,
  freeName: e.freeName,
  form: e.form,
  amountPerServing: e.labelAmount,
  unit: e.labelUnit?.name,
  labelAmount: e.labelAmount,
  labelUnit: e.labelUnit?.name,
  isCompound: e.isCompound,
  origin: IngredientOrigin.barcode,
  confirmed: true,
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

  group('mục 1: natri trên nhãn bổ sung', () {
    String? id(String line) => SupplementLabelParser.parseLines([line]).single.nutrientId;

    test('bộ đọc chữ nhận natri khi là tên của dòng, không nhận tên muối', () {
      for (final line in const [
        'Sodium 200 mg',
        'Natri 200 mg',
        'Sodium (as sodium chloride) 200 mg',
        '• Sodium 5 mg',
      ]) {
        expect(id(line), 'sodium', reason: line);
      }
      expect(id('Sodium Ascorbate 500 mg'), 'vitC');
      for (final line in const ['Sodium Hyaluronate 100 mg', 'Sodium Chloride 500 mg', 'Sodium Bicarbonate 300 mg']) {
        expect(id(line), isNull, reason: line);
      }
    });

    test('nhập từ bộ đọc chữ và từ DSLD: 2.200 mg đã ghi + 200 mg từ viên = 2.400 mg, có cảnh báo vượt giới hạn', () {
      final ocr = SupplementLabelParser.parseLines(['Sodium 200 mg']).single;
      final fromOcr = EditableIngredient(
        nutrientId: ocr.nutrientId,
        form: ocr.form,
        labelAmount: ocr.amount,
        labelUnit: ocr.unit,
        isCompound: ocr.compoundKind != CompoundKind.elemental,
        origin: IngredientOrigin.ocr,
        confirmed: true,
      );
      final fromDsld = DsldIngredientMapper.mapProduct(_dsld([_fact('Sodium', '200', 'mg')]), pack).ingredients.single;
      for (final (how, e) in [('OCR', fromOcr), ('DSLD', fromDsld)]) {
        final lines = doseLinesFromIngredients(pack, [_ingredient(e)], 1);
        expect(lines.single.amounts, {'sodium': 200}, reason: how);
        final report = dailyReport(pack, _profile, [
          ...intakeItemsOfFood(_food('usda:1', [_l('energyKcal', 500), _l('sodium', 2200)])),
          ...intakeItemsOfDose(
            DoseEntry(
              id: 1,
              at: DateTime(2026, 12, 8, 8),
              day: '2026-12-08',
              productId: 1,
              name: 'Viên',
              kind: DoseKind.oneOff,
              servings: 1,
              packVersion: 'test',
              lines: lines,
              deductions: const [],
            ),
          ),
        ]);
        final na = report.nutrients.singleWhere((s) => s.nutrientId == 'sodium');
        expect(na.amount, 2400, reason: how);
        expect(report.ulFlags.map((f) => f.nutrientId), contains('sodium'), reason: how);
      }
    });
  });
}
