// Tên khác, tên dạng và tên thương mại của vi chất phải được nhận, khi chụp nhãn cũng như khi quét mã vạch; không thì
// lượng của chất đó không so với mức khuyến nghị và giới hạn an toàn (đặc tả label-scan-inventory, mục B1.8;
// dsld-library, mục 5). Tên hàng, nhóm, dạng lấy từ NIH DSLD, giữ nguyên chính tả; số trong ghi chú là mã DSLD.
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';

import '../../helpers/pump_app.dart';

const _other = 'non-nutrient/non-botanical';

/// [nested]: hàng con, DSLD không ghi nhóm giá trị hằng ngày.
DsldFact _fact(
  String ingredient,
  String category,
  String amount,
  String unit, {
  String form = '',
  bool nested = false,
}) => DsldFact(
  ingredient: ingredient,
  category: category,
  amount: amount,
  unit: unit,
  dvGroup: nested ? '' : 'Adults and children 4 or more years of age',
  form: form,
);

List<EditableIngredient> _mapped(List<DsldFact> facts) => DsldIngredientMapper.mapProduct(
  DsldProductDetail(
    dsldId: 1,
    barcode: '',
    productName: 'Thử',
    brandName: '',
    servingSize: '1 Capsule(s)',
    supplementForm: 'Capsule',
    suggestedUse: '',
    otherIngredients: '',
    facts: facts,
  ),
  testPack,
).ingredients;

/// (chất hay tên, lượng) của từng dòng quét mã vạch.
List<(String?, double?)> _rows(List<DsldFact> facts) => [
  for (final l in _mapped(facts)) (l.nutrientId ?? l.freeName, l.labelAmount),
];

ParsedIngredientLine _photo(String row) => SupplementLabelParser.parseLines([row]).single;

/// (chất hay tên, lượng) của từng dòng đọc từ ảnh.
List<(String?, double?)> _photoRows(List<String> rows) => [
  for (final l in SupplementLabelParser.parseLines(rows)) (l.nutrientId ?? l.freeName, l.amount),
];

