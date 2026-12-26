import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/label_second_read.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

void main() {
  group('LabelSecondRead.merge', () {
    test('lần hai đọc ra chất lần đầu bỏ sót: chỉ thêm hàng của lần hai làm ra dòng đó', () {
      final m = LabelSecondRead.merge(
        ['Supplement Facts', 'Vitamin C 90 mg 100%'],
        const {},
        ['Supplement Facts', 'Vitamin C 90 mg 100%', 'Pantothenic Acid', '(as calcium pantothenate) 10 mg 200%'],
        const {},
      );
      final parsed = SupplementLabelParser.parsePackage(m.lines, uncertainRows: m.uncertainLines).ingredients;
      expect([for (final p in parsed) (p.nutrientId, p.amount)], [('vitC', 90.0), ('pantothenic', 10.0)]);
      expect(m.sources.take(2), [(0, 0), (0, 1)]);
      expect(m.sources, contains((1, 3)));
      expect(m.sources, isNot(contains((1, 1))));
      expect(m.uncertainLines, isEmpty);
    });

    test('hai lần đọc lệch lượng: hàng của lần đầu thành không chắc, không thêm dòng thứ hai', () {
      final m = LabelSecondRead.merge(['Riboflavin 65 mg'], const {}, ['Riboflavin 6.5 mg'], const {});
      expect(m.lines, ['Riboflavin 65 mg']);
      expect(m.uncertainLines, {0});
      final parsed = SupplementLabelParser.parsePackage(m.lines, uncertainRows: m.uncertainLines).ingredients;
      expect(parsed.single.rowUncertain, isTrue);
    });

    test('lần đầu chỉ đọc ra tên chất, lần hai đọc ra cả lượng: lấy hàng của lần hai', () {
      // Nhãn mẫu 15757, 321541.
      final m = LabelSecondRead.merge(
        ['Vitamin E 11 10 38%', 'Viamin B12 (as cyanoobalamin) O0', 'Zinc 11 mg 100%'],
        const {},
        ['Vitamin E 11 IU 38%', 'Vitamin B12 (as cyanocobalamin) 24 mcg 1000%', 'Zinc 11 mg 100%'],
        const {},
      );
      final parsed = SupplementLabelParser.parsePackage(m.lines, uncertainRows: m.uncertainLines).ingredients;
      expect(
        {for (final p in parsed) (p.nutrientId, p.amount, p.unit)},
        {('vitE', 11.0, LabelUnit.iu), ('vitB12', 24.0, LabelUnit.ug), ('zinc', 11.0, LabelUnit.mg)},
      );
      expect(parsed, hasLength(3));
      expect(m.sources, [(0, 0), (0, 1), (0, 2), (1, 0), (1, 1)]);
    });

    test('cả hai lần không đọc ra lượng: giữ nguyên lần đầu', () {
      final m = LabelSecondRead.merge(['Biotin 2109'], const {}, ['Biotin 63 2109'], const {});
      expect(m.lines, ['Biotin 2109']);
      expect(m.uncertainLines, isEmpty);
    });

    test('hai lần cùng lượng: giữ nguyên lần đầu; axit folic và folate tính là một chất', () {
      final m = LabelSecondRead.merge(
        ['Zinc 11 mg', 'Folate 400 mcg DFE'],
        const {},
        ['Zinc 11 mg', 'Folic Acid 240 mcg'],
        const {},
      );
      expect(m.lines, ['Zinc 11 mg', 'Folate 400 mcg DFE']);
      expect(m.uncertainLines, {1});
    });

    test('hàng không chắc của lần hai giữ dấu khi được thêm; lần hai rỗng thì trả lần đầu', () {
      final m = LabelSecondRead.merge(['Zinc 11 mg'], const {}, ['Zinc 11 mg', 'Iron 18 mg'], const {1});
      expect(m.lines, ['Zinc 11 mg', 'Iron 18 mg']);
      expect(m.uncertainLines, {1});
      final same = LabelSecondRead.merge(['Zinc 11 mg'], const {0}, const [], const {});
      expect(same.lines, ['Zinc 11 mg']);
      expect(same.uncertainLines, {0});
      expect(same.sources, [(0, 0)]);
    });
  });
}
