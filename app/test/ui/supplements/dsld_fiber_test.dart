// Chất xơ trên nhãn DSLD: chỉ giữ dòng tổng.
// (Tách từ `audit_chat_luong_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import '../../helpers/pump_app.dart';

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

void main() {
  final pack = testPack;

  group('mục 5: chất xơ trên nhãn DSLD', () {
    test('dòng tổng và dòng chất xơ hòa tan: chỉ giữ dòng tổng, như bộ đọc chữ (5 g, không phải 9 g)', () {
      final mapped = DsldIngredientMapper.mapProduct(
        _dsld([
          _fact('Dietary Fiber', '5', 'Gram(s)', category: 'fiber'),
          _fact('Soluble Fiber', '4', 'Gram(s)', category: 'fiber'),
          _fact('Zinc', '10', 'mg'),
        ]),
        pack,
      );
      expect([for (final l in mapped.ingredients) (l.nutrientId, l.labelAmount)], [('fiber', 5.0), ('zinc', 10.0)]);
      final ocr = SupplementLabelParser.parseLines(['Dietary Fiber 5 g', 'Soluble Fiber 4 g']);
      expect([for (final l in ocr) (l.nutrientId, l.amount)], [('fiber', 5.0)]);
    });
  });
}
