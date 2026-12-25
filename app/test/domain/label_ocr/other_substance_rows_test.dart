// Chất khác có tên gần giống hay có chữ của một vi chất ("Sceletium" gần "selenium", "Nicotinamide Riboside") không được
// tính vào vi chất đó, khi chụp nhãn cũng như khi quét mã vạch (đặc tả label-scan-inventory, mục B1.8; dsld-library, mục
// 5). Tên hàng và nhóm lấy từ NIH DSLD, giữ nguyên chính tả; số trong ghi chú là mã DSLD.
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';

import '../../helpers/pump_app.dart';

const _other = 'non-nutrient/non-botanical';

/// [nested]: hàng con của hỗn hợp, DSLD không ghi nhóm giá trị hằng ngày.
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

/// Chất nhận ra từ hàng ảnh [row]; hàng phải đọc ra đúng một dòng.
String? _photo(String row) => SupplementLabelParser.parseLines([row]).single.nutrientId;

/// Tên chất khác có tên gần giống hay có chữ của một vi chất: (tên, nhóm của DSLD, lượng, đơn vị).
const _substances = <(String, String, String, String)>[
  // Khớp gần: cách tên vi chất một, hai chữ.
  ('Zembrin (Sceletium tortuosum) aerial parts extract', 'botanical', '25', 'mg'), // 63920, selen
  ('Elecampane root (Inula helenium) extract', 'botanical', '618', 'mg'), // 210088, selen
  ('Paradoxine Grains of Paradise', 'botanical', '100', 'mg'), // vitamin B6
  ('BioVin Grape Proanthocyanidin extract', 'botanical', '25', 'mg'), // 60544, biotin
  ('Quatreflora Biotic', 'bacteria', '500', 'mg'), // biotin
  ('Creatinol-O-Phosphate', _other, '500', 'mg'), // 35896, vitamin A
  ('Resvinol', 'botanical', '320', 'mg'), // vitamin A
  ('Diamine Oxidase', 'enzyme', '4.2', 'mg'), // 210817, thiamin
  ('Thinkamine', 'TBD', '10', 'mg'), // thiamin
  ('N-Methyl Tryamine HCL', _other, '50', 'mg'), // thiamin
  ('Sorbic Acid', _other, '100', 'mg'), // vitamin C
  ('Phosphoric Acid', _other, '50', 'mg'), // phốt pho
  ('certified organic Sweet Woodruff (Galium odoratum) dried herb liquid extract', 'botanical', '970', 'mg'), // canxi
  ('Lithothamnion calcreum', 'other', '25', 'mg'), // 5906, canxi
  ('Vincamine', _other, '20', 'mg'), // 300253, vitamin E
  ('Vitashine', 'fat', '10', 'mg'), // 183870, vitamin E
  // Khóa ngắn hay chung.
  ('DMAE Bitartrate', _other, '250', 'mg'), // 17656, choline
  ('Deanol Bitartrate', _other, '17', 'mg'), // 6504, choline
  ('Dimethylaminoethanol (DMAE) Bitartrate', _other, '50', 'mg'), // 206208, choline
  ('calcified Seaweed', 'other', '1000', 'mg'), // 228523, canxi
  ('Cactus Grandiflorus stem (Selenicereus sp.) extract', 'botanical', '632', 'mg'), // 203080, selen
  ('Kali Jeeri', 'botanical', '3', 'Gram(s)'), // 247723, kali
  ('Kali Miri fruit powder', 'botanical', '50', 'mg'), // 203904, kali
  // Không phải nguồn niacin (NIH ODS, tờ Niacin).
  ('Beta-Nicotinamide Mononucleotide', _other, '125', 'mg'), // 230848
  ('Nicotinamide Riboside Chloride', 'vitamin', '50', 'mg'), // 299752
  ('Nicotinamide Adenine Dinucleotide', _other, '5', 'mg'), // 263320
  // Không phải alpha-tocopherol.
  ('Total Non Alpha Tocopherol Forms', 'other', '400', 'mg'), // 173927
];

