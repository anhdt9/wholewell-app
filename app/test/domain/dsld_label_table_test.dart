// Dựng lại bảng thành phần từ các dòng của NIH DSLD: mỗi hàng của nhãn một lượng, một chất không tính hai lần (đặc tả
// dsld-library, mục 6; kiểm toán 24/12/2026, D03). Số trong tên test là mã DSLD có cấu trúc đó.
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/dsld_label_table.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';

import '../helpers/pump_app.dart';

const _adults = 'Adults and children 4 or more years of age';
const _toddlers = 'Children less than 4 years of age';
const _pregnant = 'Pregnant and lactating women';

DsldFact _fact(
  String ingredient,
  String amount,
  String unit, {
  String category = 'vitamin',
  String form = '',
  String group = _adults,
  int level = 0,
  bool sameRow = false,
  String serving = '',
}) => DsldFact(
  ingredient: ingredient,
  category: category,
  amount: amount,
  unit: unit,
  dvGroup: group,
  form: form,
  level: level,
  sameRow: sameRow,
  serving: serving,
);

DsldProductDetail _product(List<DsldFact> facts, {String servingSize = '1 Tablet(s)', String amountServing = ''}) =>
    DsldProductDetail(
      dsldId: 1,
      barcode: '',
      productName: 'Thử',
      brandName: '',
      servingSize: servingSize,
      supplementForm: 'Tablet or Pill',
      suggestedUse: '',
      otherIngredients: '',
      facts: facts,
      amountServing: amountServing,
    );

/// Các hàng "tên lượng đơn vị" của bảng, hàng con thụt vào, "?" khi nhãn ghi nhiều lượng khác nhau.
List<String> _rows(DsldProductDetail detail) => [
  for (final r in DsldLabelTable.of(detail).rows)
    '${r.parent == null ? '' : '  '}${r.fact.ingredient} ${r.fact.amount} ${r.fact.unit}${r.amountsDiffer ? ' ?' : ''}',
];

String _serving(DsldProductDetail detail) => DsldLabelTable.of(detail).serving;

List<EditableIngredient> _lines(List<DsldFact> facts) =>
    DsldIngredientMapper.mapProduct(_product(facts), testPack).ingredients;

/// Mỗi dòng: chất (hoặc tên chất khác), lượng, đơn vị, chữ dạng.
List<(String, double?, LabelUnit?, String?)> _brief(List<DsldFact> facts) => [
  for (final l in _lines(facts)) (l.nutrientId ?? l.freeName!, l.labelAmount, l.labelUnit, l.labelForm),
];

