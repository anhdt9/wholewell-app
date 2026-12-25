// Mức khuyến nghị và giới hạn của vitamin E chỉ tính alpha-tocopherol (NASEM 2000): hàng mang tên tocopherol khác hay hỗn
// hợp tocopherol là thành phần khác, vẫn hiện nhưng không cộng vào vitamin E (đặc tả label-scan-inventory, mục B1.8;
// kiểm toán dinh dưỡng 24/12/2026, D04). Chữ nhãn lấy từ nhãn NIH DSLD, giữ nguyên lỗi OCR; số trong ghi chú là mã DSLD.
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/label_ocr/label_second_read.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';

import '../../helpers/pump_app.dart';

/// (chất hay tên tự do, lượng, đơn vị) của từng dòng đọc từ [rows].
List<(String?, double?, LabelUnit?)> _lines(List<String> rows) => [
  for (final l in SupplementLabelParser.parseLines(rows)) (l.nutrientId ?? l.freeName, l.amount, l.unit),
];

DsldFact _fact(String ingredient, String amount, String unit, {String form = '', String category = 'vitamin'}) =>
    DsldFact(
      ingredient: ingredient,
      category: category,
      amount: amount,
      unit: unit,
      dvGroup: 'Adults and children 4 or more years of age',
      form: form,
    );

List<EditableIngredient> _mapped(List<DsldFact> facts) => DsldIngredientMapper.mapProduct(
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
).ingredients;

/// Tổng vitamin E của một khẩu phần: phần so mức khuyến nghị và phần so giới hạn an toàn.
({double amount, double limit}) _vitaminE(Iterable<EditableIngredient> lines) {
  var amount = 0.0;
  var limit = 0.0;
  for (final l in lines) {
    final c = SupplementIngredientHelper.convertLine(
      testPack,
      nutrientId: l.nutrientId,
      form: l.form,
      amount: l.labelAmount!,
      unit: l.labelUnit!,
      isCompound: l.isCompound,
    );
    amount += c.amounts['vitE'] ?? 0;
    limit += (c.ulAmounts ?? c.amounts)['vitE'] ?? 0;
  }
  return (amount: amount, limit: limit);
}

