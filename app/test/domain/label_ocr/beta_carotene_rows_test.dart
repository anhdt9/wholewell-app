// Hàng mang tên beta-caroten ghi g, mg, µg là khối lượng beta-caroten, không phải µg vitamin A: 2 µg beta-caroten bổ
// sung bằng 1 µg RAE (FDA, 21 CFR 101.9(c)(8)(iv), chú thích 3; đặc tả label-scan-inventory, mục B1.8; kiểm toán dinh
// dưỡng 24/12/2026, D04). Chữ nhãn lấy từ nhãn NIH DSLD; số trong ghi chú là mã DSLD.
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import '../../helpers/pump_app.dart';

const _mass = NutrientForm.betaCaroteneMass;
const _beta = NutrientForm.betaCarotene;
const _unknown = NutrientForm.unknown;
const _retinol = NutrientForm.retinol;

/// Các dòng vitamin A đọc từ [rows]: (lượng, đơn vị, dạng).
List<(double?, LabelUnit?, String)> _vitA(List<String> rows) => [
  for (final l in SupplementLabelParser.parseLines(rows))
    if (l.nutrientId == 'vitA') (l.amount, l.unit, l.form),
];

/// Vitamin A (µg RAE) và phần tính vào giới hạn an toàn của một dòng.
({double? amount, double? limit}) _counted(double amount, LabelUnit unit, String form) {
  final c = SupplementIngredientHelper.convertLine(
    testPack,
    nutrientId: 'vitA',
    form: form,
    amount: amount,
    unit: unit,
    isCompound: false,
  );
  return (amount: c.amounts['vitA'], limit: (c.ulAmounts ?? c.amounts)['retinol']);
}

DsldFact _fact(String ingredient, String amount, String unit, {String form = ''}) => DsldFact(
  ingredient: ingredient,
  category: 'vitamin',
  amount: amount,
  unit: unit,
  dvGroup: 'Adults and children 4 or more years of age',
  form: form,
);

/// Các dòng vitamin A của nhãn thư viện: (lượng, đơn vị, dạng, chữ dạng trên nhãn).
List<(double?, LabelUnit?, String, String?)> _mapped(List<DsldFact> facts) => [
  for (final l in DsldIngredientMapper.mapProduct(
    DsldProductDetail(
      dsldId: 1,
      barcode: '',
      productName: 'Thử',
      brandName: '',
      servingSize: '1 Softgel(s)',
      supplementForm: 'Softgel',
      suggestedUse: '',
      otherIngredients: '',
      facts: facts,
    ),
    testPack,
  ).ingredients)
    if (l.nutrientId == 'vitA') (l.labelAmount, l.labelUnit, l.form, l.labelForm),
];