void main() {
  group('khẩu phần mà các lượng tính theo', () {
    test('bảng một cột: theo bảng khi khác khẩu phần nhãn in (253002: uống 1-3 viên, bảng ghi của 3 viên)', () {
      final facts = [_fact('Vitamin C', '90', 'mg')];
      expect(_serving(_product(facts, amountServing: '3 Tablet(s)')), '3 Tablet(s)');
      expect(_serving(_product(facts)), '1 Tablet(s)');
      final mapped = DsldIngredientMapper.mapProduct(_product(facts, amountServing: '3 Tablet(s)'), testPack);
      expect(mapped.suggestedUnitsPerServing, 3);
    });

    test('nhiều cột là nhiều cách uống: lấy một cột, không cộng', () {
      final facts = [
        _fact('Vitamin C', '180', 'mg', serving: '2 Tablet(s)'),
        _fact('Vitamin C', '90', 'mg', serving: '1 Tablet(s)', sameRow: true),
        _fact('Zinc', '10', 'mg', category: 'mineral', serving: '2 Tablet(s)'),
        _fact('Zinc', '5', 'mg', category: 'mineral', serving: '1 Tablet(s)', sameRow: true),
      ];
      final detail = _product(facts, servingSize: '1 Tablet(s); 2 Tablet(s)');
      expect(_serving(detail), '1 Tablet(s)');
      expect(_rows(detail), ['Vitamin C 90 mg', 'Zinc 5 mg']);
    });

    test('cột ghi cho 100 g thì không lấy: chỉ khẩu phần nhãn in', () {
      final facts = [
        _fact('Calcium', '800', 'mg', category: 'mineral', serving: '100 Gram(s)'),
        _fact('Calcium', '240', 'mg', category: 'mineral', serving: '30 Gram(s) [1 scoop]', sameRow: true),
      ];
      final detail = _product(facts, servingSize: '30 Gram(s) [1 scoop]');
      expect(_serving(detail), '30 Gram(s) [1 scoop]');
      expect(_rows(detail), ['Calcium 240 mg']);
    });

    test('cột ghi đủ chất hơn; lượng 0 và "<1 g" vẫn là có ghi (47584, 273588)', () {
      final facts = [
        _fact('Magnesium', '126', 'mg', category: 'mineral', serving: '4 Tablet(s)'),
        _fact('Magnesium', '', '', category: 'mineral', serving: '2 Tablet(s)', sameRow: true),
        _fact('Zinc', '10', 'mg', category: 'mineral', serving: '4 Tablet(s)'),
        _fact('Zinc', '5', 'mg', category: 'mineral', serving: '2 Tablet(s)', sameRow: true),
      ];
      expect(_serving(_product(facts, servingSize: '2 Tablet(s); 4 Tablet(s)')), '4 Tablet(s)');
      final fiber = [
        _fact('Dietary Fiber', '2', 'Gram(s)', category: 'fiber', serving: '85 Gram(s)'),
        _fact('Dietary Fiber', '<1', 'Gram(s)', category: 'fiber', serving: '28.33 Gram(s)', sameRow: true),
        _fact('Calcium', '300', 'mg', category: 'mineral', serving: '85 Gram(s)'),
        _fact('Calcium', '100', 'mg', category: 'mineral', serving: '28.33 Gram(s)', sameRow: true),
        _fact('Sodium', '30', 'mg', category: 'mineral', serving: '85 Gram(s)'),
        _fact('Sodium', '', 'mg', category: 'mineral', serving: '28.33 Gram(s)', sameRow: true),
      ];
      expect(_serving(_product(fiber, servingSize: '28.33 Gram(s); 85 Gram(s)')), '28.33 Gram(s)');
    });
  });

  group('cột của người lớn', () {
    List<DsldFact> two(String a, String b, {String groupA = _adults, String groupB = _adults}) => [
      _fact('Vitamin C', '30', 'mg', serving: a, group: groupA),
      _fact('Vitamin C', '60', 'mg', serving: b, group: groupB, sameRow: true),
    ];

    test('cột ghi "Adults" (293904)', () {
      final facts = two('1 Gummy(ies) [Children Ages 8 and Up; 2.2g]', '2 Gummy(ies) [Adults; 4.4g]');
      expect(_serving(_product(facts)), '2 Gummy(ies) [Adults; 4.4g]');
      expect(_rows(_product(facts)), ['Vitamin C 60 mg']);
    });

    test('theo nhóm giá trị hằng ngày của các dòng (322511)', () {
      final facts = two('1 Gummy(ies)', '4 Gummy(ies)', groupA: _toddlers);
      expect(_serving(_product(facts)), '4 Gummy(ies)');
    });

    test('cột ghi cho trẻ em xếp sau cột không ghi gì (326761, 328138)', () {
      expect(_serving(_product(two('1 Gummy(ies) [Kids 4 to 12 Years]', '4 Gummy(ies)'))), '4 Gummy(ies)');
      expect(
        _serving(_product(two('1 Gummy(ies) [Children 9 years of age and older]', '2 Gummy(ies)'))),
        '2 Gummy(ies)',
      );
    });

    test('hai cột đều là tuổi: cột "từ … tuổi trở lên", không phải khoảng tuổi (19141, 204161, 272203)', () {
      for (final (younger, older) in [
        ('0.5 Tablet(s) [2 & 3 years of age]', '1 Tablet(s) [4 years of age and older]'),
        ('0.5 Tablet(s) [Ages 2-3]', '1 Tablet(s) [Ages 4+]'),
        ('1 Gummy Bear(s) [2-3 years]', '2 Gummy Bear(s) [4 & up]'),
        ('5 mL [Children 1-6 Years of Age (1 tsp)]', '10 mL [Children 7 Years and Older (2 tsp)]'),
        ('2.5 mL [1-18 years: 1/2 Teaspoon]', '5 mL [19+ years: 1 Teaspoon]'),
      ]) {
        expect(_serving(_product(two(younger, older))), older);
      }
    });
  });

  group('bộ nhiều loại viên uống cùng nhau: lấy mọi cột', () {
    test('hai loại viên không có chất chung (19028)', () {
      final facts = [
        _fact('Vitamin C', '120', 'mg', serving: '1 Tablet(s)'),
        _fact('Iron', '27', 'mg', category: 'mineral', serving: '1 Tablet(s)'),
        _fact('DHA', '200', 'mg', category: 'fatty acid', serving: '1 Softgel(s)'),
      ];
      expect(_rows(_product(facts, servingSize: '1 Tablet(s); 1 Softgel(s)')), [
        'Vitamin C 120 mg',
        'Iron 27 mg',
        'DHA 200 mg',
      ]);
    });

    test('lượng các chất chung không theo một tỷ lệ (207148)', () {
      final facts = [
        for (final (name, white, color) in [
          ('Vitamin C', '60', '500'),
          ('Vitamin E', '30', '15'),
          ('Biotin', '30', '60'),
        ]) ...[
          _fact(name, white, 'mg', serving: '1 Packet(s) [white]'),
          _fact(name, color, 'mg', serving: '1 Packet(s) [color]', sameRow: true),
        ],
      ];
      expect(_rows(_product(facts)), hasLength(6));
    });

    test('bột pha ghi thêm cột có sữa thì không phải bộ', () {
      final facts = [
        for (final (name, dry, milk) in [
          ('Vitamin C', '60', '61'),
          ('Calcium', '100', '400'),
          ('Potassium', '50', '430'),
        ]) ...[
          _fact(name, dry, 'mg', serving: '30 Gram(s)'),
          _fact(name, milk, 'mg', serving: '100 Gram(s)', sameRow: true),
        ],
      ];
      expect(_rows(_product(facts, servingSize: '30 Gram(s)')), [
        'Vitamin C 60 mg',
        'Calcium 100 mg',
        'Potassium 50 mg',
      ]);
    });
  });

  group('nhóm người', () {
    test('hàng chỉ của trẻ dưới 4 tuổi, thai phụ bỏ cùng hàng con khi đã có hàng của người lớn', () {
      final facts = [
        _fact('Folate', '400', 'mcg DFE'),
        _fact('Folate', '600', 'mcg DFE', group: _pregnant),
        _fact('Folic Acid', '350', 'mcg', group: '', level: 1),
      ];
      expect(_rows(_product(facts)), ['Folate 400 mcg DFE']);
    });

    test('nhãn chỉ ghi nhóm thai phụ thì vẫn là lượng của khẩu phần (81932)', () {
      expect(_rows(_product([_fact('Vitamin C', '120', 'mg', group: _pregnant)])), ['Vitamin C 120 mg']);
    });

    test('một hàng nhiều nhóm: lượng của người lớn', () {
      final facts = [
        _fact('Vitamin A', '750', 'mcg RAE', group: _toddlers),
        _fact('Vitamin A', '900', 'mcg RAE', sameRow: true),
      ];
      expect(_rows(_product(facts)), ['Vitamin A 900 mcg RAE']);
    });

    test('một hàng nhiều lượng khác nhau (pha nước, pha sữa): lượng nhỏ nhất, đánh dấu để kiểm (228823)', () {
      final facts = [
        _fact('Magnesium', '300', 'mg', category: 'mineral'),
        _fact('Magnesium', '220', 'mg', category: 'mineral', sameRow: true),
      ];
      expect(_rows(_product(facts)), ['Magnesium 220 mg ?']);
      expect(_lines(facts).single.groupsDiffer, isTrue);
    });
  });

  test('hàng vi chất DSLD gõ hai lần liền nhau: lấy một, hàng con về hàng đó (280187); khác dạng thì giữ cả hai', () {
    final facts = [
      _fact('Vitamin B6', '10', 'mg', form: 'Pyridoxine Hydrochloride'),
      _fact('Vitamin B6', '10', 'mg', form: 'Pyridoxine Hydrochloride'),
      _fact('Pyridoxal 5-Phosphate', '2', 'mg', group: '', level: 1),
      _fact('Vitamin B12', '50', 'mcg', form: 'Methylcobalamin'),
      _fact('Vitamin B12', '50', 'mcg', form: 'Cyanocobalamin'),
    ];
    expect(_rows(_product(facts)), [
      'Vitamin B6 10 mg',
      '  Pyridoxal 5-Phosphate 2 mg',
      'Vitamin B12 50 mcg',
      'Vitamin B12 50 mcg',
    ]);
  });

  group('hàng con là một phần của hàng tổng: mỗi chất tính một lần', () {
    test('giữ hàng tổng, tên hàng con đưa vào chỗ dạng', () {
      expect(
        _brief([
          _fact('Vitamin C', '500', 'mg', form: 'Ascorbic Acid'),
          _fact('Ascorbyl Palmitate', '50', 'mg', group: '', level: 1),
          _fact('Vitamin B6', '6.6', 'mg'),
          _fact('Pyridoxal 5-Phosphate', '3.96', 'mg', group: '', level: 1),
          _fact('Pyridoxine Hydrochloride', '2.64', 'mg', group: '', level: 1),
        ]),
        [
          ('vitC', 500.0, LabelUnit.mg, 'Ascorbic Acid, Ascorbyl Palmitate'),
          ('vitB6', 6.6, LabelUnit.mg, 'Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride'),
        ],
      );
    });

    test('hàng tổng không ghi lượng thì lấy các hàng con', () {
      expect(
        _brief([
          _fact('Magnesium', '', '', category: 'mineral', group: ''),
          _fact('Magnesium', '100', 'mg', category: 'mineral', form: 'Magnesium Oxide', level: 1),
          _fact('Magnesium', '50', 'mg', category: 'mineral', form: 'Magnesium Citrate', level: 1),
        ]),
        [('magnesium', 100.0, LabelUnit.mg, 'Magnesium Oxide'), ('magnesium', 50.0, LabelUnit.mg, 'Magnesium Citrate')],
      );
    });

    test('hàng tổng là khối lượng hợp chất: lượng nguyên tố ở hàng con', () {
      for (final (total, amount, form) in [
        ('Magnesium', '2000', 'Magnesium Orotate'), // 295238
        ('Magnesium Oxide', '343', ''), // 22206
      ]) {
        final lines = _brief([
          _fact(total, amount, 'mg', category: 'mineral', form: form),
          _fact('Magnesium', '126', 'mg', category: 'mineral', level: 1),
        ]);
        expect(lines, [('magnesium', 126.0, LabelUnit.mg, form.isEmpty ? total : form)]);
      }
    });

    test('% giá trị hằng ngày ghi ở hàng con thì hàng con là lượng của chất (299037)', () {
      expect(
        _brief([
          _fact('Magnesium', '1000', 'mg', category: 'mineral', group: ''),
          _fact('Magtein', '72', 'mg', category: 'mineral', form: 'Magnesium L-Threonate', level: 1),
        ]),
        [('magnesium', 72.0, LabelUnit.mg, 'Magtein, Magnesium L-Threonate')],
      );
    });

    test('hàng con cộng lại bằng tổng thì giữ tổng ("Vitamin K2 Blend")', () {
      expect(
        _brief([
          _fact('Vitamin K2', '180', 'mcg', group: ''),
          _fact('Menaquinone-4', '90', 'mcg', level: 1),
          _fact('Menaquinone-7', '90', 'mcg', level: 1),
        ]),
        [('vitK', 180.0, LabelUnit.ug, 'Menaquinone-4, Menaquinone-7')],
      );
    });

    test('hàng con ghi IU của tổng ghi mg (vitamin E 134 mg gồm 200 IU)', () {
      expect(
        _brief([
          _fact('Vitamin E', '134', 'mg', form: 'D-Alpha-Tocopherol'),
          _fact('Vitamin E', '200', 'IU', form: 'D-Alpha-Tocopherol', group: '', level: 1),
        ]).map((l) => (l.$1, l.$2, l.$3)),
        [('vitE', 134.0, LabelUnit.mg)],
      );
    });

    test('hàng con là chất khác thì vẫn giữ', () {
      expect(
        _brief([
          _fact('Vitamin C', '500', 'mg'),
          _fact('Citrus Bioflavonoids', '25', 'mg', category: 'non-nutrient/non-botanical', group: '', level: 1),
        ]).map((l) => l.$1),
        ['vitC', 'Citrus Bioflavonoids'],
      );
    });
  });

  group('vitamin A và folate: tách phần tính vào giới hạn an toàn', () {
    test('vitamin A gồm beta-caroten và palmitate cộng đúng bằng tổng: giữ hai phần', () {
      final lines = _lines([
        _fact('Vitamin A', '5000', 'IU'),
        _fact('Beta-Carotene', '2500', 'IU', group: '', level: 1),
        _fact('Vitamin A Palmitate', '2500', 'IU', group: '', level: 1),
      ]);
      expect(
        [for (final l in lines) (l.labelAmount, l.form)],
        [(2500.0, NutrientForm.betaCarotene), (2500.0, NutrientForm.retinol)],
      );
    });

    test('không cộng đủ thì giữ tổng, tính cả vào giới hạn', () {
      final lines = _lines([
        _fact('Vitamin A', '5000', 'IU', form: 'Retinyl Palmitate'),
        _fact('Beta-Carotene', '1000', 'IU', group: '', level: 1),
      ]);
      expect([for (final l in lines) (l.labelAmount, l.form)], [(5000.0, NutrientForm.retinol)]);
    });

    test('folate µg DFE gồm axit folic µg: một dòng, giới hạn tính phần axit folic', () {
      final lines = _lines([_fact('Folate', '680', 'mcg DFE'), _fact('Folic Acid', '400', 'mcg', group: '', level: 1)]);
      expect(
        [for (final l in lines) (l.nutrientId, l.labelAmount, l.labelUnit, l.folicAcidUg)],
        [('folate', 680.0, LabelUnit.ugDfe, 400.0)],
      );
    });

    test('"Folic Acid 666 mcg DFE" là 666 µg DFE folate (242426), không phải 666 µg axit folic', () {
      final lines = _lines([_fact('Folic Acid', '666', 'mcg DFE')]);
      expect([for (final l in lines) (l.nutrientId, l.labelAmount, l.labelUnit)], [('folate', 666.0, LabelUnit.ugDfe)]);
    });

    test('axit folic gõ nhầm mg dưới tổng µg DFE thì bỏ (276451: 400 µg DFE gồm "120 mg")', () {
      final lines = _lines([_fact('Folate', '400', 'mcg DFE'), _fact('Folic Acid', '120', 'mg', group: '', level: 1)]);
      expect([for (final l in lines) (l.nutrientId, l.labelAmount, l.folicAcidUg)], [('folate', 400.0, null)]);
    });

    test('methylfolate dưới tổng folate: dạng folate tự nhiên, không vào giới hạn (320576)', () {
      final lines = _lines([
        _fact('Folate', '1333', 'mcg DFE'),
        _fact('L-5-Methyltetrahydrofolate', '800', 'mcg', group: '', level: 1),
      ]);
      expect([for (final l in lines) (l.labelAmount, l.form)], [(1333.0, NutrientForm.naturalFolate)]);
    });
  });

  group('hàng khác mang tên chất đã có hàng riêng', () {
    test('nguồn mà hàng của chất nêu ở chỗ dạng thì không cộng (326391, 322780)', () {
      expect(
        _brief([
          _fact('Choline', '200', 'mg', form: 'Choline Bitartrate'),
          _fact('Choline Bitartrate', '500', 'mg'),
          _fact('Vitamin C', '1000', 'mg', form: 'PureWay-C'),
          _fact('PureWay-C', '1111', 'mg', form: 'Vitamin C'),
        ]),
        [('choline', 200.0, LabelUnit.mg, 'Choline Bitartrate'), ('vitC', 1000.0, LabelUnit.mg, 'PureWay-C')],
      );
    });

    test('phần nằm trong hỗn hợp, không có giá trị hằng ngày riêng thì không cộng (301064)', () {
      expect(
        _brief([
          _fact('Vitamin D', '25', 'mcg', form: 'Cholecalciferol'),
          _fact('Sleep Blend', '500', 'mg', category: 'blend', group: ''),
          _fact('Vitamin D3', '1000', 'IU', group: '', level: 1),
        ]).map((l) => (l.$1, l.$2)),
        [('vitD', 25.0)],
      );
    });

    test('muối của khoáng đã ghi lượng nguyên tố: không cộng, tên muối ở chỗ dạng (332194)', () {
      final line = _lines([
        _fact('Iron', '65', 'mg', category: 'mineral'),
        _fact('Ferrous Sulfate', '325', 'mg', category: 'mineral'),
      ]).single;
      expect((line.nutrientId, line.labelAmount, line.labelForm), ('iron', 65.0, 'Ferrous Sulfate'));
      expect(line.form, 'ferrous_sulfate');
      expect((line.isCompound, line.compoundNameOnly), (false, false));
    });

    test('hợp chất ghi trước, lượng của chất không có giá trị hằng ngày riêng: vẫn không cộng (264228, 276982)', () {
      expect(
        _brief([
          _fact('Monobasic Potassium Phosphate', '155', 'mg', category: 'mineral'),
          _fact('Potassium', '45', 'mg', category: 'mineral', group: ''),
          _fact('Magnesium Chloride', '920', 'mg', category: 'mineral', group: ''),
          _fact('Magnesium', '100', 'mg', category: 'mineral', group: ''),
        ]),
        [
          ('potassium', 45.0, LabelUnit.mg, 'Monobasic Potassium Phosphate'),
          ('magnesium', 100.0, LabelUnit.mg, 'Magnesium Chloride'),
        ],
      );
    });

    test('hai lượng thật của một chất thì giữ cả hai để người dùng kiểm', () {
      for (final facts in [
        // 174904
        [_fact('Iodide', '7.5', 'mg', category: 'mineral'), _fact('Iodine', '5', 'mg', category: 'mineral')],
        // 264178
        [
          _fact('Ferronyl Iron', '40', 'mg', category: 'mineral'),
          _fact('Iron', '10', 'mg', category: 'mineral', form: 'Iron Bisglycinate'),
        ],
        // 246725
        [_fact('Niacin', '20', 'mg'), _fact('Niacinamide', '380', 'mg')],
        // 182976
        [_fact('Vitamin D2', '400', 'IU'), _fact('Vitamin D3', '400', 'IU')],
        // 321354
        [_fact('Vitamin K', '7.5', 'mcg', form: 'Vitamin K1'), _fact('Vitamin K2', '7.5', 'mcg')],
      ]) {
        final lines = _lines(facts);
        expect(lines, hasLength(2), reason: facts.first.ingredient);
        expect({for (final l in lines) l.nutrientId}, hasLength(1), reason: facts.first.ingredient);
      }
    });
  });
}
