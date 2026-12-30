/// Các hàng chữ OCR đọc ra khi thử trên S24 bằng ảnh nhãn thật (30/12/2026). Chỉ chép hàng chữ OCR, không có ảnh.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/data/services/ocr_service.dart';
import 'package:wholewell/domain/label_ocr/label_second_read.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

List<ParsedIngredientLine> _parse(List<String> rows, {Map<int, int> reread = const {}}) =>
    SupplementLabelParser.parsePackage(rows, rereadRows: reread).ingredients;

void main() {
  group('Đơn vị chỉ còn chữ "m"', () {
    test('chất nhãn luôn in bằng µg hay mg: đoán đơn vị, dòng cần kiểm', () {
      final se = _parse(['Selenium 55 m 100%']).single;
      expect((se.nutrientId, se.amount, se.unit, se.rowUncertain), ('selenium', 55, LabelUnit.ug, true));
      final left = _parse(['50% Selenium 55 m 100%']).single;
      expect((left.nutrientId, left.amount, left.unit), ('selenium', 55, LabelUnit.ug));
      final c = _parse(['Vitamin C 90 m 100%']).single;
      expect((c.nutrientId, c.amount, c.unit, c.rowUncertain), ('vitC', 90, LabelUnit.mg, true));
    });
    test('vitamin có số trong tên', () {
      final b12 = _parse(['Vitamin B12 6 m 250%']).single;
      expect((b12.nutrientId, b12.amount, b12.unit, b12.rowUncertain), ('vitB12', 6, LabelUnit.ug, true));
    });
    test('hàng không mở đầu bằng đúng tên chất, hay có hai chất: không đoán', () {
      expect(_parse(['Phgsohonis fps Dicalcium Phosphate) 20 m 2%']).where((p) => p.amount != null), isEmpty);
      final two = _parse(['Vitamin C 90 mg 100% Selenium 55 m 100%']);
      expect([for (final p in two) (p.nutrientId, p.amount)], [('vitC', 90), ('selenium', null)]);
    });
    test('đồng in bằng cả µg và mg: không đoán', () {
      expect(_parse(['Copper 0.9 m 100%']).where((p) => p.amount != null), isEmpty);
    });
  });

  group('Lần đọc thứ hai mang theo chất đã đọc', () {
    const iron = ['Iron (as Ferus fumarate) )1.9 mg', 'Iron (as Fers fumarate) 1.9 mg'];
    test('cùng chất, cùng lượng: một dòng, giữ dòng của lần đầu', () {
      final p = _parse(iron, reread: {1: 0}).single;
      expect((p.nutrientId, p.amount, p.labelForm), ('iron', 1.9, 'Ferus fumarate'));
      final biotin = _parse(['Biotin 30 mcg', 'Bioin 30 mcg 200% | Boron'], reread: {1: 0});
      expect(biotin.where((p) => p.nutrientId == 'biotin'), hasLength(1));
    });
    test('hai hàng của cùng một lần đọc, hay lượng khác nhau: giữ cả hai để người dùng so với nhãn', () {
      expect(_parse(iron), hasLength(2));
      expect(_parse(iron, reread: {0: 0, 1: 0}), hasLength(2));
      expect(_parse(['Iron 1.9 mg', 'Iron 19 mg'], reread: {1: 0}), hasLength(2));
    });
    test('hai dạng khác nhau đã nhận ra: giữ cả hai', () {
      final p = _parse(
        ['Vitamin E (as d-alpha tocopherol) 15 mg', 'Vitamin E (as dl-alpha tocopherol) 15 mg'],
        reread: {1: 0},
      );
      expect(p, hasLength(2));
    });
    test('hai ảnh khác nhau: giữ cả hai, có thể là hai bảng', () {
      const rows = ['Iron 18 mg', 'Zinc 11 mg', 'Iron 18 mg 100%'];
      expect(_parse(rows, reread: {2: 1}).where((p) => p.nutrientId == 'iron'), hasLength(2));
      expect(_parse(rows, reread: {2: 0}).where((p) => p.nutrientId == 'iron'), hasLength(1));
    });
    test('chỉ số hàng đọc lại dời theo ảnh khi ghép nhiều ảnh', () {
      final m = LabelSecondRead.merge(['Zinc 11 mg'], const {}, ['Zinc 11 mg', 'Iron 18 mg'], const {});
      expect(m.rereadLines, {1: 0});
      final all = OcrLabelResult.combine([
        const OcrLabelResult(lines: ['Vitamin C 90 mg', 'Vitamin D 10 mcg'], rereadLines: {1: 0}),
        OcrLabelResult(lines: m.lines, rereadLines: m.rereadLines),
      ]);
      expect(all.rereadLines, {1: 0, 3: 2});
    });
  });

  group('Bảng in thành đoạn văn', () {
    test('câu cảnh báo quá liều có số lạ dính trước lượng: không phải thành phần', () {
      expect(_parse(['dr pharmacist. When taken in excess of 3 3000 micrograms retinol']), isEmpty);
    });
    test('khối lượng muối của vitamin mà mất lượng tương đương: dòng chưa có lượng', () {
      final b1 = _parse([
        r'Eacth tablet contains: Thiamine nitrate 700 micrograms eQuiv. to Thiamine \VtaminBi)',
        'SS74 micogams',
      ]).singleWhere((p) => p.nutrientId == 'thiamin');
      expect(b1.amount, isNull);
    });
    test('lượng tương đương ở hàng dưới: lấy lượng đó', () {
      final b1 = _parse(['Thiamine nitrate 700 micrograms equiv. to Thiamine (Vitamin B1)', '567.4 micrograms'])
          .singleWhere((p) => p.nutrientId == 'thiamin');
      expect((b1.amount, b1.unit), (567.4, LabelUnit.ug));
    });
    test('khối lượng muối đọc hỏng không thành dạng của vitamin', () {
      final b6 = _parse(['100 micrograrmsequiv. to Pyridoxine (Vitamip B6) 600 midograms']).single;
      expect((b6.nutrientId, b6.amount, b6.unit, b6.rowUncertain), ('vitB6', 600, LabelUnit.ug, true));
      expect(b6.labelForm ?? '', isNot(contains('equiv')));
    });
    test('chữ m đọc thành "rn"', () {
      final e = _parse(['Vtarnin E) 3 IU']).single;
      expect((e.nutrientId, e.amount, e.unit), ('vitE', 3, LabelUnit.iu));
    });
    test('tên chỉ là phần cuối của ngoặc mở ở hàng trên: cần kiểm', () {
      expect(_parse(['terahydrate) 5 micrograms']).single.rowUncertain, isTrue);
    });
  });
}
