// Dạng trên nhãn từ thư viện DSLD: quét mã vạch ra luôn chữ dạng (đặc tả label-reading-accuracy mục 3), và vitamin A, E,
// folate, canxi, sắt tính theo dạng đó như khi đọc ảnh nhãn (đặc tả dsld-library mục 5; kiểm toán 24/12/2026, D02). Đọc
// bản ghi thật trong thư viện đóng gói; số trong test là mã DSLD.
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import '../helpers/pump_app.dart';

DsldProductDetail _product(List<DsldFact> facts) => DsldProductDetail(
  dsldId: 1,
  barcode: '000000000000',
  productName: 'Thử',
  brandName: 'Hãng',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
  suggestedUse: '',
  otherIngredients: '',
  facts: facts,
);

DsldFact _fact(String ingredient, String amount, String unit, {String form = ''}) => DsldFact(
  ingredient: ingredient,
  category: 'vitamin',
  amount: amount,
  unit: unit,
  dvGroup: 'Adults and children 4 or more years of age',
  form: form,
);

/// Lượng engine tính từ một dòng, một khẩu phần: phần so mức khuyến nghị và phần so giới hạn an toàn.
({Map<String, double> amounts, Map<String, double> ul, bool uncertain}) _computed(EditableIngredient i) {
  final c = SupplementIngredientHelper.convertLine(
    testPack,
    nutrientId: i.nutrientId,
    form: i.form,
    amount: i.labelAmount!,
    unit: i.labelUnit!,
    isCompound: i.isCompound,
    folicAcidUg: i.folicAcidUg,
  );
  return (amounts: c.amounts, ul: {...c.amounts, ...?c.ulAmounts}, uncertain: c.uncertain);
}

/// Dòng duy nhất của sản phẩm có một dòng [ingredient].
EditableIngredient _single(String ingredient, String amount, String unit, String form) =>
    DsldIngredientMapper.mapProduct(
      _product([_fact(ingredient, amount, unit, form: form)]),
      testPack,
    ).ingredients.single;

