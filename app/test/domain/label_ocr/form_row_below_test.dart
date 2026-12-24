// Dạng in ở hàng ngay dưới lượng: "Vitamin E 90 mg 600%" rồi "(as dl-alpha tocopheryl acetate)" (đặc tả
// label-reading-accuracy, mục 2). Chữ nhãn lấy từ ảnh nhãn NIH DSLD, giữ nguyên lỗi OCR; số trong ghi chú là mã DSLD.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/label_second_read.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

/// Các dòng của chất [nid] đọc được từ các hàng nhãn.
List<ParsedIngredientLine> _of(String nid, List<String> rows) => [
  for (final p in SupplementLabelParser.parseLines(rows))
    if (p.nutrientId == nid) p,
];

(String, String?, String) _read(String nid, List<String> rows) {
  final p = _of(nid, rows).single;
  return (p.form, p.labelForm, p.rawRows.join(','));
}

const _b6 = 'Vitamin B6 (as pyridoxine HCl) 2 mg 118%';

/// Mọi cách ngắt phần nêu dạng [group] thành ba khúc quanh hàng "[name] [amount]", có khi chen hay ghép hàng của chất khác
/// (bảng hai cột).
Iterable<List<String>> _breaks(String name, String amount, String group) sync* {
  final words = group.split(' ');
  // Hàng có lượng chưa nêu dạng, nhiều nhất chỉ có "(as".
  for (var i = 0; i <= 1; i++) {
    final a = words.sublist(0, i).join(' ');
    for (var j = i + 1; j <= words.length; j++) {
      final b = words.sublist(i, j).join(' ');
      final c = words.sublist(j).join(' ');
      yield ['$name $amount $a'.trim(), b, c];
      yield ['$name $a $amount', '$b $_b6', c];
      yield ['$name $amount $a'.trim(), b, _b6, c];
    }
  }
}