void main() {
  group('hàng mang tên tocopherol khác alpha: giữ tên và lượng, không phải vitamin E', () {
    for (final (row, name, amount, unit) in [
      ('Mixed Tocopherols 50 mg', 'Mixed Tocopherols', 50.0, LabelUnit.mg), // 272444
      ('Total mixed Tocopherols 475 mg', 'Total mixed Tocopherols', 475.0, LabelUnit.mg), // 311347
      ('- d-delta-tocopherol 7 mg', '- d-delta-tocopherol', 7.0, LabelUnit.mg), // 311347
      ('d-gamma-tocopherol 17 mg', 'd-gamma-tocopherol', 17.0, LabelUnit.mg), // 311347
      ('Mixed Tocopherol Concentrate 16 mg', 'Mixed Tocopherol Concentrate', 16.0, LabelUnit.mg), // 230744
      ('Delta-Tocopherol 1.960 mcg', 'Delta-Tocopherol', 1960.0, LabelUnit.ug), // 230744
      ('Other tocopherols 67 mg', 'Other tocopherols', 67.0, LabelUnit.mg), // 240573
      ('Mixed Tocotrienol/Tocopherol 20 mg', 'Mixed Tocotrienol/Tocopherol', 20.0, LabelUnit.mg), // 288044
      ('Tocopherols 30 mg', 'Tocopherols', 30.0, LabelUnit.mg), // 203588
      ('d-Beta and d-Delta Tocopherol 14 mg', 'd-Beta and d-Delta Tocopherol', 14.0, LabelUnit.mg), // 213806
      ('Gamma-Vitamin E Complex 67 mg', 'Gamma-Vitamin E Complex', 67.0, LabelUnit.mg), // 273495
      ('Tocopherol Blend 667 mg', 'Tocopherol Blend', 667.0, LabelUnit.mg), // 214329
      ('Hỗn hợp tocopherol 50 mg', 'Hỗn hợp tocopherol', 50.0, LabelUnit.mg),
      // OCR đọc sai một, hai chữ.
      ('Mixcd Tocopherois 50 mg', 'Mixcd Tocopherois', 50.0, LabelUnit.mg),
      ('Ganma-tocopherol 270 mg', 'Ganma-tocopherol', 270.0, LabelUnit.mg),
    ]) {
      test(row, () {
        final line = SupplementLabelParser.parseLines([row]).single;
        expect((line.nutrientId, line.freeName, line.amount, line.unit), (null, name, amount, unit));
        // Dạng trên nhãn không lặp lại chính tên dòng.
        expect(line.labelForm, isNull);
      });
    }

    test('phần ngoặc liệt kê các tocopherol của hỗn hợp', () {
      final line = SupplementLabelParser.parseLines(['Mixed Tocopherols (d-alpha, d-beta, d-delta, d-gamma) 60 mg'])
          .single;
      expect((line.nutrientId, line.amount), (null, 60.0));
    });
  });

  group('vẫn là vitamin E', () {
    test('tên dòng là vitamin E, hỗn hợp chỉ là nguồn', () {
      for (final (row, amount) in [
        ('Vitamin E (as mixed tocopherols) 15 mg 100%', 15.0),
        ('Vitamin E (mixed tocopherols) 67 mg', 67.0),
        ('Vitamin E mixed tocopherol complex 67 mg', 67.0), // 206219
        ('Vitamin E (as d-alpha tocopherol with mixed tocopherols) 268 mg', 268.0),
        ('Vitamin E 268 mg (as mixed tocopherols)', 268.0),
        ('Mixed Tocopherols (natural vitamin E) 60 mg', 60.0),
        // Tên đọc hỏng, còn phần nguồn.
        ('Vtanin E (as mixed tocopherols) 30 mg', 30.0),
        ('amin E (as mixed tocopherols) 15 mg', 15.0),
        ('Vitamn as mixed tocopherols 15 mg', 15.0),
        ('mixed tocopherols) 15 mg', 15.0),
      ]) {
        expect(_lines([row]), [('vitE', amount, LabelUnit.mg)], reason: row);
      }
    });

    test('có alpha-tocopherol, hay không nói loại tocopherol: tính như trước', () {
      for (final (row, amount) in [
        ('d-alpha-tocopherol 269 mg', 269.0), // 2528
        ('- dl-alpha-tocopherol 450 mg', 450.0), // 311347
        ('d-aipha tocopherol 20 mg', 20.0),
        ('d-a-tocopherol with mixed tocopherols 20 mg', 20.0),
        ('d-α-tocopherol with mixed tocopherols 20 mg', 20.0),
        ('Alpha and gamma tocopherols 20 mg', 20.0),
        ('Tocopherols (as d-alpha tocopherol) 20 mg', 20.0),
        ('Tocopheryl Acetate 10 mg', 10.0),
        ('Tocopherol 7.5 mg', 7.5), // 298212
      ]) {
        expect(_lines([row]), [('vitE', amount, LabelUnit.mg)], reason: row);
      }
    });

    test('lượng ghi IU, đơn vị hoạt tính của vitamin E: dạng chưa rõ, tính thận trọng', () {
      final line = SupplementLabelParser.parseLines(['Mixed Tocopherols 100 IU']).single; // 258538
      expect((line.nutrientId, line.amount, line.unit), ('vitE', 100.0, LabelUnit.iu));
      expect(line.form, NutrientForm.unknown);
    });

    test('có số % giá trị hằng ngày cạnh lượng: chỉ vitamin E mới có số đó', () {
      expect(_lines(['Mixed Tocopherols 15 mg 100%']), [('vitE', 15.0, LabelUnit.mg)]);
      // Không có số %: dấu chú thích của chất chưa có giá trị hằng ngày.
      expect(_lines(['Mixed Tocopherols 15 mg *']), [('Mixed Tocopherols', 15.0, LabelUnit.mg)]);
      expect(_lines(['Mixed Tocopherols 15 mg 0%']), [('Mixed Tocopherols', 15.0, LabelUnit.mg)]);
    });
  });

  group('nhiều hàng', () {
    test('phần nguồn của vitamin E tràn xuống hàng có lượng', () {
      for (final rows in [
        ['Vitamin E (as d-alpha tocopherol and', 'mixed tocopherols) 15 mg 100%'],
        ['Vitamin E (as d-alpha tocopherol and', 'mixed tocopherols 15 mg'],
        ['Vitamin E (as d-alpha tocopherol,', 'mixed tocopherols) 15 mg'],
        ['Vitamin E', '(as mixed tocopherols) 15 mg'],
        ['Vitamin E', 'as mixed tocopherols 15 mg'],
        ['Vitamin E', 'Mixed Tocopherols', '15 mg 100%'],
        ['Vitamin E as d-alpha tocopherol, mixed tocopherols 15 mg'],
      ]) {
        expect(_lines(rows), [('vitE', 15.0, LabelUnit.mg)], reason: rows.join(' / '));
      }
    });

    test('dạng in ở hàng dưới vẫn là dạng của vitamin E', () {
      final line = SupplementLabelParser.parseLines(['Vitamin E 15 mg 100%', '(as mixed tocopherols)']).single;
      expect((line.nutrientId, line.labelForm), ('vitE', 'mixed tocopherols'));
    });

    test('dòng vitamin E rồi từng tocopherol khác: chỉ dòng đầu là vitamin E', () {
      expect(
        _lines([
          'Vitamin E (as d-alpha tocopherol) 268 mg 1787%', // 295674
          'Gamma-Tocopherol 270 mg *',
          'Delta-Tocopherol 98 mg *',
          'Beta-Tocopherol 6 mg *',
        ]),
        [
          ('vitE', 268.0, LabelUnit.mg),
          ('Gamma-Tocopherol', 270.0, LabelUnit.mg),
          ('Delta-Tocopherol', 98.0, LabelUnit.mg),
          ('Beta-Tocopherol', 6.0, LabelUnit.mg),
        ],
      );
    });

    test('hai cột ghép một hàng: chất bên cạnh giữ đúng lượng', () {
      expect(_lines(['Mixed Tocopherols 60 mg Selenium 55 mcg 100%']), [
        ('Mixed Tocopherols', 60.0, LabelUnit.mg),
        ('selenium', 55.0, LabelUnit.ug),
      ]);
      expect(_lines(['Mixed Tocopherols 60 mg Vitamin E 15 mg 100%']), [
        ('Mixed Tocopherols', 60.0, LabelUnit.mg),
        ('vitE', 15.0, LabelUnit.mg),
      ]);
    });

    test('tocopherol ở cột bên cạnh không phải nguồn của vitamin A', () {
      final a = SupplementLabelParser.parseLines([
        'Vitamin A (as beta-carotene) 900 mcg RAE 100% Mixed Tocopherols 15 mg',
      ]).firstWhere((l) => l.nutrientId == 'vitA');
      expect((a.amount, a.form), (900.0, NutrientForm.betaCarotene));
    });

    test('tên và lượng ở hai hàng: vào mục Chưa nhận ra kèm tên, như chất khác', () {
      final pkg = SupplementLabelParser.parsePackage(['Mixed Tocopherols', '60 mg']);
      expect(pkg.ingredients, isEmpty);
      expect(
        [for (final u in pkg.unrecognized) (u.name, u.amount, u.unit)],
        [('Mixed Tocopherols', 60.0, LabelUnit.mg)],
      );
    });

    test('đọc ảnh hai lần: lần hai không thêm hàng tocopherol khác vào vitamin E', () {
      const first = ['Vitamin C 60 mg 67%'];
      const second = ['Vitamin C 60 mg 67%', 'Vitamin E (as d-alpha tocopherol) 15 mg 100%', 'Mixed Tocopherols 60 mg'];
      final merged = LabelSecondRead.merge(first, const {}, second, const {});
      expect([for (final l in SupplementLabelParser.parseLines(merged.lines)) l.nutrientId], ['vitC', 'vitE']);
    });
  });

  group('thư viện nhãn DSLD', () {
    test('295674: vượt giới hạn nhầm vì cộng gamma, delta, beta; nay còn đúng 268 mg', () {
      final lines = _mapped([
        _fact('Vitamin E', '268', 'mg', form: 'D-Alpha-Tocopherol'),
        _fact('Gamma-Tocopherol', '270', 'mg'),
        _fact('Delta-Tocopherol', '98', 'mg'),
        _fact('Beta-Tocopherol', '6', 'mg'),
      ]);
      expect(
        [for (final l in lines) (l.nutrientId ?? l.freeName, l.labelAmount, l.labelUnit)],
        [
          ('vitE', 268.0, LabelUnit.mg),
          ('Gamma-Tocopherol', 270.0, LabelUnit.mg),
          ('Delta-Tocopherol', 98.0, LabelUnit.mg),
          ('Beta-Tocopherol', 6.0, LabelUnit.mg),
        ],
      );
      final e = _vitaminE(lines);
      expect(e.amount, 268);
      expect(e.limit, 268);
    });

    test('tên dạng của hỗn hợp giữ để xem', () {
      final line = _mapped([
        _fact('Mixed Tocopherols', '60', 'mg', form: 'D-Beta-Tocopherol, D-Delta-Tocopherol, D-Gamma-Tocopherol'),
      ]).single;
      expect((line.nutrientId, line.freeName), (null, 'Mixed Tocopherols'));
      expect(line.labelForm, 'D-Beta-Tocopherol, D-Delta-Tocopherol, D-Gamma-Tocopherol');
    });

    test('hỗn hợp ghi IU vẫn là vitamin E, tính giới hạn thận trọng', () {
      final line = _mapped([_fact('Mixed Tocopherols', '100', 'IU')]).single; // 258538
      expect((line.nutrientId, line.form, line.labelUnit), ('vitE', NutrientForm.unknown, LabelUnit.iu));
    });

    test('216928: xác nhận được ngay, không còn bị coi là hai dòng cùng chất', () {
      final vm = ConfirmIngredientsViewModel(
        settings: testApp().settingsRepository,
        pack: testPack,
        initialLines: _mapped([
          _fact('Vitamin E', '100', 'mg', form: 'D-Alpha-Tocopherol'),
          _fact('Mixed Tocopherols', '60', 'mg'),
        ]),
        fromDsld: true,
      );
      addTearDown(vm.dispose);
      vm.setAllConfirmed(true);
      expect(vm.allConfirmed, isTrue);
      expect(_vitaminE(vm.lines).limit, 100);
    });
  });
}
