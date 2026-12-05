// Vi khoáng bộ đọc nhãn nhận thêm ngày 05/12/2026 (mangan, molypden, crom, bo, vanadi, niken, florua, clorua): trước
// đó thành dòng tự do nên không được kiểm giới hạn an toàn.
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

String? _id(String line) => SupplementLabelParser.parseLines([line]).single.nutrientId;

DsldFact _fact(String ingredient, String amount, String unit) =>
    DsldFact(ingredient: ingredient, category: 'mineral', amount: amount, unit: unit, dvPercent: '', dvGroup: '');

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  test('nhận tên tiếng Anh, tiếng Việt và chữ đọc sai một ký tự', () {
    for (final (line, id) in const [
      ('Manganese 2.3 mg', 'manganese'),
      ('Mangan 2 mg', 'manganese'),
      ('Mananese 2 mg', 'manganese'),
      ('Molybdenum 45 mcg', 'molybdenum'),
      ('Molypden 45 mcg', 'molybdenum'),
      ('Chromium Picolinate 200 mcg', 'chromium'),
      ('Crom 35 mcg', 'chromium'),
      ('Boron Citrate 3 mg', 'boron'),
      ('Bo 3 mg', 'boron'),
      ('Vanadyl Sulfate 10 mg', 'vanadium'),
      ('Nickel 5 mcg', 'nickel'),
      ('Fluoride 1 mg', 'fluoride'),
      ('Chloride 72 mg', 'chloride'),
    ]) {
      expect(_id(line), id, reason: line);
    }
  });

  test('chất đứng trước ngoặc là chất của dòng, không phải chữ trong tên nguồn', () {
    for (final (line, id) in const [
      ('Manganese (as manganese ascorbate) 10 mg', 'manganese'),
      ('Boron (as calcium fructoborate) 3 mg', 'boron'),
      ('Chloride (as potassium chloride) 72 mg', 'chloride'),
      ('Zinc (as zinc ascorbate) 15 mg', 'zinc'),
      ('Magnesium (as magnesium chloride) 100 mg', 'magnesium'),
      ('Calcium (as calcium ascorbate) 50 mg', 'calcium'),
      ('Vitamin C (as calcium ascorbate) 500 mg', 'vitC'),
    ]) {
      expect(_id(line), id, reason: line);
    }
  });

  test('tên chỉ giống chữ (thuốc, thảo dược, enzym, muối) thì không thành vi khoáng', () {
    for (final line in const [
      'Glucosamine Hydrochloride 1500 mg',
      'Sodium Chloride 500 mg',
      'Mannanase 100 mg',
      'Cyrtomium Rhizome Extract 20 mg',
      'Huang Bo 50 mg',
      'Bo He Herb Extract 50 mg',
      'S-(2-Boronethyl)-L-Cysteine 5 mg',
    ]) {
      expect(_id(line), isNull, reason: line);
    }
    expect(_id('Magnesium Chloride 200 mg'), 'magnesium');
    expect(_id('Choline Chloride 100 mg'), 'choline');
  });

  test('thêm từ thư viện NIH DSLD: mangan, bo, vanadi thành đúng chất để kiểm giới hạn', () {
    final mapped = DsldIngredientMapper.mapProduct(
      DsldProductDetail(
        dsldId: 1,
        barcode: '000',
        productName: 'Multi',
        brandName: 'Brand',
        servingSize: '1 Tablet',
        supplementForm: 'Tablet',
        netContents: '60',
        suggestedUse: '',
        otherIngredients: '',
        facts: [_fact('Manganese', '20', 'mg'), _fact('Boron', '25', 'mg'), _fact('Vanadium', '2', 'mg')],
      ),
      pack,
    );
    expect([for (final l in mapped.ingredients) l.nutrientId], ['manganese', 'boron', 'vanadium']);
    expect(mapped.ingredients.map((l) => l.freeName), everyElement(isNull));
    expect(mapped.ingredients.map((l) => l.isCompound), everyElement(isFalse));
  });

  CompoundKind kindOf(String line) => SupplementLabelParser.parseLines([line]).single.compoundKind;

  test('bo, vanadi ghi tên hợp chất thì chưa rõ dạng; ghi "as/from" hay nguyên tố thì là nguyên tố', () {
    for (final line in const [
      'Boron Citrate 200 mg',
      'Boron Amino Acid Chelate 60 mg',
      'Phyto-Boron 216 mg',
      'OsteoBoron(R) Calcium Fructo-Borate 222 mg',
      'Vanadyl Sulfate 10 mg',
      'Bis (picolinato) Oxovanadium 15 mg',
      'Boron (Calcium Fructoborate) 3 mg',
    ]) {
      expect(kindOf(line), CompoundKind.unknown, reason: line);
    }
    for (final line in const [
      'Boron 3 mg',
      'Bo 3 mg',
      'Vanadium 50 mcg',
      'Boron (as boron citrate) 3 mg',
      'Boron from Calcium Fructoborate 3 mg',
      'Vanadium (as vanadyl sulfate) 1 mg',
      'Boron Citrate (elemental boron) 3 mg',
      // Chất khác giữ như trước.
      'Magnesium Citrate 200 mg',
      'Chromium Picolinate 200 mcg',
    ]) {
      expect(kindOf(line), CompoundKind.elemental, reason: line);
    }
  });

  test('chưa rõ dạng vẫn tính cả con số trên nhãn vào giới hạn và đánh dấu chưa chắc', () {
    final lines = doseLinesFromIngredients(pack, const [
      ProductIngredient(
        id: 1,
        productId: 1,
        nutrientId: 'boron',
        freeName: null,
        form: NutrientForm.unknown,
        amountPerServing: 200,
        unit: 'mg',
        labelAmount: 200,
        labelUnit: 'mg',
        isCompound: true,
        origin: IngredientOrigin.barcode,
        confirmed: true,
      ),
    ], 1);
    expect(lines.single.amounts, {'boron': 200});
    expect(lines.single.uncertain, isTrue);
    expect(linesTouchUl(pack, 'boron', lines), isTrue);
  });
}
