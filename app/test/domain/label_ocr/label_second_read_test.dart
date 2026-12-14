import 'package:flutter_test/flutter_test.dart';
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