void main() {
  group('chụp nhãn', () {
    for (final (name, _, amount, unit) in _substances) {
      test('"$name" là chất khác', () {
        final line = SupplementLabelParser.parseLines(['$name $amount $unit']).single;
        expect(line.nutrientId, isNull);
        expect(line.freeName, isNotEmpty);
        expect(line.amount, double.parse(amount));
      });
    }

    test('chữ "vitamin" đi với từ khác không phải vitamin A, C', () {
      expect(_photo('Vitamin and Mineral Blend 366 mg'), isNull);
      expect(_photo('Vitamin Co-Factor Complex 3300 mcg'), isNull);
      expect(_photo('Vitamin A 900 mcg'), 'vitA');
      // Dấu chú thích OCR đọc thành chữ.
      expect(_photo('Vitamin CT 60 mg'), 'vitC');
      expect(_photo('Vitamin At 900 mcg'), 'vitA');
    });

    test('vi chất có nguồn hay dạng mang các tên trên vẫn là vi chất', () {
      expect(_photo('Niacin (as Nicotinamide Riboside) 20 mg'), 'niacin');
      expect(_photo('Vitamin B3 (Nicotinamide Riboside) 300 mg'), 'niacin');
      expect(_photo('Nicotinamide 500 mg'), 'niacin');
      expect(_photo('Choline Bitartrate 250 mg'), 'choline');
      expect(_photo('Cholin Bitartrate 12 mg'), 'choline');
      expect(_photo('(as bitartrate) 250 mg'), 'choline');
      expect(_photo('Calci carbonat 1250 mg'), 'calcium');
      expect(_photo('Calcicarbonat 1250 mg'), 'calcium');
      expect(_photo('Calci-K 667 mg'), 'calcium');
      expect(_photo('Selenomethionine 200 mcg'), 'selenium');
      expect(_photo('Selen 55 mcg'), 'selenium');
      expect(_photo('Kali clorid 99 mg'), 'potassium');
    });

    test('tên vi chất OCR đọc sai một, hai chữ vẫn nhận', () {
      expect(_photo('Caicium 500 mg'), 'calcium');
      expect(_photo('Calciurn 500 mg'), 'calcium');
      expect(_photo('Selenlum 55 mcg'), 'selenium');
      expect(_photo('Thiamlne 1.5 mg'), 'thiamin');
      expect(_photo('Pyrldoxine 2 mg'), 'vitB6');
      expect(_photo('Biotln 300 mcg'), 'biotin');
      expect(_photo('Phosphorous 100 mg'), 'phosphorus');
      expect(_photo('Ascorblc Acid 60 mg'), 'vitC');
      expect(_photo('Vilamin C 60 mg'), 'vitC');
      expect(_photo('Viłamin D3 25 mcg'), 'vitD');
      expect(_photo('VilaminC 60 mg'), 'vitC');
    });
  });

  group('quét mã vạch', () {
    for (final (name, category, amount, unit) in _substances) {
      test('"$name" là chất khác, giữ nguyên tên', () {
        final line = _mapped([_fact(name, category, amount, unit)]).single;
        expect((line.nutrientId, line.freeName, line.labelAmount), (null, name, double.parse(amount)));
      });
    }

    test('dấu chấm phẩy trong tên không tách thành hai chất', () {
      // 832: DSLD ghi "Chondroitin Sulfate; Sodium" cho natri chondroitin sulfat.
      final line = _mapped([_fact('Chondroitin Sulfate; Sodium', _other, '1200', 'mg')]).single;
      expect((line.nutrientId, line.freeName), (null, 'Chondroitin Sulfate; Sodium'));
      expect(_mapped([_fact('Ascorbic Acid; Powder', 'vitamin', '1000', 'mg')]).single.nutrientId, 'vitC');
    });

    test('khớp gần chỉ nhận khi DSLD xếp hàng vào vitamin hay khoáng', () {
      // Tên DSLD gõ sai.
      expect(_mapped([_fact('Phosphorous', 'mineral', '100', 'mg')]).single.nutrientId, 'phosphorus');
      expect(_mapped([_fact('Iodide', 'mineral', '150', 'mcg')]).single.nutrientId, 'iodine');
      expect(_mapped([_fact('Magnesuim', 'mineral', '50', 'mg')]).single.nutrientId, 'magnesium');
      expect(_mapped([_fact('Panthothenic Acid', 'vitamin', '10', 'mg')]).single.nutrientId, 'pantothenic');
      // Tên cây chưa có trong danh sách loại trừ.
      final plant = _mapped([_fact('Calcidium extract', 'botanical', '500', 'mg')]).single;
      expect((plant.nutrientId, plant.freeName), (null, 'Calcidium extract'));
    });

    test('tiêu đề hỗn hợp không phải một chất thì bỏ', () {
      expect(_mapped([_fact('Vitamin and Mineral Blend', 'blend', '366', 'mg')]), isEmpty); // 173825
      expect(_mapped([_fact('Vitamin Co-Factor Complex', 'blend', '3300', 'mcg')]), isEmpty); // 44328
      expect(_mapped([_fact('Pre- and Pro-Biotic Complex', 'blend', '233', 'mg')]), isEmpty); // 329308
    });

    test('tổng của hỗn hợp có tên một chất mà nhãn đã ghi riêng lượng của chất đó thì bỏ', () {
      // 82888: 2 g Velositol, trong đó crom 1.000 µg ghi ở hàng riêng.
      final chromium = _mapped([
        _fact('Velositol Amylopectin Chromium Complex', 'blend', '2', 'Gram(s)'),
        _fact('Chromium', 'mineral', '1000', 'mcg'),
      ]).single;
      expect((chromium.nutrientId, chromium.labelAmount, chromium.labelUnit), ('chromium', 1000, LabelUnit.ug));
      // Hỗn hợp chất xơ đứng trước dòng chất xơ của bảng.
      final fiber = _mapped([
        _fact('Prebiotic Fiber Blend', 'blend', '1250', 'mg'),
        _fact('Dietary Fiber', 'fiber', '3', 'Gram(s)'),
      ]).single;
      expect((fiber.nutrientId, fiber.labelAmount), ('fiber', 3));
      // 5753: hỗn hợp 16 g có Metafolin 400 µg ghi riêng.
      final folate = _mapped([
        _fact('NitroFolin-ATP(TM) with Metafolin(R)', 'blend', '16000', 'mg'),
        _fact('Metafolin(R)', 'vitamin', '400', 'mcg'),
      ]).single;
      expect((folate.nutrientId, folate.labelAmount), ('folate', 400));
    });

    test('hỗn hợp có tên một chất mà nhãn không ghi riêng lượng thì giữ, cần kiểm, hiện tên trên nhãn', () {
      final magnesium = _mapped([
        _fact('Motion Magnesium Blend', 'blend', '350', 'mg'), // 296550
        _fact('Magnesium Malate', 'mineral', '', '', nested: true),
      ]).first;
      expect(
        (magnesium.nutrientId, magnesium.labelAmount, magnesium.compoundNameOnly, magnesium.labelForm),
        ('magnesium', 350, true, 'Motion Magnesium Blend'),
      );
      // 331312: hàng con ghi 90 µg mỗi loại, loại thứ hai chỉ có tên thương mại. Bỏ hàng tổng thì thiếu một nửa.
      final k2 = _mapped([
        _fact('Vitamin K2 Blend', 'blend', '180', 'mcg'),
        _fact('Menaquinone-4', 'vitamin', '90', 'mcg', nested: true),
        _fact('MenaQ7', 'vitamin', '90', 'mcg', form: 'Menaquinone-7', nested: true),
      ]).first;
      expect((k2.nutrientId, k2.labelAmount, k2.compoundNameOnly), ('vitK', 180, true));
    });

    test('hợp chất có tên một chất mà bảng nhãn đã ghi lượng của chất đó thì là chất khác, không cộng thêm', () {
      final choline = _mapped([
        _fact('Choline', 'vitamin', '41', 'mg'),
        _fact('Phosphatidylcholine', 'fat', '25', 'mg', form: 'Sunflower Seed Lecithin'), // 331312
        _fact('Alpha-Glycerylphosphorylcholine', _other, '', '', nested: true),
      ]);
      expect(
        [for (final l in choline) (l.nutrientId, l.freeName, l.labelAmount, l.compoundNameOnly, l.labelForm)],
        [('choline', null, 41, false, null), (null, 'Phosphatidylcholine', 25, false, 'Sunflower Seed Lecithin')],
      );
      // Khối lượng muối của chính hàng folate.
      final folate = _mapped([
        _fact('Folate', 'vitamin', '400', 'mcg'),
        _fact('(6S)-5-Methyltetrahydrofolic Acid; Glucosamine Salt', _other, '740', 'mcg', nested: true),
      ]);
      expect(
        [for (final l in folate) l.nutrientId ?? l.freeName],
        ['folate', '(6S)-5-Methyltetrahydrofolic Acid; Glucosamine Salt'],
      );
    });

    // Lượng khoáng đã ghi ở hàng của khoáng đó, hàng hợp chất ghi khối lượng cả hợp chất.
    for (final (name, amount, unit, compound, mass, massUnit) in const [
      ('Calcium', '330', 'mg', 'Calcium HMB', '1.5', 'Gram(s)'), // 255925
      ('Magnesium', '144', 'mg', 'Magtein Magnesium L-Threonate', '2000', 'mg'), // 60696
      ('Zinc', '16', 'mg', 'Zinc L-Carnosine', '75', 'mg'), // 273920
      ('Copper', '0.945', 'mg', 'Sodium Copper Chlorophyllin', '9.8', 'mg'), // 21096
      ('Selenium', '200', 'mcg', 'L-Selenomethionine', '480', 'mcg'), // 285328
      ('Iron', '27', 'mg', 'Ferrochel Iron Bisglycinate', '158', 'mg'), // 206720
    ]) {
      test('"$compound" bên cạnh "$name" là chất khác; đứng một mình thì là $name cần kiểm', () {
        final stated = _fact(name, 'mineral', amount, unit);
        final row = _fact(compound, _other, mass, massUnit);
        for (final facts in [
          [stated, row],
          [row, stated],
        ]) {
          final lines = _mapped(facts);
          final other = lines.singleWhere((l) => l.nutrientId == null);
          expect((other.freeName, other.labelAmount), (compound, double.parse(mass)));
          expect((other.compoundNameOnly, other.isCompound), (false, false));
          expect(lines.singleWhere((l) => l.nutrientId != null).labelAmount, double.parse(amount));
        }
        final alone = _mapped([row]).single;
        expect((alone.nutrientId, alone.labelAmount), (_photo('$name 1 mg'), double.parse(mass)));
        expect(alone.compoundNameOnly || alone.isCompound, isTrue);
      });
    }

    test('hai hàng đều là tên hợp chất thì nhãn chưa ghi lượng của khoáng: giữ cả hai, cần kiểm', () {
      // 285340
      final lines = _mapped([
        _fact('Magnesium Aspartate', _other, '250', 'mg'),
        _fact('Magnesium Citrate', 'mineral', '250', 'mg'),
      ]);
      expect(
        [for (final l in lines) (l.nutrientId, l.labelAmount, l.compoundNameOnly)],
        [('magnesium', 250, true), ('magnesium', 250, true)],
      );
    });

    // Tên có chữ của chất nhưng DSLD không xếp vào vitamin, khoáng: lượng có thể là của cả hợp chất hay hỗn hợp.
    for (final (name, category, amount, unit, id) in const [
      ('Phosphatidylcholine', 'fat', '180', 'mg', 'choline'), // 2368
      ('Alpha-Glycerylphosphorylcholine', _other, '50', 'mg', 'choline'), // 215456
      ('CDP-Choline', _other, '250', 'mg', 'choline'), // 54369
      ('Quatrefolic', _other, '1000', 'mcg', 'folate'),
      ('SelenoExcell', 'botanical', '50', 'mcg', 'selenium'), // 292561
      ('NatureFolate Blend', 'blend', '400', 'mcg', 'folate'), // 22272
      ('EFA Fiber Blend', 'blend', '419', 'mg', 'fiber'),
      ('Fiber Complex', 'blend', '2000', 'mg', 'fiber'),
      ('soluble Tapioca Fiber', 'TBD', '5', 'Gram(s)', 'fiber'),
    ]) {
      test('"$name" cần kiểm và hiện tên trên nhãn', () {
        final line = _mapped([_fact(name, category, amount, unit, form: 'Soy Lecithin')]).single;
        expect((line.nutrientId, line.labelAmount), (id, double.parse(amount)));
        expect((line.compoundNameOnly, line.labelForm), (true, name));
        final vm = ConfirmIngredientsViewModel(
          settings: testApp().settingsRepository,
          pack: testPack,
          initialLines: [line],
          fromDsld: true,
        );
        addTearDown(vm.dispose);
        expect(vm.reviewReason(line), IngredientReviewReason.compoundName);
      });
    }

    // Chỉ có tên chất, kèm chữ "complex" hay không: như hàng vitamin, khoáng thường.
    for (final (name, category, amount, unit, id) in const [
      ('Calcium {Complex}', 'blend', '250', 'mg', 'calcium'), // 27225
      ('Selenium {complex}', 'blend', '100', 'mcg', 'selenium'), // 27225
      ('Potassium Complex', 'blend', '75', 'mg', 'potassium'), // 261137
      ('Vitamin C Complex', 'blend', '700', 'mg', 'vitC'), // 27225
      ('Vitamin A/Beta Carotene complex', 'blend', '6300', 'IU', 'vitA'), // 9488
      ('Boron Complex', _other, '1', 'mg', 'boron'),
      ('Molybdenum', _other, '25', 'mcg', 'molybdenum'),
      ('Beta-Carotene', _other, '10000', 'IU', 'vitA'),
      ('G.T.F. Chromium', _other, '25', 'mcg', 'chromium'),
      ('Vitamin A', 'TBD', '3600', 'mcg', 'vitA'),
      ('Dietary Fiber', 'fiber', '3', 'Gram(s)', 'fiber'),
    ]) {
      test('"$name" không cần kiểm thêm', () {
        final line = _mapped([_fact(name, category, amount, unit)]).single;
        expect((line.nutrientId, line.labelAmount), (id, double.parse(amount)));
        expect(line.compoundNameOnly, isFalse);
      });
    }
  });
}