void main() {
  group('chụp nhãn', () {
    for (final (row, nutrient) in const [
      // Folate.
      ('Vitamin B9 400 mcg', 'folate'),
      ('Vitamin B-9 400 mcg', 'folate'),
      ('Folacin 400 mcg', 'folate'),
      ('Folinic Acid 400 mcg', 'folate'),
      ('Acid folinic 400 mcg', 'folate'),
      ('Calcium Folinate 400 mcg', 'folate'),
      ('Calci folinat 400 mcg', 'folate'),
      // Niacin.
      ('Nicotinic Acid 500 mg', 'niacin'),
      ('Acid nicotinic 20 mg', 'niacin'),
      ('Axit nicotinic 20 mg', 'niacin'),
      ('Vitamin PP 20 mg', 'niacin'),
      ('Vit. PP 20 mg', 'niacin'),
      // Vitamin B12.
      ('Coenzyme B12 1000 mcg', 'vitB12'),
      ('Co-Enzyme B-12 1000 mcg', 'vitB12'),
      ('Co Enzyme B12 1000 mcg', 'vitB12'),
      ('Methyl B12 40 mcg', 'vitB12'),
      ('Dibencozide 10 mg', 'vitB12'),
      ('Dibencozid 3 mg', 'vitB12'),
      // Vitamin K.
      ('Phytonadione 300 mcg', 'vitK'),
      ('Phytomenadion 45 mcg', 'vitK'),
      ('Phylloquinon 45 mcg', 'vitK'),
      ('Menaquinon-7 45 mcg', 'vitK'),
      // "Vit." viết tắt.
      ('Vit. C 60 mg', 'vitC'),
      ('Vit C 60 mg', 'vitC'),
      ('Vit.B6 2 mg', 'vitB6'),
      ('Vit B12 6 mcg', 'vitB12'),
      ('VitB1 5 mg', 'thiamin'),
      ('Vit. B-5 10 mg', 'pantothenic'),
      ('Vit. D3 1000 IU', 'vitD'),
      ('Vit. E 30 IU', 'vitE'),
      ('Vit. K 65 mcg', 'vitK'),
      // Chỉ có số hiệu.
      ('B1 10 mg', 'thiamin'),
      ('B-6 18 mg', 'vitB6'),
      ('B12 200 mcg', 'vitB12'),
      ('D3 1000 IU', 'vitD'),
      ('K2 (MK-7) 100 mcg', 'vitK'),
      // Tên khoáng, tên chất viết kiểu Việt.
      ('Magiê 100 mg', 'magnesium'),
      ('Ma-giê 100 mg', 'magnesium'),
      ('Ma giê 100 mg', 'magnesium'),
      ('Can xi 500 mg', 'calcium'),
      ('CAN XI 500 mg', 'calcium'),
      ('I-ốt 150 mcg', 'iodine'),
      ('I ốt 150 mcg', 'iodine'),
      ('Iot 150 mcg', 'iodine'),
      ('Phospho 100 mg', 'phosphorus'),
      ('Photpho 100 mg', 'phosphorus'),
      ('Phốt-pho 100 mg', 'phosphorus'),
      ('Cholin 100 mg', 'choline'),
      ('Molybden 45 mcg', 'molybdenum'),
      ('Natri molybdat 45 mcg', 'molybdenum'),
      ('Chrom 35 mcg', 'chromium'),
      ('Fluor 1 mg', 'fluoride'),
      ('Clorid 100 mg', 'chloride'),
      ('Calci pantothenat 10 mg', 'pantothenic'),
    ]) {
      test('"$row"', () => expect(_photo(row).nutrientId, nutrient));
    }

    for (final row in const [
      // Ảnh nhãn 299826: "Vitamin K" đọc sai. Vitamin H (biotin) chỉ nhận ở chữ gõ sẵn.
      'Vitamin H 90 mcg 75%',
      // NIH DSLD xếp "Vitamin B8" là inositol.
      'Vitamin B8 21 mg',
      'Coenzyme Q10 100 mg',
      'Co-Enzyme Q-10 20 mg',
      'Vita C-Complex 5 mg',
      'C 500 mg',
      'Phospholipid 100 mg',
      'Phospho-creatine 100 mg',
      'Iota Carrageenan 100 mg',
      'Phosphatidylserine 100 mg',
      'Chromatin 5 mg',
      'Flora Blend 100 mg',
      // Số hiệu vitamin B chỉ nhận khi lượng đứng ngay sau.
      'B-100 Complex Proprietary Blend 250 mg',
      'B-50 Complex 50 mg',
      // Chữ sau lượng là của hàng khác hay số % đọc sai ("85%").
      'Taurine 100 mg B5',
      'L-Glutamine 100 mg (folacin)',
    ]) {
      test('"$row" vẫn là chất khác', () {
        expect([
          for (final l in SupplementLabelParser.parseLines([row])) ?l.nutrientId,
        ], isEmpty);
      });
    }

    test('tên muối có chữ của chất khác giữ như cũ', () {
      expect(_photo('Copper Nicotinic Acid 2 mg').nutrientId, 'copper');
      expect(_photo('Calcium (as Calcium Folinate) 40 mg').nutrientId, 'calcium');
      expect(_photo('Canxi (từ canxi cacbonat) 500 mg').nutrientId, 'calcium');
      expect(_photo('Can xi cacbonat 1250 mg').isCompound, isTrue);
      expect(_photo('Phốt pho 100 mg').nutrientId, 'phosphorus');
    });

    test('tên vitamin đọc sai thì theo dạng ghi cạnh nó', () {
      // Ảnh nhãn 178320.
      final line = _photo('Vtamn b9 as cholecalciero 1000 IU');
      expect((line.nutrientId, line.amount), ('vitD', 1000));
    });

    test('mất số của lượng thì không lấy lượng của chất kế bên', () {
      // Ảnh nhãn 200387: "Vit. E 7mg", "Vit. D 0mcg" đọc mất số.
      expect(_photoRows(['Vit. E Zmg 50% Vit. B, 2mg 120%']), [('Vit. B,', 2)]);
      expect(_photoRows(['Vit. D Omcg 0% Potass. 10mg 0%']), [('Potass.', 10)]);
    });

    test('vitamin B9 ghi dạng axit folic thì lượng là của axit folic', () {
      for (final row in [
        'Vitamin B9 (as Folic Acid) 400 mcg',
        'Vitamin B9 (Acid folic) 400 mcg',
        'Vitamin B9 (Folic Acid) 400 mcg',
      ]) {
        final line = _photo(row);
        expect((line.nutrientId, line.form, line.rowUncertain), ('folicAcid', NutrientForm.folicAcid, false));
      }
      final methyl = _photo('Vitamin B9 (as L-5-MTHF) 680 mcg DFE');
      expect((methyl.nutrientId, methyl.form), ('folate', NutrientForm.naturalFolate));
      final dfe = _photo('Vitamin B9 680 mcg DFE (400 mcg Folic Acid)');
      expect((dfe.nutrientId, dfe.amount, dfe.folicAcidUg), ('folate', 680, 400));
    });

    test('hàng mang tên một dạng hiện tên đó ở chỗ dạng', () {
      expect(_photo('Nicotinic Acid 500 mg').labelForm, 'Nicotinic Acid');
      expect(_photo('Calcium Folinate 400 mcg').labelForm, 'Calcium Folinate');
      expect(_photo('Coenzyme B12 (as Dibencozide) 100 mcg').labelForm, 'Dibencozide');
      expect(_photo('Niacin (Vitamin PP) 20 mg').labelForm, isNull);
    });

    test('hàng mang tên một dạng dưới hàng của chính chất là phần của lượng kia, không cộng thêm', () {
      expect(_photoRows(['Niacin 100 mg 625%', 'Nicotinic Acid 15 mg']), [('niacin', 100), ('Nicotinic Acid', 15)]);
      expect(_photoRows(['Phytonadione 300 mcg', 'Vitamin K 310 mcg 258%']), [('Phytonadione', 300), ('vitK', 310)]);
      expect(_photoRows(['Folate 667 mcg DFE 167%', 'Calcium Folinate 400 mcg']), [
        ('folate', 667),
        ('Calcium Folinate', 400),
      ]);
      // Có số % riêng là lượng riêng (333090).
      expect(_photoRows(['Vitamin B12 (as Methylcobalamin) 120 mcg 5000%', 'Coenzyme B12 120 mcg 5000%']), [
        ('vitB12', 120),
        ('vitB12', 120),
      ]);
    });
  });

  group('quét mã vạch: tên khác', () {
    for (final (name, amount, unit, nutrient) in const [
      ('Vitamin B9 BioB9', '400', 'mcg', 'folate'),
      ('Folinic Acid', '4', 'mg', 'folate'), // 240310
      ('Folacin', '400', 'mcg', 'folate'),
      ('Vitamin H', '40', 'mcg', 'biotin'), // 28835
      ('Vit. C', '100', 'mg', 'vitC'), // 49816
      ('Vit. B1', '5', 'mg', 'thiamin'), // 67193
      ('B-6', '18', 'mg', 'vitB6'), // 176311
      ('Methyl B12', '40', 'mcg', 'vitB12'), // 223563
      ('Co Enzyme B12', '1000', 'mcg', 'vitB12'), // 299769
      ('Nicotinic Acid', '500', 'mg', 'niacin'), // 274660
    ]) {
      test('"$name" là $nutrient', () {
        final line = _mapped([_fact(name, 'vitamin', amount, unit)]).single;
        expect((line.nutrientId, line.labelAmount), (nutrient, double.parse(amount)));
        expect(line.compoundNameOnly, isFalse);
      });
    }

    test('vitamin B9 ghi dạng ở trường riêng thì tính như "Folate" cùng dạng', () {
      // 2312.
      final folic = _mapped([_fact('Vitamin B9', 'vitamin', '400', 'mcg', form: 'Folic Acid')]).single;
      expect((folic.nutrientId, folic.form, folic.labelForm), ('folate', NutrientForm.folicAcid, 'Folic Acid'));
      // 336312.
      final methyl = _mapped([_fact('Vitamin B9', 'vitamin', '680', 'mcg DFE', form: '5-Methyltetrahydrofolate')])
          .single;
      expect((methyl.nutrientId, methyl.form), ('folate', NutrientForm.naturalFolate));
      // 316681: hàng con axit folic là phần của tổng.
      final total = _mapped([
        _fact('Vitamin B9', 'vitamin', '600', 'mcg DFE', form: 'Folate'),
        _fact('Folic Acid', 'vitamin', '360', 'mcg', nested: true),
      ]).single;
      expect((total.nutrientId, total.labelAmount, total.folicAcidUg), ('folate', 600, 360));
    });

    test('tên trên nhãn hiện ở chỗ dạng khi khác tên của chất', () {
      String? shown(String name, String category, {String form = ''}) =>
          _mapped([_fact(name, category, '100', 'mcg', form: form)]).single.labelForm;
      expect(
        shown('Nicotinic Acid', 'vitamin', form: 'Inositol Hexanicotinate'),
        'Nicotinic Acid, Inositol Hexanicotinate',
      );
      expect(shown('Coenzyme B12', 'vitamin', form: 'Dibencozide'), 'Coenzyme B12, Dibencozide');
      expect(shown('Folinate', 'vitamin', form: 'Calcium Folinate'), 'Calcium Folinate'); // 80013
      expect(shown('Calcium Folinate', 'mineral'), 'Calcium Folinate');
      expect(shown('Vitamin H', 'vitamin', form: 'D-Biotin'), 'Vitamin H, D-Biotin'); // 261499
      // Chất khác đã hiện tên của nó, không lặp lại ở chỗ dạng (10275).
      expect(shown('Beta 1;3 Glucan', _other), isNull);
      expect(shown('Red Grape seeds; skin and stems', 'botanical', form: 'Vitis vinifera'), 'Vitis vinifera');
    });
  });

  group('quét mã vạch: hàng mang tên một dạng', () {
    test('dưới hàng của chính chất là phần của lượng kia, không cộng thêm', () {
      // 54542.
      expect(
        _rows([_fact('Niacin', 'vitamin', '100', 'mg'), _fact('Nicotinic Acid', 'vitamin', '15', 'mg', nested: true)]),
        [('niacin', 100), ('Nicotinic Acid', 15)],
      );
      // 45504: trước đây "Calcium Folinate" thành canxi.
      expect(
        _rows([
          _fact('Folate', 'vitamin', '500', 'mcg'),
          _fact('Calcium Folinate', 'mineral', '250', 'mcg', nested: true),
        ]),
        [('folate', 500), ('Calcium Folinate', 250)],
      );
      // 273623: DSLD xếp hàng con vào nhóm khác.
      expect(
        _rows([
          _fact('Folate', 'vitamin', '667', 'mcg DFE'),
          _fact('Folinic Acid', _other, '400', 'mcg', form: 'Calcium Folinate', nested: true),
        ]),
        [('folate', 667), ('Folinic Acid', 400)],
      );
      // 205404.
      expect(
        _rows([
          _fact('Phytonadione', 'vitamin', '300', 'mcg', nested: true),
          _fact('Vitamin K', 'vitamin', '310', 'mcg'),
        ]),
        [('Phytonadione', 300), ('vitK', 310)],
      );
      // 26330: hàng con ghi nguồn.
      expect(
        _rows([
          _fact('Vitamin B12', 'vitamin', '860', 'mcg'),
          _fact('from 1 mg dibencozide [Coenzymated(TM)]', 'vitamin', '1', 'mg', nested: true),
        ]),
        [('vitB12', 860), ('from 1 mg dibencozide [Coenzymated(TM)]', 1)],
      );
    });

    test('có nhóm giá trị hằng ngày riêng, hay nhãn không ghi tổng, thì tính', () {
      // 333090.
      expect(
        _rows([
          _fact('Vitamin B12', 'vitamin', '120', 'mcg', form: 'Methylcobalamin'),
          _fact('Coenzyme B12', 'vitamin', '120', 'mcg', form: "5'-Deoxyadenosylcobalamin"),
        ]),
        [('vitB12', 120), ('vitB12', 120)],
      );
      // 256591.
      expect(
        _rows([
          _fact('Nicotinamide', 'vitamin', '50', 'mg', nested: true),
          _fact('Nicotinic Acid', 'vitamin', '10', 'mg', nested: true),
        ]),
        [('niacin', 50), ('niacin', 10)],
      );
      // 332663: "Calcium Folinate" là muối của axit folinic ở hàng trên.
      expect(
        _rows([
          _fact('Folinic Acid', 'vitamin', '0.6', 'mg', nested: true),
          _fact('Calcium Folinate', 'mineral', '0.648', 'mg', nested: true),
        ]),
        [('folate', 0.6), ('Calcium Folinate', 0.648)],
      );
      // 332473.
      expect(_rows([_fact('Calcium Folinate', 'mineral', '75', 'mcg', nested: true)]), [('folate', 75)]);
    });

    test('không ghi lượng thì bỏ, không thành dòng thiếu lượng', () {
      // 66632.
      expect(
        _rows([_fact('Vitamin K', 'vitamin', '80', 'mcg'), _fact('Phytonadione', 'vitamin', '', '', nested: true)]),
        [('vitK', 80)],
      );
    });
  });

  group('quét mã vạch: tên thương mại', () {
    for (final (name, category, amount, unit, form, nutrient, shown) in const [
      ('PureWay-C', 'vitamin', '250', 'mg', 'Lipid Metabolites, Vitamin C', 'vitC', 'PureWay-C, Lipid Metabolites'),
      ('Quali-C', 'vitamin', '36', 'mg', 'Acerola Cherry, Vitamin C', 'vitC', 'Quali-C, Acerola Cherry'),
      ('ChromeMate', 'mineral', '200', 'mcg', 'Chromium', 'chromium', 'ChromeMate'),
      ('Ferrochel', 'mineral', '27', 'mg', 'Iron', 'iron', 'Ferrochel'),
      ('OptiZinc', 'mineral', '30', 'mg', 'Zinc', 'zinc', 'OptiZinc'),
      ('Vitashine', 'vitamin', '25', 'mcg', 'Vitamin D3', 'vitD', 'Vitashine, Vitamin D3'),
      ('MenaQ7', 'vitamin', '100', 'mcg', 'Vitamin K2', 'vitK', 'MenaQ7, Vitamin K2'),
      ('ch-OSA', 'vitamin', '100', 'mg', 'Choline', 'choline', 'ch-OSA'),
      ('Coenzymated', 'vitamin', '50', 'mg', 'Vitamin B6', 'vitB6', 'Coenzymated'), // 296392
      (
        'MecobalActive',
        'vitamin',
        '1000',
        'mcg',
        'Methylcobalamin, Vitamin B12',
        'vitB12',
        'MecobalActive, Methylcobalamin',
      ),
      // Trường dạng chỉ ghi tên hợp chất.
      ('BenfoPure', 'vitamin', '150', 'mg', 'Benfotiamine', 'thiamin', 'BenfoPure, Benfotiamine'),
      ('C', 'vitamin', '60', 'mg', 'Calcium Ascorbate', 'vitC', 'Calcium Ascorbate'), // 200802
      (
        'Cocarboxylase',
        'vitamin',
        '16',
        'mg',
        'Thiamin (Vitamin B-1) Diphosphate',
        'thiamin',
        'Cocarboxylase, Thiamin (Vitamin B-1) Diphosphate',
      ), // 179248
    ]) {
      test('"$name" dạng "$form" là $nutrient', () {
        final line = _mapped([_fact(name, category, amount, unit, form: form)]).single;
        expect(
          (line.nutrientId, line.labelAmount, line.labelForm, line.compoundNameOnly),
          (nutrient, double.parse(amount), shown, false),
        );
      });
    }

    test('axit folic tính vào giới hạn an toàn', () {
      final line = _mapped([_fact('Folatine', 'vitamin', '100', 'mcg', form: 'Folic Acid')]).single; // 263564
      expect((line.nutrientId, line.form, line.labelForm), ('folicAcid', NutrientForm.folicAcid, 'Folatine'));
    });

    test('trường dạng là hợp chất khoáng thì số có thể là của cả hợp chất: cần kiểm', () {
      final line = _mapped([_fact('MOXiO3', 'mineral', '1035', 'mg', form: 'ozonated Magnesium Oxides')]).single;
      expect(
        (line.nutrientId, line.labelAmount, line.compoundNameOnly, line.labelForm),
        ('magnesium', 1035, true, 'MOXiO3, ozonated Magnesium Oxides'), // 175488
      );
    });

    for (final (name, category, amount, unit, form) in const [
      ('Cobalt', 'mineral', '22', 'mcg', 'Cyanocobalamin, Vitamin B12'), // 20374
      ('Cobalt', 'mineral', '45', 'mcg', 'Methylcobalamin'), // 261499
      ('Sulfur', 'mineral', '30', 'mg', 'Magnesium Sulfate'), // 337046
      ('Sulfate', 'mineral', '40', 'mg', 'Calcium Sulfate'), // 43920
      ('Silicon', 'mineral', '2', 'mg', 'Calcium Silicate'), // 216032
      ('Silicon', 'mineral', '5', 'mg', 'Choline-stabilized Orthosilicic Acid'), // 77056
      ('MCHC', 'mineral', '1000', 'mg', 'Calcium, Minerals, Phosphorus'), // 3075
      ('Magtein', 'mineral', '2', 'Gram(s)', 'Magnesium L-Threonate'), // 295760
      ('Vitamin B8', 'vitamin', '21', 'mg', 'Inositol'), // 272038
      ('PureWay-C', 'blend', '195', 'mg', 'Ascorbic Acid, Citrus Bioflavonoids'), // 292525
      ('Super CitriMax', _other, '720', 'mg', 'Calcium'),
    ]) {
      test('"$name" [$category] dạng "$form" không phải vi chất', () {
        expect([
          for (final l in _mapped([_fact(name, category, amount, unit, form: form)])) ?l.nutrientId,
        ], isEmpty);
      });
    }

    test('hàng không có nhóm giá trị hằng ngày thì để nguyên', () {
      final line = _mapped([
        _fact('ATA Mg', 'mineral', '750', 'mg', form: 'Magnesium Acetyl Taurinate', nested: true), // 328306
      ]).single;
      expect((line.nutrientId, line.freeName, line.labelForm), (null, 'ATA Mg', 'Magnesium Acetyl Taurinate'));
    });

    test('là nguồn của hàng khác trên cùng nhãn thì không cộng thêm', () {
      // 322780: 1.111 mg nguyên liệu cho 1.000 mg vitamin C.
      expect(
        _rows([
          _fact('Vitamin C', 'vitamin', '1000', 'mg', form: 'Pureway-C'),
          _fact('PureWay-C', 'vitamin', '1111', 'mg', form: 'Lipid Metabolites, Vitamin C'),
        ]),
        [('vitC', 1000), ('PureWay-C', 1111)],
      );
      // 328910: kẽm và khối lượng kẽm carnosin.
      expect(
        _rows([
          _fact('PepZin GI', 'mineral', '2', 'mg', form: 'Zinc'),
          _fact('L-Leucine', 'amino acid', '30', 'mg'),
          _fact('PepZin GI', 'mineral', '10', 'mg', form: 'Zinc Carnosine'),
        ]),
        [('zinc', 2), ('L-Leucine', 30), ('PepZin GI', 10)],
      );
      // 332706: 2.000 mg hợp chất cho 144 mg magie, ghi ở hàng con.
      expect(
        _rows([
          _fact('Magtein', 'mineral', '2000', 'mg', form: 'Magnesium L-Threonate'),
          _fact('Magnesium', 'mineral', '144', 'mg', nested: true),
        ]),
        [('Magtein', 2000), ('magnesium', 144)],
      );
    });

    test('là lượng riêng bên cạnh hàng của cùng chất thì tính cả hai', () {
      // 320976: hai dạng vitamin B12, mỗi hàng một số %.
      expect(
        _rows([
          _fact('MecobalActive', 'vitamin', '1000', 'mcg', form: 'Methylcobalamin, Vitamin B12'),
          _fact('Vitamin B12', 'vitamin', '1000', 'mcg', form: 'Adenosylcobalamin'),
        ]),
        [('vitB12', 1000), ('vitB12', 1000)],
      );
    });

    test('tên lặp lại: thư viện gán dạng của hàng đầu cho các hàng liền sau, nên chỉ tin hàng đầu', () {
      // 316402: hàng 200 µg là selen, thư viện ghi "Zinc".
      expect(
        _rows([
          _fact('Albion', 'mineral', '15', 'mg', form: 'Zinc'),
          _fact('Albion', 'mineral', '200', 'mcg', form: 'Zinc'),
          _fact('Copper', 'mineral', '1', 'mg', form: 'Copper Bisglycinate'),
          _fact('Albion', 'mineral', '2', 'mg', form: 'Manganese'),
        ]),
        [('zinc', 15), ('Albion', 200), ('copper', 1), ('manganese', 2)],
      );
    });
  });
}

extension on ParsedIngredientLine {
  bool get isCompound => compoundKind != CompoundKind.elemental;
}