void main() {
  late SqliteDsldLibraryRepository lib;
  late Directory dir;

  setUpAll(() async {
    final manifest = jsonDecode(File('assets/dsld_library_manifest.json').readAsStringSync()) as Map<String, Object?>;
    dir = Directory.systemTemp.createTempSync('ww_dsld_form_');
    final path = '${dir.path}/dsld.db';
    await File('assets/dsld_library.db.gz').openRead().transform(gzip.decoder).pipe(File(path).openWrite());
    lib = await SqliteDsldLibraryRepository.openVerifiedPath(
      path: path,
      expectedSha256: manifest['dbSha256']! as String,
    );
  });

  tearDownAll(() {
    lib.close();
    dir.deleteSync(recursive: true);
  });

  /// Dòng của chất [nutrientId] trong sản phẩm thật [dsldId].
  Future<EditableIngredient> row(int dsldId, String nutrientId) async {
    final detail = (await lib.getDetail(dsldId))!;
    return DsldIngredientMapper.mapProduct(detail, testPack).ingredients.firstWhere((i) => i.nutrientId == nutrientId);
  }

  test('mã 016500557647 (Citracal Maximum Plus): mỗi dòng có dạng của DSLD, lượng canxi giữ nguyên', () async {
    final detail = (await lib.findByBarcode('016500557647')).single;
    final m = DsldIngredientMapper.mapProduct(detail, testPack);
    final byId = {for (final i in m.ingredients) i.nutrientId: i};
    expect(byId['vitD']!.labelForm, 'Cholecalciferol');
    expect(byId['zinc']!.labelForm, 'Zinc Oxide');
    final calcium = byId['calcium']!;
    expect(calcium.labelForm, 'Calcium Citrate');
    // DSLD ghi lượng nguyên tố: biết dạng nhưng không nhân tỷ lệ hợp chất.
    expect((calcium.labelAmount, calcium.isCompound, calcium.form), (650.0, false, 'calcium_citrate'));
    expect(_computed(calcium).amounts, {'calcium': 650.0});
    expect(byId['sodium']!.labelForm, isNull);
  });

  test('dạng rỗng thì null; dài quá thì cắt theo độ dài tối đa của ô dạng', () {
    final long = List.filled(30, 'Ascorbyl Palmitate').join(', ');
    final m = DsldIngredientMapper.mapProduct(
      _product([_fact('Vitamin C', '90', 'mg', form: long), _fact('Vitamin B12', '6', 'mcg', form: '  ')]),
      testPack,
    );
    final c = m.ingredients.singleWhere((i) => i.nutrientId == 'vitC');
    expect(c.labelForm!.length, lessThanOrEqualTo(labelFormMaxLength));
    expect(long.startsWith(c.labelForm!), isTrue);
    expect(m.ingredients.singleWhere((i) => i.nutrientId == 'vitB12').labelForm, isNull);
  });

  group('tính theo dạng DSLD ghi (kiểm toán 24/12/2026, D02)', () {
    test('beta-caroten: không tính vào giới hạn vitamin A (202268)', () async {
      final a = await row(202268, 'vitA');
      expect((a.form, a.labelForm), (NutrientForm.betaCarotene, 'Beta-Carotene'));
      final c = _computed(a);
      expect(c.amounts, {'vitA': 7500.0});
      expect(c.ul.containsKey('retinol'), isFalse);
      expect(c.uncertain, isFalse);
    });

    test('retinyl palmitate: đã rõ dạng, vẫn tính cả vào giới hạn (42601)', () async {
      final a = await row(42601, 'vitA');
      expect((a.form, a.labelForm), (NutrientForm.retinol, 'Retinyl Palmitate'));
      expect(_computed(a).ul['retinol'], closeTo(750, 1e-9));
      expect(_computed(a).uncertain, isFalse);
    });

    test('axit folic ghi theo khối lượng: 1 µg = 1,7 µg DFE (72967)', () async {
      final f = await row(72967, 'folate');
      expect(f.form, NutrientForm.folicAcid);
      expect(_computed(f).amounts['folate'], closeTo(680, 1e-9));
      expect(_computed(f).amounts['folicAcid'], closeTo(400, 1e-9));
    });

    test('vitamin E tự nhiên ghi theo mg: giữ nguyên lượng, không nhân đôi khi so giới hạn (201672)', () async {
      final e = await row(201672, 'vitE');
      expect(e.form, NutrientForm.natural2r);
      expect(_computed(e).amounts, {'vitE': 268.0});
      expect(_computed(e).ul, {'vitE': 268.0});
      // 670 mg (1000 IU) trước đây thành 1.353 mg, báo vượt 1.000 mg nhầm.
      expect(_computed(await row(314906, 'vitE')).ul, {'vitE': 670.0});
    });

    test('canxi carbonat: lượng nguyên tố giữ nguyên, có lời nhắc uống cùng bữa ăn (925)', () async {
      final ca = await row(925, 'calcium');
      expect((ca.form, ca.isCompound), ('calcium_carbonate', false));
      expect(_computed(ca).amounts, {'calcium': 1200.0});
      final notices = evaluateScheduleRules(testPack, const MealTimes(breakfast: 420), [
        ScheduledDoseInput(
          scheduleId: 1,
          productId: 1,
          timeOfDay: 900,
          nutrients: [ScheduledNutrient(nutrientId: 'calcium', form: ca.form, amount: 1200)],
        ),
      ]);
      expect(notices.map((n) => n.ruleId), contains('ca_carbonate_with_meal'));
    });

    test('nhãn chỉ ghi một phần là beta-caroten: giữ số %, chưa rõ dạng, tính cả vào giới hạn', () async {
      for (final (id, form, retinol) in [
        (5128, '60% Beta-Carotene', 7500.0), // 25.000 IU, "as 60% Beta-Carotene"
        (8776, '71% Beta-Carotene', 2100.0),
        (251312, '29% Beta-Carotene', 1050.0), // Centrum Men, số % ở trường riêng
        (257223, '29% Beta-Carotene', 15.0),
        (65870, '30% Beta-Carotene', 1500.0), // "1,500 IU as 30% Beta Carotene"
        (65342, '95% Beta-Carotene, Mixed Carotenoids', 600.0),
      ]) {
        final a = await row(id, 'vitA');
        expect((a.labelForm, a.form), (form, NutrientForm.unknown), reason: '$id');
        expect(_computed(a).ul['retinol'], closeTo(retinol, 1e-6), reason: '$id');
        expect(_computed(a).uncertain, isTrue, reason: '$id');
      }
    });

    test('nguồn retinol mà DSLD chỉ chép trong ghi chú: vẫn tính cả vào giới hạn', () async {
      for (final (id, form) in [
        (60463, 'Betatene natural Beta-Carotene, Vitamin A Acetate'),
        (216302, '90% Beta-Carotene, Retinyl Palmitate'),
        (1782, 'Vitamin A and Beta-Carotene'), // "Vitamin A (and Beta Carotene)"
      ]) {
        final a = await row(id, 'vitA');
        expect((a.labelForm, a.form), (form, NutrientForm.unknown), reason: '$id');
        expect(_computed(a).ul['retinol'], greaterThan(0), reason: '$id');
      }
    });

    test('nhãn ghi DL-Alpha mà tên dạng của DSLD ghi D-Alpha: theo nhãn, tính là dạng tổng hợp', () async {
      for (final id in [42601, 206290, 257989]) {
        final e = await row(id, 'vitE');
        expect((e.labelForm, e.form), ('DL-Alpha Tocopheryl Acetate', NutrientForm.synthetic2r), reason: '$id');
      }
    });

    test('sắt glycinat, Sumalate không mang tên dạng khác; có thêm fumarat thì vẫn là fumarat', () async {
      for (final (id, amount, labelForm, form) in [
        (216351, 10, 'Iron Glycinate', NutrientForm.unknown),
        (216819, 30, 'Ferrous Bis-Glycinate', NutrientForm.unknown),
        (279278, 18, 'Sumalate', NutrientForm.unknown),
        (305242, 9, 'Iron Aspartate, Iron Fumarate, Iron Glycinate', 'ferrous_fumarate'),
      ]) {
        final i = await row(id, 'iron');
        expect((i.labelAmount, i.labelForm, i.form, i.isCompound), (amount, labelForm, form, false), reason: '$id');
      }
    });

    test('tên dòng không phải tên chất: chưa rõ dạng như cũ', () {
      for (final (name, unit, form) in [
        ('Mixed Tocopherols', 'mg', 'D-Alpha-Tocopherol, D-Beta-Tocopherol, D-Delta-Tocopherol, D-Gamma-Tocopherol'),
        ('Quatrefolic', 'mcg', 'Folic Acid'),
        ('Calci-K', 'mg', 'Calcium Potassium Phosphate Citrate'),
      ]) {
        expect(_single(name, '400', unit, form).form, NutrientForm.unknown, reason: name);
      }
    });

    test('chữ dạng không đổi chất, lượng, đơn vị của dòng', () {
      for (final (name, amount, unit, form, want) in [
        ('Vitamin A', '7500', 'mcg', '25,000 IU Beta-Carotene', ('vitA', 7500.0, LabelUnit.ug, NutrientForm.unknown)),
        (
          'Calcium',
          '500',
          'mg',
          'Calcium Ascorbate (Vitamin C 100 mg), Calcium Carbonate',
          ('calcium', 500.0, LabelUnit.mg, 'calcium_carbonate'),
        ),
        ('Iron', '18', 'mg', 'Ferrous Fumarate', ('iron', 18.0, LabelUnit.mg, 'ferrous_fumarate')),
        (
          'Vitamin E',
          '30',
          'IU',
          'DL-Alpha-Tocopheryl Acetate',
          ('vitE', 30.0, LabelUnit.iu, NutrientForm.synthetic2r),
        ),
        // Ghi theo µg DFE thì phần axit folic tính từ DFE như cũ.
        ('Folate', '680', 'mcg DFE', 'Folic Acid', ('folate', 680.0, LabelUnit.ugDfe, NutrientForm.unknown)),
        ('Folate', '400', 'mcg', 'L-5-Methyltetrahydrofolate', ('folate', 400.0, LabelUnit.ug, NutrientForm.unknown)),
      ]) {
        final i = _single(name, amount, unit, form);
        expect((i.nutrientId, i.labelAmount, i.labelUnit, i.form), want, reason: '$name ($form)');
        expect(i.isCompound, isFalse, reason: '$name ($form)');
      }
    });

    test('mã vạch và ảnh nhãn cho cùng dạng với cùng chữ nhãn', () {
      for (final (name, amount, unit, form) in [
        ('Vitamin A', '7500', 'mcg RAE', 'Beta-Carotene'),
        ('Vitamin A', '3500', 'IU', '71% Beta-Carotene'),
        ('Vitamin A', '900', 'mcg RAE', 'Retinyl Palmitate'),
        ('Vitamin A', '1500', 'mcg RAE', 'Beta-Carotene, Retinyl Palmitate'),
        ('Vitamin E', '268', 'mg', 'D-Alpha-Tocopherol, Mixed Tocopherols'),
        ('Vitamin E', '30', 'IU', 'DL-Alpha-Tocopheryl Acetate'),
        ('Folate', '400', 'mcg', 'Folic Acid'),
        ('Calcium', '600', 'mg', 'Calcium Carbonate'),
        ('Iron', '27', 'mg', 'Ferrous Sulfate'),
      ]) {
        final fromLabel = SupplementLabelParser.parseLines(['$name (as $form) $amount $unit']).single;
        final fromBarcode = _single(name, amount, unit, form);
        expect(
          (fromBarcode.nutrientId, fromBarcode.form, fromBarcode.labelAmount, fromBarcode.labelUnit),
          (fromLabel.nutrientId, fromLabel.form, fromLabel.amount, fromLabel.unit),
          reason: '$name ($form)',
        );
      }
    });
  });
}