void main() {
  group('tính như in cùng hàng', () {
    test('mọi chất có dạng để tính', () {
      for (final (nid, name, amount, group) in const [
        ('vitE', 'Vitamin E', '90 mg 600%', '(as d-alpha tocopheryl succinate)'),
        ('vitE', 'Vitamin E', '90 mg 600%', '(as dl-alpha tocopheryl acetate)'),
        ('vitE', 'Vitamin E', '90 mg 600%', '(as mixed tocopherols)'),
        ('folate', 'Folate', '680 mcg DFE 170%', '(as L-5-methyltetrahydrofolate)'),
        ('folate', 'Folate', '680 mcg DFE 170%', '(as folic acid)'),
        ('folate', 'Folate', '400 mcg 100%', '(as folic acid)'),
        ('vitA', 'Vitamin A', '900 mcg RAE 100%', '(as retinyl palmitate)'),
        ('vitA', 'Vitamin A', '900 mcg RAE 100%', '(as beta-carotene)'),
        ('vitA', 'Vitamin A', '900 mcg RAE 100%', '(as beta-carotene and retinyl palmitate)'),
        ('calcium', 'Calcium', '225 mg 17%', '(as calcium citrate)'),
        ('iron', 'Iron', '18 mg 100%', '(as ferrous gluconate)'),
      ]) {
        final same = _of(nid, ['$name $group $amount']).single;
        final below = _of(nid, ['$name $amount', group, 'Zinc (as zinc oxide) 11 mg 100%']).single;
        expect((below.form, below.labelForm), (same.form, same.labelForm), reason: '$name $group');
        expect((below.amount, below.unit, below.compoundKind), (same.amount, same.unit, same.compoundKind));
        expect(below.rawRows, [1, 0], reason: 'dải ảnh gồm cả hàng nêu dạng');
      }
    });

    test('vitamin E trên nhãn thật', () {
      for (final (rows, form, labelForm) in const [
        // 216599, 241482, 6021
        (['Vitamin E 6.7 mg 45%', '(as d-alpha tocopheryl acetate)'], 'natural_2r', 'd-alpha tocopheryl acetate'),
        (
          ['Vitamin E 67 mg 447%', '(from d-alpha tocopheryl acetate from soy)', 'Other Ingredients: Soybean oil.'],
          'natural_2r',
          'd-alpha tocopheryl acetate from soy',
        ),
        (['Vitamin E 200 IU 667%', '(as d-Alpha Tocopheryl Acetate)'], 'natural_2r', 'd-Alpha Tocopheryl Acetate'),
        // 287293, 9134
        (
          ['Vitamin E 450 mg 3,000%', '(as dl-Alpha Tocopheryl Acetate)'],
          'synthetic_2r',
          'dl-Alpha Tocopheryl Acetate',
        ),
        (
          ['Vitamin E 210 IU 70096', '(as dl-Alpha Tocopheryl Succinate)'],
          'synthetic_2r',
          'dl-Alpha Tocopheryl Succinate',
        ),
        // 334279: nhãn không in ngoặc.
        (['Vitamin E 301U 100%', 'DL-Alpha Tocopheryl Acetate 50%', 'Vitamin B1 7mg 466%'], 'synthetic_2r', null),
      ]) {
        expect(_read('vitE', rows), (form, labelForm, '1,0'), reason: rows.join(' / '));
      }
    });

    test('phần nêu dạng tràn xuống hàng nữa', () {
      final e = _of('vitE', ['Vitamin E 90 mg 600%', '(as d-alpha tocopheryl', 'succinate)', _b6]).single;
      expect((e.form, e.rawRows.join(',')), (NutrientForm.natural2r, '1,2,0'));
      // 305132
      final calcium = _of('calcium', [
        'Calcium 600mg 46%',
        '(70% as dicalcium malate &',
        '30% as calcium carbonate)',
        '|Magnesium 200mg 48%',
      ]).single;
      expect((calcium.form, calcium.rawRows.join(',')), ('calcium_carbonate', '1,2,0'));
    });

    test('chữ của cột bên cạnh lẫn vào hàng dưới; OCR đọc sai dấu ngoặc', () {
      for (final (nid, rows, form) in const [
        // 45244, 309964, 259923
        ('vitE', ['Vitamin E 6 IU 20%', 'Gel (as d-alpha tocopheryl acetate USP/NF) Q-Gel®, Softsules®'], 'natural_2r'),
        (
          'vitE',
          [
            'Vitamin E 450 mg 3,000%| medications, planning any medical or surgd',
            'procedure or have any medical condition, corst (as dl-Alpha Tocopheryl Acetate your doctor before use.',
          ],
          'synthetic_2r',
        ),
        ('calcium', ['Calcium 20 mg 2%', 'older, take 1 (as Calcium Citrate)'], 'calcium_citrate'),
        // 271333
        ('calcium', ['Calcium 70 mg 6%', 'las Calcium Carbonate and Dibasic Calcium Phosphate)'], 'calcium_carbonate'),
      ]) {
        expect(_of(nid, rows).single.form, form, reason: rows.join(' / '));
      }
      // 66396: hai cột, mỗi chất lấy đúng dạng của mình.
      const rows = [
        'Vitamin E 6 IU 20% Chromium 25 mcg 21%',
        '(as dl-Alpha Tocopheryl Acetate) (as Chromium Picolinate)',
      ];
      expect(_read('vitE', rows), (NutrientForm.synthetic2r, 'dl-Alpha Tocopheryl Acetate', '1,0'));
      expect(_read('chromium', rows).$2, 'Chromium Picolinate');
    });
  });

  group('không lấy nhầm', () {
    test('hàng dưới là của chất khác', () {
      for (final (nid, rows) in const [
        // Dạng của silic, có chữ "choline".
        ('choline', ['Choline 10 mg 2%', 'Silicon (as Choline-Stabilized Orthosilicic Acid)', '5 mg']),
        ('selenium', ['Selenium 55 mcg 100%', '(as d-alpha tocopheryl succinate)']),
        ('vitE', ['Vitamin E 90 mg 600%', 'Vitamin K (as phytonadione) 80 mcg 67%']),
        ('vitE', ['Vitamin E 90 mg 600%', 'Vitamin E (as d-alpha tocopheryl succinate)']),
      ]) {
        final p = _of(nid, rows).first;
        expect((p.form, p.labelForm, p.rawRows.join(',')), (NutrientForm.unknown, null, '0'), reason: rows.join(' / '));
      }
    });

    test('hàng dưới có lượng riêng: không nói về cả lượng ở trên', () {
      for (final row in ['d-alpha tocopherol 20 mg', '(as d-alpha tocopherol) 20 mg']) {
        expect(_of('vitE', ['Vitamin E 90 mg 600%', row]).first.form, NutrientForm.unknown, reason: row);
      }
      // Lượng nằm trong ngoặc là lượng của cả hàng, ghi lại theo dạng.
      expect(
        _of('vitE', ['Vitamin E 180 mg 1200%', '(as 400 IU of dl-alpha tocopheryl acetate)']).single.form,
        NutrientForm.synthetic2r,
      );
    });

    test('hàng của chất đã nêu dạng: giữ dạng đó', () {
      expect(_read('vitE', ['Vitamin E (as mixed tocopherols) 90 mg 600%', '(as d-alpha tocopheryl succinate)']), (
        NutrientForm.unknown,
        'mixed tocopherols',
        '0',
      ));
    });

    test('nhìn trên ảnh không rõ "d" hay "dl": vẫn chưa rõ dạng', () {
      for (final rows in [
        ['Vitamin E 90 mg 600%', '(as d$unreadableChar-alpha tocopheryl acetate)'],
        ['Vitamin E 90 mg 600%', '(as natural vitamin E,', 'd$unreadableChar-alpha tocopheryl acetate)'],
      ]) {
        expect(_of('vitE', rows).single.form, NutrientForm.unknown, reason: rows.join(' / '));
      }
    });

    test('nhãn trộn hai nguồn, ngắt hàng ở bất kỳ chỗ nào: không bao giờ thành dạng tính nhẹ hơn', () {
      for (final (nid, name, amount, light, groups) in const [
        (
          'vitE',
          'Vitamin E',
          '90 mg 600%',
          NutrientForm.natural2r,
          ['(as d-alpha tocopheryl succinate and dl-alpha tocopheryl acetate)', 'as d-alpha and dl-alpha tocopherol)'],
        ),
        (
          'folate',
          'Folate',
          '680 mcg DFE 170%',
          NutrientForm.naturalFolate,
          ['(as L-5-methyltetrahydrofolate and folic acid)', '(as Metafolin and 200 mcg folic acid)'],
        ),
      ]) {
        for (final group in groups) {
          for (final rows in _breaks(name, amount, group)) {
            final forms = {for (final p in _of(nid, rows)) p.form};
            expect(forms, isNot(contains(light)), reason: rows.join(' / '));
          }
        }
      }
    });
  });

  test('cùng một hàng đọc hai lần, chỉ một lần thấy hàng dạng: giữ một dòng, có dạng', () {
    const amount = 'Vitamin E 90 mg 600%';
    const form = '(as dl-alpha tocopheryl acetate)';
    for (final rows in [
      [amount, form, _b6, amount],
      [amount, _b6, amount, form],
    ]) {
      expect(_of('vitE', rows).single.form, NutrientForm.synthetic2r, reason: rows.join(' / '));
    }
  });

  group('gộp hai lần đọc', () {
    List<ParsedIngredientLine> merged(List<String> first, List<String> second) {
      final m = LabelSecondRead.merge(first, const {}, second, const {});
      return SupplementLabelParser.parsePackage(m.lines, uncertainRows: m.uncertainLines).ingredients;
    }

    test('chất chỉ lần hai đọc ra: lấy đủ các hàng nêu dạng', () {
      final p = merged(['Zinc 11 mg 100%'], ['Zinc 11 mg 100%', 'Vitamin E 90 mg 600%', '(as d-alpha', 'tocopherol)']);
      expect([for (final x in p) x.nutrientId], ['zinc', 'vitE']);
      expect((p.last.form, p.last.rawRows.join(',')), (NutrientForm.natural2r, '2,3,1'));
    });

    test('hàng nêu dạng kèm lượng của chất lần đầu đã đọc: không thêm, chất kia không thành hai dòng', () {
      final p = merged(
        ['Zinc 11 mg 100%'],
        ['Vitamin E 90 mg 600%', '(as d-alpha tocopheryl succinate) Zinc 11 mg 100%'],
      );
      expect([for (final x in p) (x.nutrientId, x.amount)], [('zinc', 11.0), ('vitE', 90.0)]);
      expect(p.last.form, NutrientForm.unknown);
    });
  });
}
