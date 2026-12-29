// Chất mà nhãn không ghi lượng, chỉ ghi % hay "<1 g" (đặc tả dong-nhan-khong-ghi-luong).
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';

import '../helpers/pump_app.dart';

const _adult = 'Adults and children 4 or more years of age';

DsldFact _fact(
  String ingredient, {
  String category = 'mineral',
  String amount = '',
  String unit = '',
  String percent = '',
  String dvGroup = _adult,
  String form = '',
  int level = 0,
  bool sameRow = false,
}) => DsldFact(
  ingredient: ingredient,
  category: category,
  amount: amount,
  unit: unit,
  percent: percent,
  dvGroup: dvGroup,
  form: form,
  level: level,
  sameRow: sameRow,
);

DsldMappedProduct _map(List<DsldFact> facts) => DsldIngredientMapper.mapProduct(
  DsldProductDetail(
    dsldId: 1,
    barcode: '',
    productName: 'Thử',
    brandName: '',
    servingSize: '1 Bar',
    supplementForm: 'Bar',
    suggestedUse: '',
    otherIngredients: '',
    facts: facts,
  ),
  testPack,
);

List<(String, String, double, LabelUnit?)> _uncounted(DsldMappedProduct p) => [
  for (final u in p.uncounted) (u.nutrientId, u.sign, u.value, u.unit),
];

List<(String?, double?)> _lines(DsldMappedProduct p) => [for (final l in p.ingredients) (l.nutrientId, l.labelAmount)];

void main() {
  test('nhãn chỉ ghi %: báo canxi 8%, sắt 4%; 0% thì không (DSLD 2226)', () {
    final p = _map([
      _fact('Sodium', amount: '100', unit: 'mg'),
      // Thư viện để trống % khi nhãn ghi 0%.
      _fact('Vitamin A', category: 'vitamin'),
      _fact('Vitamin C', category: 'vitamin'),
      _fact('Calcium', percent: '8'),
      _fact('Iron', percent: '4'),
    ]);
    expect(_lines(p), [('sodium', 100.0)]);
    expect(_uncounted(p), [('calcium', '', 8.0, null), ('iron', '', 4.0, null)]);
  });

  test('DSLD ghi % ở cột đơn vị: cũng báo, không thành dòng cần sửa; không có số thì bỏ (DSLD 13128)', () {
    final p = _map([
      _fact('Dietary Fiber', category: 'fiber', amount: '4', unit: 'g'),
      _fact('Vitamin A', category: 'vitamin', unit: '%'),
      _fact('Calcium', amount: '35', unit: '%'),
      _fact('Phosphorus', amount: '20', unit: '%'),
    ]);
    expect(_lines(p), [('fiber', 4.0)]);
    expect(_uncounted(p), [('calcium', '', 35.0, null), ('phosphorus', '', 20.0, null)]);
  });

  test('"<40 mg", "<1 g": báo chữ trên nhãn, không tính là 0 hay là 1 (DSLD 7434)', () {
    final p = _map([
      _fact('Vitamin C', category: 'vitamin', amount: '500', unit: 'mg'),
      _fact('Sodium', amount: '<40', unit: 'mg'),
      _fact('Added Sugars', category: 'sugar', amount: '<1', unit: 'Gram(s)', percent: ''),
    ]);
    expect(_lines(p), [('vitC', 500.0)]);
    expect(_uncounted(p), [('sodium', '<', 40.0, LabelUnit.mg), ('addedSugar', '<', 1.0, LabelUnit.g)]);
  });

  test('chất đã có dòng ghi lượng thì không báo, kể cả folate với axit folic', () {
    final p = _map([
      _fact('Calcium', amount: '200', unit: 'mg'),
      _fact('Calcium', percent: '20'),
      _fact('Folic Acid', category: 'vitamin', amount: '400', unit: 'mcg'),
      _fact('Folate', category: 'vitamin', percent: '100'),
    ]);
    expect(_lines(p), [('calcium', 200.0), ('folicAcid', 400.0)]);
    expect(p.uncounted, isEmpty);
  });

  test('mỗi chất báo một lần, theo % của người lớn; giữ dạng và dấu trên nhãn', () {
    final p = _map([
      _fact('Zinc', percent: '60', dvGroup: 'Children under 4 years of age', form: 'Zinc Oxide'),
      _fact('Zinc', percent: '<2', form: 'Zinc Oxide', sameRow: true),
      _fact('Zinc', percent: '5'),
    ]);
    expect(p.ingredients, isEmpty);
    expect(_uncounted(p), [('zinc', '<', 2.0, null)]);
    expect(p.uncounted.single.labelForm, 'Zinc Oxide');
  });

  test('tên có số mà nhãn không ghi gì ("Vitamin B6"): không thành dòng thiếu lượng', () {
    final p = _map([
      _fact('Vitamin B6', category: 'vitamin'),
      _fact('Vitamin B12', category: 'vitamin', percent: '50'),
    ]);
    expect(p.ingredients, isEmpty);
    expect(_uncounted(p), [('vitB12', '', 50.0, null)]);
  });

  test('chất app không theo dõi thì không báo', () {
    expect(
      _map([_fact('Protein', category: 'protein', percent: '10'), _fact('Silica', percent: '3')]).uncounted,
      isEmpty,
    );
  });

  test('đơn vị lạ vẫn là dòng cần chọn đơn vị như cũ', () {
    final p = _map([_fact('Vitamin A', category: 'vitamin', amount: '1667', unit: 'mcg RE')]);
    expect(_lines(p), [('vitA', 1667.0)]);
    expect(p.ingredients.single.labelUnit, isNull);
    expect(p.uncounted, isEmpty);
  });
}
