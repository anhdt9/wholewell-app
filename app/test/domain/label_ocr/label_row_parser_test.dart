// Bộ đọc nhãn trên hàng đã dựng từ OCR (đặc tả label-reading-accuracy, mục 2): các lỗi OCR gặp trong bộ thử NIH DSLD.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

List<ParsedIngredientLine> _parse(List<String> rows, {Set<int> uncertain = const {}}) =>
    SupplementLabelParser.parsePackage(rows, uncertainRows: uncertain).ingredients;

ParsedIngredientLine _one(String row) => _parse([row]).single;

void main() {
  group('lượng và đơn vị', () {
    test('lượng ngoài ngoặc, không lấy số trong phần dạng', () {
      final p = _one('Calcium (as calcium carbonate 1250 mg) 500 mg 38%');
      expect((p.nutrientId, p.amount, p.unit), ('calcium', 500, LabelUnit.mg));
    });

    test('đơn vị OCR đọc sai vẫn nhận ra', () {
      for (final (row, amount, unit) in const [
        ('Vitamin D3 4001U', 400.0, LabelUnit.iu),
        ('Vitamin B12 6 mog', 6.0, LabelUnit.ug),
        ('Selenium 55 mcq', 55.0, LabelUnit.ug),
        ('Zinc 1Omg', 10.0, LabelUnit.mg),
        ('Manganese Img 50%', 1.0, LabelUnit.mg),
        ('Niacinamide......30 mg', 30.0, LabelUnit.mg),
      ]) {
        final p = _one(row);
        expect((p.amount, p.unit), (amount, unit), reason: row);
      }
    });

    test('"mo" giữ lượng, để trống đơn vị cho người dùng chọn', () {
      final p = _one('Biotin 300 mo');
      expect((p.nutrientId, p.amount, p.unit), ('biotin', 300, null));
    });

    test('đơn vị cụt hay hỏng thì hàng cần kiểm', () {
      for (final row in const ['Vitamin B12 (as methylcobalamin) 63 mc', 'Selenium 35 mcn 64%', 'Molybdenum 20 ncg']) {
        final p = _one(row);
        expect(p.unit, LabelUnit.ug, reason: row);
        expect(p.rowUncertain, isTrue, reason: row);
      }
    });

    test('số lạ đứng trước lượng thì hàng cần kiểm', () {
      expect(_one('Zinc 8 42 mcg').rowUncertain, isTrue);
      expect(_one('Vitamin D3 (as Cholecalciferol 2930 44 mg').rowUncertain, isTrue);
      expect(_one('Vitamin B12 30 mcg 1250%').rowUncertain, isFalse);
    });

    test('hàng bước dựng bảng không chắc thì cần kiểm', () {
      final lines = _parse(['Vitamin C 60 mg', 'Zinc 15 mg'], uncertain: {1});
      expect([for (final l in lines) l.rowUncertain], [false, true]);
    });
  });

  group('tên chất', () {
    test('dấu Latin OCR thêm vào không làm mất tên chất', () {
      expect(_one('Vitamín B6 2 mg 143%').nutrientId, 'vitB6');
      expect(_one('Mançanese 2 mg').nutrientId, 'manganese');
    });

    test('tên chất ngắn phải đứng đầu từ', () {
      expect(_one('Standardiod extract 10 mg').nutrientId, isNull);
      expect(_one('Iron 18 mg').nutrientId, 'iron');
    });

    test('OCR thêm chữ n sau sodium', () {
      expect(_one('Sodiumn 5mg <1%').nutrientId, 'sodium');
      expect(_one('Sodium Ascorbate 100 mg').nutrientId, isNot('sodium'));
    });

    test('không mượn tên dòng trước khi dòng có tên riêng', () {
      final lines = _parse(['Zinc (as zinc citrate', '5-HTP 150 mg']);
      expect(lines.where((l) => l.nutrientId == 'zinc' && l.amount == 150), isEmpty);
    });
  });

  group('hàng có tên chất mà không đọc được lượng', () {
    test('ra dòng chưa có lượng, giữ thứ tự trên nhãn', () {
      final lines = _parse([
        'Vitamin C 60 mg',
        'Niacin 5%',
        'Riboflavin (vitamin B2) L50',
        'Vitamin B12 (as Cyanocobalamin) 46',
        'Linc (from Zinc Sulfate)',
        'Iron 18 mg',
      ]);
      expect(
        [for (final l in lines) (l.nutrientId, l.amount)],
        [('vitC', 60), ('niacin', null), ('riboflavin', null), ('vitB12', null), ('zinc', null), ('iron', 18)],
      );
    });

    test('lượng ở hàng sau thì ghép vào, không thêm dòng chưa có lượng', () {
      final lines = _parse(['Vitamin D3 (as cholecalciferol)', '25 mcg 125%']);
      expect([for (final l in lines) (l.nutrientId, l.amount)], [('vitD', 25)]);
    });

    test('chất đã có dòng kèm lượng thì không thêm', () {
      final lines = _parse(['Magnesium (as magnesium oxide)', 'Vitamin C 60 mg', 'Magnesium 100 mg']);
      expect(lines.where((l) => l.nutrientId == 'magnesium').map((l) => l.amount), [100]);
    });

    test('Nutrition Facts in vitamin chỉ bằng % thì không thêm dòng', () {
      final lines = _parse(['Nutrition Facts', 'Sodium 25mg 1%', 'Vitamin A 45%', 'Calcium 0%', 'Iron 1mg 6%']);
      expect([for (final l in lines) l.nutrientId], ['sodium', 'iron']);
      final supp = _parse(['Supplement Facts', 'Niacin 5%', 'Iron 1mg 6%']);
      expect([for (final l in supp) (l.nutrientId, l.amount)], [('niacin', null), ('iron', 1)]);
    });

    test('danh sách thành phần và hàng chỉ có tên không thành dòng', () {
      expect(_parse(['Calcium Sulfate']), isEmpty);
      expect(_parse(['Sodium']), isEmpty);
      expect(_parse(['Niacinamide, Zinc Oxide, d-Calcium Pantothenate, Copper Sulfate,']), isEmpty);
    });
  });
}