void main() {
  group('hàng mang tên beta-caroten, ghi theo khối lượng', () {
    for (final (row, amount, unit, name) in [
      ('Beta-Carotene 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Beta Carotene 2.4 mg', 2.4, LabelUnit.mg, 'Beta Carotene'),
      ('Beta-carotene 600 mcg', 600.0, LabelUnit.ug, 'Beta-carotene'), // 329712
      ('Beta-Carotene 600 mcg *', 600.0, LabelUnit.ug, 'Beta-Carotene'),
      ('Beta-Carotene 600 mcg 0%', 600.0, LabelUnit.ug, 'Beta-Carotene'),
      ('Beta-Carotene 0.006 g', 0.006, LabelUnit.g, 'Beta-Carotene'),
      ('Beta-Carotene 6 mg 333%', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      ('125% Beta-Carotene 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Natural Beta-Carotene 15 mg', 15.0, LabelUnit.mg, 'Natural Beta-Carotene'),
      ('trans-Beta-Carotene 15 mg', 15.0, LabelUnit.mg, 'trans-Beta-Carotene'), // 217295
      ('cis- and trans-Beta-Carotene 15 mg', 15.0, LabelUnit.mg, 'cis- and trans-Beta-Carotene'), // 217249
      ('Beta-Carotene (from Dunaliella salina) 15 mg', 15.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Beta-Carotene from D. salina 15 mg', 15.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Beta-Carotene (natural source) 15 mg', 15.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Beta-Carotene (provitamin A) 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Beta-Carotene (Vitamin A) 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      ('Provitamin A (beta-carotene) 6 mg', 6.0, LabelUnit.mg, 'beta-carotene'),
      ('Pro-Vitamin A (as Beta Carotene) 900 mcg', 900.0, LabelUnit.ug, 'Beta Carotene'),
      // Tên trên nhãn tiếng Việt.
      ('Beta-caroten 3 mg', 3.0, LabelUnit.mg, 'Beta-caroten'),
      ('Beta caroten 3mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('Betacaroten 3 mg', 3.0, LabelUnit.mg, 'Betacaroten'),
      ('Beta-caroten tự nhiên 6 mg', 6.0, LabelUnit.mg, 'Beta-caroten'),
      ('Tiền vitamin A (beta-caroten) 6 mg', 6.0, LabelUnit.mg, 'beta-caroten'),
      ('Tiền chất vitamin A (beta caroten) 6 mg', 6.0, LabelUnit.mg, 'beta caroten'),
      // Chữ dẫn, dấu đầu dòng trước tên.
      ('Thành phần: Beta caroten 3mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('Thành phần (1 viên): Beta caroten 3 mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('Thành phần trong 1 viên: Beta caroten 3mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('Mỗi viên chứa: Beta caroten 600 mcg', 600.0, LabelUnit.ug, 'Beta caroten'),
      ('Mỗi viên nang mềm chứa Beta caroten 3 mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('Each softgel contains Beta Carotene 15 mg', 15.0, LabelUnit.mg, 'Beta Carotene'),
      ('Active ingredients: Beta-Carotene 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      ('• Beta caroten 3mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('1. Beta caroten 3 mg', 3.0, LabelUnit.mg, 'Beta caroten'),
      ('Beta Carotene (Vitamin A Precursor) 15 mg', 15.0, LabelUnit.mg, 'Beta Carotene'),
      ('Beta-Carotene (precursor to vitamin A) 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotene'),
      // Chữ Hy Lạp, và chữ B thay cho nó.
      ('β-Carotene 6 mg', 6.0, LabelUnit.mg, 'β-Carotene'),
      ('ß-caroten 6 mg', 6.0, LabelUnit.mg, 'ß-caroten'),
      ('B-Carotene 6 mg', 6.0, LabelUnit.mg, 'B-Carotene'),
      // OCR đọc sai một, hai chữ.
      ('Beta-Carotone 6 mg', 6.0, LabelUnit.mg, 'Beta-Carotone'),
      ('Bela-Carolene 6 mg', 6.0, LabelUnit.mg, 'Bela-Carolene'),
    ]) {
      test(row, () {
        final line = SupplementLabelParser.parseLines([row]).single;
        expect(
          (line.nutrientId, line.amount, line.unit, line.form, line.labelForm),
          ('vitA', amount, unit, _mass, name),
        );
      });
    }

    test('tên ở hàng trên, lượng ở hàng dưới', () {
      final line = SupplementLabelParser.parseLines(['Beta-Carotene', '6 mg']).single;
      expect((line.nutrientId, line.amount, line.unit, line.form), ('vitA', 6.0, LabelUnit.mg, _mass));
    });

    test('hai cột ghép một hàng', () {
      expect(_vitA(['Lutein 10 mg Beta-Carotene 3 mg']), [(3.0, LabelUnit.mg, _mass)]);
      expect(_vitA(['Beta-Carotene 3 mg Vitamin C 60 mg 67%']), [(3.0, LabelUnit.mg, _mass)]);
    });

    test('nhãn ghi kèm lượng vitamin A trong ngoặc: một dòng, giữ khối lượng', () {
      for (final row in [
        'Beta caroten 3mg (tương đương 5000 IU vitamin A)',
        'Beta-Carotene 3 mg (5000 IU Vitamin A)',
        'Beta-Carotene (5000 IU Vitamin A) 3 mg',
        'Beta-Carotene 3 mg (Vitamin A 1500 mcg RAE)',
        'Beta-Carotene 3 mg (1500 mcg RAE)',
        'Beta-Carotene 3 mg (equivalent to 5,000 IU of Vitamin A activity)',
        'Beta-Carotene 3 mg [providing 5,000 IU vitamin A]',
      ]) {
        expect(_vitA([row]), [(3.0, LabelUnit.mg, _mass)], reason: row);
      }
      expect(_vitA(['Beta-Carotene 3 mg', '(5000 IU Vitamin A)']), [(3.0, LabelUnit.mg, _mass)]);
    });

    test('đổi sang vitamin A theo hệ số của FDA, không tính vào giới hạn', () {
      // 3 mg và 5.000 IU là một lượng (15600, 13752: nhãn ghi cả hai).
      expect(_counted(3, LabelUnit.mg, _mass), (amount: 1500.0, limit: null));
      expect(_counted(5000, LabelUnit.iu, _beta), (amount: 1500.0, limit: null));
      expect(_counted(600, LabelUnit.ug, _mass), (amount: 300.0, limit: null));
    });
  });

  group('con số là lượng vitamin A: giữ như nhãn', () {
    test('ghi IU, µg RAE, µg RE, hay có số % (chỉ vitamin A mới có)', () {
      for (final (row, amount, unit) in [
        ('Beta-Carotene 25000 IU', 25000.0, LabelUnit.iu),
        ('Beta-Carotene 25,000 IU (15 mg)', 25000.0, LabelUnit.iu),
        ('Beta-Carotene 900 mcg RAE', 900.0, LabelUnit.ugRae),
        ('Beta-Carotene (as Vitamin A) 900 mcg RAE 100%', 900.0, LabelUnit.ugRae),
        ('Beta-Carotene 240 mcg RE', 240.0, LabelUnit.ug),
        ('Beta-Carotene 900 mcg PAE', 900.0, LabelUnit.ug),
        ('Beta-Carotene 900 mcg 100%', 900.0, LabelUnit.ug),
        ('Beta-Carotene (Vitamin A) 900 mcg', 900.0, LabelUnit.ug),
        ('Beta-Carotene (as Vitamin A) 900 mcg', 900.0, LabelUnit.ug),
      ]) {
        expect(_vitA([row]), [(amount, unit, _beta)], reason: row);
      }
    });

    test('tên dòng là vitamin A, beta-caroten chỉ là dạng', () {
      for (final rows in [
        ['Vitamin A (as beta-carotene) 900 mcg'],
        ['Vitamin A (beta-caroten) 900 mcg'],
        ['Vitamin A (β-carotene) 900 mcg'],
        ['Vitamin A Beta-Carotene 900 mcg'],
        ['Vitamin A: Beta-Carotene 900 mcg'],
        ['Thành phần: Vitamin A (beta caroten) 900 mcg'],
        ['Mỗi viên chứa: Vitamin A: beta caroten 900 mcg'],
        ['Vitamin A', '(as beta-carotene) 900 mcg'],
        ['Vitamin A', 'as beta carotene 900 mcg'],
        ['Vitamin A', 'Beta Carotene 900 mcg'],
        ['Vitamin A (as', 'beta-carotene) 900 mcg 100%'],
      ]) {
        expect(_vitA(rows), [(900.0, LabelUnit.ug, _beta)], reason: rows.join(' / '));
      }
      expect(_vitA(['Vitamin A (as beta-carotene) 6 mg']), [(6.0, LabelUnit.mg, _beta)]);
      expect(_vitA(['from Beta Carotene 167 mcg']), [(167.0, LabelUnit.ug, _beta)]);
    });

    test('chữ dạng trên nhãn là tên in ở hàng', () {
      expect(SupplementLabelParser.parseLines(['Beta-Carotene 25000 IU']).single.labelForm, 'Beta-Carotene');
      expect(
        SupplementLabelParser.parseLines(['Vitamin A (as beta-carotene) 900 mcg']).single.labelForm,
        'beta-carotene',
      );
    });
  });

  test('hàng có cả retinol hay chữ lạ: chưa rõ dạng, tính cả vào giới hạn', () {
    for (final row in [
      'Beta-Carotene (with vitamin A palmitate) 6 mg',
      'Beta-Carotene and Retinyl Palmitate 6 mg',
      'Beta-Carotene (retinyl palmitote) 6 mg',
      'Beta-Carotene (5000 IU vitomin A odmitute) 6 mg',
    ]) {
      expect(_vitA([row]), [(6.0, LabelUnit.mg, _unknown)], reason: row);
    }
  });

  test('con số có thể là khối lượng nguyên liệu hay hỗn hợp: không đổi theo hệ số', () {
    for (final (row, amount) in [
      ('Beta-Carotene Powder 20 mg', 20.0),
      ('Beta-Carotene Complex 20 mg', 20.0),
      ('Beta-Carotene with Alpha-Carotene 15 mg', 15.0),
      ('Beta-Carotene 10% 20 mg', 20.0),
      ('Beta caroten 10% 20mg', 20.0),
    ]) {
      expect(_vitA([row]), [(amount, LabelUnit.mg, _beta)], reason: row);
    }
    // Số % đứng giữa tên và lượng: dòng cần kiểm.
    expect(SupplementLabelParser.parseLines(['Beta caroten 10% 20mg']).single.rowUncertain, isTrue);
  });

  test('chất khác có tên gần giống: giữ tên, không phải vitamin A', () {
    for (final (row, name) in [
      ('Beta Carotenoids 400 mcg', 'Beta Carotenoids'), // 81169
      ('Mixed Carotenoids 6 mg', 'Mixed Carotenoids'),
      ('Alpha-Carotene 1.24 mg', 'Alpha-Carotene'),
      ('Zeta-Carotene 45 mcg', 'Zeta-Carotene'),
      ('Beta Zea Carotene 1.1 mcg', 'Beta Zea Carotene'), // 80495
      ('Beta- and Alpha-Carotene 15 mg', 'Beta- and Alpha-Carotene'),
      ('Betatene 3000 mcg', 'Betatene'), // 283177
      ('Carotene 5.3 mg', 'Carotene'), // 222992
      ('Beta-Alanine 3.2 g', 'Beta-Alanine'),
      ('Beta-Glucan 100 mg', 'Beta-Glucan'),
      ('Beta Vulgaris 100 mg', 'Beta Vulgaris'),
    ]) {
      final line = SupplementLabelParser.parseLines([row]).single;
      expect((line.nutrientId, line.freeName), (null, name));
    }
  });

  group('dòng beta-caroten cạnh dòng vitamin A', () {
    test('µg nằm trong tổng vitamin A của dòng khác: là phần của tổng, không đổi', () {
      // 273145
      expect(_vitA(['Vitamin A 1500 mcg 167%', 'Beta-Carotene 900 mcg', 'Vitamin A Palmitate 600 mcg']), [
        (1500.0, LabelUnit.ug, _unknown),
        (900.0, LabelUnit.ug, _beta),
        (600.0, LabelUnit.ug, _unknown),
      ]);
      // 313913: tổng ghi mg.
      expect(_vitA(['Vitamin A 1.5 mg', 'Beta-Carotene 900 mcg']).last, (900.0, LabelUnit.ug, _beta));
      expect(_vitA(['Vitamin A (as beta-carotene) 900 mcg RAE 100%', 'Beta-Carotene 900 mcg']).last.$3, _beta);
    });

    test('lớn hơn dòng vitamin A, hay dòng đó ghi IU hoặc chỉ là retinol: khối lượng beta-caroten', () {
      for (final (rows, ug) in [
        (['Vitamin A (as retinyl acetate) 900 mcg RAE 100%', 'Beta-Carotene 4200 mcg'], 4200.0), // 331346
        (['Vitamin A 900 mcg RAE 100%', 'Beta-Carotene 1800 mcg'], 1800.0),
        (['Vitamin A 2500 IU 50%', 'Beta-Carotene 380 mcg'], 380.0), // 54968
        (['Vitamin A 25000 IU 500%', 'Beta-Carotene 15000 mcg'], 15000.0), // 37238
        (['Vitamin A (as retinyl palmitate) 900 mcg RAE 100%', 'Beta-Carotene 600 mcg'], 600.0),
      ]) {
        expect(_vitA(rows).last, (ug, LabelUnit.ug, _mass), reason: rows.join(' / '));
      }
    });

    test('ghi mg thì luôn là khối lượng', () {
      expect(_vitA(['Vitamin A 9 mg', 'Beta-Carotene 6 mg']).last, (6.0, LabelUnit.mg, _mass));
    });
  });

  group('thư viện nhãn DSLD: như nhãn đọc từ ảnh', () {
    test('ghi khối lượng', () {
      expect(_mapped([_fact('Beta-Carotene', '15', 'mg')]), [(15.0, LabelUnit.mg, _mass, 'Beta-Carotene')]);
      expect(_mapped([_fact('Beta-Carotene', '2858', 'mcg', form: 'Dunaliella salina')]), [
        (2858.0, LabelUnit.ug, _mass, 'Beta-Carotene'), // 9385
      ]);
      expect(_mapped([_fact('Pro-Vitamin A', '6', 'mg', form: 'Beta-Carotene')]), [
        (6.0, LabelUnit.mg, _mass, 'Beta-Carotene'),
      ]);
    });

    test('ghi IU, µg RAE: giữ như cũ', () {
      expect(_mapped([_fact('Beta-Carotene', '25000', 'IU')]), [(25000.0, LabelUnit.iu, _beta, 'Beta-Carotene')]);
      expect(_mapped([_fact('Beta-Carotene', '900', 'mcg RAE')]), [(900.0, LabelUnit.ugRae, _beta, 'Beta-Carotene')]);
      expect(_mapped([_fact('Vitamin A', '7500', 'mcg RAE', form: 'Beta-Carotene')]), [
        (7500.0, LabelUnit.ugRae, _beta, 'Beta-Carotene'),
      ]);
    });

    test('phần của tổng vitamin A', () {
      // 273145
      expect(
        _mapped([
          _fact('Vitamin A', '1500', 'mcg'),
          _fact('Beta-Carotene', '900', 'mcg'),
          _fact('Vitamin A Palmitate', '600', 'mcg'),
        ])[1],
        (900.0, LabelUnit.ug, _beta, 'Beta-Carotene'),
      );
      // 331346
      expect(
        _mapped([_fact('Vitamin A', '900', 'mcg RAE', form: 'Retinyl Acetate'), _fact('Beta-Carotene', '4200', 'mcg')]),
        [(900.0, LabelUnit.ugRae, _retinol, 'Retinyl Acetate'), (4200.0, LabelUnit.ug, _mass, 'Beta-Carotene')],
      );
    });
  });
}
