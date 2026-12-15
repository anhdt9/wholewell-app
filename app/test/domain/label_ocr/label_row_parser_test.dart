// Bộ đọc nhãn trên hàng đã dựng từ OCR (đặc tả label-reading-accuracy, mục 2): các lỗi OCR gặp trong bộ thử NIH DSLD.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

List<ParsedIngredientLine> _parse(List<String> rows, {Set<int> uncertain = const {}}) =>
    SupplementLabelParser.parsePackage(rows, uncertainRows: uncertain).ingredients;

ParsedIngredientLine _one(String row) => _parse([row]).single;

void main() {
  group('lượng và đơn vị', () {
    test('lượng ngoài ngoặc, không lấy số trong phần dạng', () {
      final p = _one('Calcium (as calcium carbonate 1250 mg) 500 mg 38%');
      expect((p.nutrientId, p.amount, p.unit), ('calcium', 500, LabelUnit.mg));
    });

    test('đơn vị OCR đọc sai vẫn nhận ra', () {
      for (final (row, amount, unit) in const [
        ('Vitamin D3 4001U', 400.0, LabelUnit.iu),
        ('Vitamin B12 6 mog', 6.0, LabelUnit.ug),
        ('Selenium 55 mcq', 55.0, LabelUnit.ug),
        ('Zinc 1Omg', 10.0, LabelUnit.mg),
        ('Manganese Img 50%', 1.0, LabelUnit.mg),
        ('Niacinamide......30 mg', 30.0, LabelUnit.mg),
      ]) {
        final p = _one(row);
        expect((p.amount, p.unit), (amount, unit), reason: row);
      }
    });

    test('IU OCR đọc thành |L, IJ, 1.U., 1.0.', () {
      for (final row in [
        'Vitamin D 400 |L 100%',
        'Vitamin D 400 IJ 100%',
        'Vitamin D 400|1U 100%',
        'Vitamin D 400 1.U. 100%',
        'Vitamin D 400 1.0. 100%',
      ]) {
        final l = _one(row);
        expect((l.amount, l.unit), (400, LabelUnit.iu), reason: row);
      }
    });

    test('đơn vị trong ngoặc: "mcg (RAE)", "mcg (DFE)"', () {
      final a = _one('Vitamin A 1125 mcg (RAE) 125%');
      expect((a.amount, a.unit), (1125, LabelUnit.ugRae));
      final f = _one('Folate 400 mcg (DFE) 100%');
      expect((f.amount, f.unit), (400, LabelUnit.ugDfe));
    });

    test('nhãn kẻ dấu chấm dẫn dòng: dấu chấm sót trước lượng không thành số thập phân', () {
      final lines = _parse([
        'Biotin.......... .5000 mcg 1667%',
        'Niacin (as niacinamide)......... .25 mg 125%',
        'Zinc (as zinc oxide)........ .30 mg 273%',
        'Vitamin B12...... .025 mg',
      ]);
      expect([for (final l in lines) l.amount], [5000, 25, 30, 0.025]);
      expect(_one('Copper .25 mg').amount, 0.25);
    });

    test('"mo" giữ lượng, để trống đơn vị cho người dùng chọn', () {
      final p = _one('Biotin 300 mo');
      expect((p.nutrientId, p.amount, p.unit), ('biotin', 300, null));
    });

    test('đơn vị cụt hay hỏng thì hàng cần kiểm', () {
      for (final row in const ['Vitamin B12 (as methylcobalamin) 63 mc', 'Selenium 35 mcn 64%', 'Molybdenum 20 ncg']) {
        final p = _one(row);
        expect(p.unit, LabelUnit.ug, reason: row);
        expect(p.rowUncertain, isTrue, reason: row);
      }
    });

    test('số lạ đứng trước lượng thì hàng cần kiểm', () {
      expect(_one('Zinc 8 42 mcg').rowUncertain, isTrue);
      expect(_one('Vitamin D3 (as Cholecalciferol 2930 44 mg').rowUncertain, isTrue);
      expect(_one('Vitamin B12 30 mcg 1250%').rowUncertain, isFalse);
    });

    test('hàng có dấu hai hàng nhãn bị ghép thì cần kiểm', () {
      for (final row in const [
        // Hai chất cùng có phần nguồn "(as …)".
        'Vitamin B6 (as Pyridoxine Hydrochloride and Potassium (as Potassium Chloride) 4 mg',
        // Sau lượng, ngoài ngoặc, có tên chất khác.
        'Thiamin (as thiamin hydrochloride) 80 mg 2500% Zinc (as zinc citrate',
        // Lượng trong ngoặc chưa đóng, sau còn lượng khác.
        'Magnesium (from 2000 mg Magtein 144 mg 34%',
        'Chromium (GTF polynicotinate 45 mcg 90 mcg',
      ]) {
        expect(_parse([row]).first.rowUncertain, isTrue, reason: row);
      }
      // Tên hợp chất trong ngoặc (canxi trong "calcium ascorbate"), lượng hợp chất trong ngoặc sau lượng nguyên tố: không
      // phải hai hàng.
      for (final row in const [
        'Vitamin C (as Calcium Ascorbate) 500 mg 556%',
        'Calcium 500 mg (as calcium carbonate 1250 mg)',
        'Iodine (as potassium iodide) 150 mcg 100%',
        'Niacin (as Niacinamide) 20 mg 125% Inositol',
      ]) {
        expect(_one(row).rowUncertain, isFalse, reason: row);
      }
    });

    test('hàng bước dựng bảng không chắc thì cần kiểm', () {
      final lines = _parse(['Vitamin C 60 mg', 'Zinc 15 mg'], uncertain: {1});
      expect([for (final l in lines) l.rowUncertain], [false, true]);
    });
  });

  group('tên chất', () {
    test('dấu Latin OCR thêm vào không làm mất tên chất', () {
      expect(_one('Vitamín B6 2 mg 143%').nutrientId, 'vitB6');
      expect(_one('Mançanese 2 mg').nutrientId, 'manganese');
    });

    test('tên thành phần khác có chữ của vi chất không thành vi chất', () {
      for (final row in [
        'Calcium Fructoborate 216 mg',
        'Caprylic Acid (from Magnesium Caprylate) 500 mg',
        'Creatine (as magnesium creatine chelate) 225 mg',
        'Inositol (as inositol niacinate) 2 mg',
        'Garlic (Allium sativum) 200 mg',
        'N Methyl Tyramine 25 mg',
      ]) {
        expect(_parse([row]).where((l) => l.nutrientId != null), isEmpty, reason: row);
      }
      expect(_one('Magnesium (as magnesium caprylate) 400 mg').nutrientId, 'magnesium');
      final niacin = _one('Niacin (as Niacinamide) 20 mg 125% Inositol');
      expect((niacin.nutrientId, niacin.amount), ('niacin', 20));
    });

    test('tên chất ngắn phải đứng đầu từ', () {
      expect(_one('Standardiod extract 10 mg').nutrientId, isNull);
      expect(_one('Iron 18 mg').nutrientId, 'iron');
    });

    test('OCR thêm chữ n sau sodium', () {
      expect(_one('Sodiumn 5mg <1%').nutrientId, 'sodium');
      expect(_one('Sodium Ascorbate 100 mg').nutrientId, isNot('sodium'));
    });

    test('không mượn tên dòng trước khi dòng có tên riêng', () {
      final lines = _parse(['Zinc (as zinc citrate', '5-HTP 150 mg']);
      expect(lines.where((l) => l.nutrientId == 'zinc' && l.amount == 150), isEmpty);
    });
  });

  group('hàng có tên chất mà không đọc được lượng', () {
    test('ra dòng chưa có lượng, giữ thứ tự trên nhãn', () {
      final lines = _parse([
        'Vitamin C 60 mg',
        'Niacin 5%',
        'Riboflavin (vitamin B2) L50',
        'Vitamin B12 (as Cyanocobalamin) 46',
        'Linc (from Zinc Sulfate)',
        'Iron 18 mg',
      ]);
      expect(
        [for (final l in lines) (l.nutrientId, l.amount)],
        [('vitC', 60), ('niacin', null), ('riboflavin', null), ('vitB12', null), ('zinc', null), ('iron', 18)],
      );
    });

    test('lượng ở hàng sau thì ghép vào, không thêm dòng chưa có lượng', () {
      final lines = _parse(['Vitamin D3 (as cholecalciferol)', '25 mcg 125%']);
      expect([for (final l in lines) (l.nutrientId, l.amount)], [('vitD', 25)]);
    });

    test('chất đã có dòng kèm lượng thì không thêm', () {
      final lines = _parse(['Magnesium (as magnesium oxide)', 'Vitamin C 60 mg', 'Magnesium 100 mg']);
      expect(lines.where((l) => l.nutrientId == 'magnesium').map((l) => l.amount), [100]);
    });

    test('Nutrition Facts in vitamin chỉ bằng % thì không thêm dòng', () {
      final lines = _parse(['Nutrition Facts', 'Sodium 25mg 1%', 'Vitamin A 45%', 'Calcium 0%', 'Iron 1mg 6%']);
      expect([for (final l in lines) l.nutrientId], ['sodium', 'iron']);
      final supp = _parse(['Supplement Facts', 'Niacin 5%', 'Iron 1mg 6%']);
      expect([for (final l in supp) (l.nutrientId, l.amount)], [('niacin', null), ('iron', 1)]);
    });

    test('Nutrition Facts: hàng vài cặp tên và % không thành dòng; số mất đơn vị vẫn ra dòng chưa có lượng', () {
      final lines = _parse([
        'Nutrition Facts',
        'Sodium 190mg 8%',
        'Vitamin A 30% Vitamin C 50%',
        'Vitamin B-6 50% Folic Acid 45%',
        'Vitamin A 4% • Calcium 35% • Iron 2%',
        'Vitamin D 2% Vitamin E O%',
        'Potassium 80 2%',
      ]);
      expect([for (final l in lines) (l.nutrientId, l.amount)], [('sodium', 190), ('potassium', null)]);
    });

    test('phần ngoặc tràn xuống hàng dưới nêu lại cùng chất thì không thêm dòng', () {
      final lines = _parse([
        'Iodine 3,000 mcg (3 mg) 2,000%',
        '(as potassium iodide 1,400 mcg, sodium iodide',
        '1,400 mcg, molecular iodine [from kelp] 200 mcg)',
        'Zinc 15 mg',
      ]);
      expect([for (final l in lines) (l.nutrientId, l.amount)], [('iodine', 3000), ('zinc', 15)]);
    });

    test('folate ghi theo µg DFE sau dòng folate ghi theo khối lượng vẫn ra dòng', () {
      final lines = _parse(['Folate (as 12 mcg of 5-methyltetrahydrofolate (from glutamic acid', '20 mcg DFE']);
      expect(lines.where((l) => l.unit == LabelUnit.ugDfe).map((l) => l.amount), [20]);
    });

    test('danh sách thành phần và hàng chỉ có tên không thành dòng', () {
      expect(_parse(['Calcium Sulfate']), isEmpty);
      expect(_parse(['Sodium']), isEmpty);
      expect(_parse(['Niacinamide, Zinc Oxide, d-Calcium Pantothenate, Copper Sulfate,']), isEmpty);
    });
  });

  group('nhãn hai cột và chữ OCR đọc sai', () {
    test('ảnh chụp: "Vitamin B 12 0.3 mcg" là B12 0,3 µg; "Niocin 1 mg" là niacin', () {
      final b12 = _one('Vitamin B 12 0.3 mcg');
      expect((b12.nutrientId, b12.amount, b12.unit), ('vitB12', 0.3, LabelUnit.ug));
      final b6 = _one('Vitamin B 6 25 mg');
      expect((b6.nutrientId, b6.amount), ('vitB6', 25));
      final niacin = _one('Niocin 1 mg');
      expect((niacin.nutrientId, niacin.amount, niacin.unit), ('niacin', 1, LabelUnit.mg));
    });

    test('tên trước lượng là tên của lượng, không lấy tên cột bên cạnh', () {
      final lines = _parse(['Vitamin A (Beta Carotene) 11,000 IU 220%| Folate (5-MTHF). 60%']);
      expect([for (final l in lines) (l.nutrientId, l.amount)], [('vitA', 11000), ('folate', null)]);
    });

    test('tên chất cột bên cạnh sau lượng ra dòng chưa có lượng; "0%" thì không', () {
      final lines = _parse([
        'Vitamin A 1125 mcg (RAE) 125%Selenium (as sodium selenate).',
        'Vitamin D 2000 IU 250% Chromium',
        'Riboflavin (B2) 1.7 mg 100%| Iron 0%',
        'Thiamin 5 mg 117% Alpha Lipoic Acid.',
      ]);
      expect(
        [for (final l in lines) (l.nutrientId, l.amount)],
        [('vitA', 1125), ('selenium', null), ('vitD', 2000), ('chromium', null), ('riboflavin', 1.7), ('thiamin', 5)],
      );
    });

    test('đoạn mở đầu bằng ngoặc của hàng trên: tên chất ngoài ngoặc', () {
      expect(_one('(14% as beta-carotene) Vitamin B6 3 mg').nutrientId, 'vitB6');
      expect(_one('(as beta-carotene) 3000 mcg RAE').nutrientId, 'vitA');
    });

    test('chữ "vitamin" đọc sai một, hai chữ', () {
      for (final (row, id) in [
        ('Vilamin C 60 mg', 'vitC'),
        ('Yitamin E 30 IU', 'vitE'),
        ('Viłamin D3 400 IU', 'vitD'),
        ('Vtamin K 80 mcg', 'vitK'),
        ('VilaminC 60 mg', 'vitC'),
      ]) {
        expect(_one(row).nutrientId, id, reason: row);
      }
      for (final row in ['L-Glutamine 98 mg', 'L-Giutamine 98 mg', 'stamina Saturated Fat 15 mg']) {
        expect(_parse([row]).where((l) => l.nutrientId != null), isEmpty, reason: row);
      }
    });

    test('"(as" đọc thành "las": hàng tên chưa có lượng vẫn ra dòng', () {
      expect(
        [
          for (final l in _parse(['Vitamin C las ascorbic acid)'])) (l.nutrientId, l.amount),
        ],
        [('vitC', null)],
      );
    });

    test('chất xơ mất lượng ra dòng chưa có lượng, kể cả trên Nutrition Facts; "0%" thì không', () {
      expect(
        [
          for (final l in _parse(['Dietary Fber 11%'])) (l.nutrientId, l.amount),
        ],
        [('fiber', null)],
      );
      final nf = _parse(['Nutrition Facts', 'Dietary Fiber 12%', 'Vitamin A 45%']);
      expect([for (final l in nf) (l.nutrientId, l.amount)], [('fiber', null)]);
      expect(_parse(['Nutrition Facts', 'Dietary Fiber 0%']), isEmpty);
    });

    test('số 1 đọc thành chữ l trước g', () {
      final l = _one('Dietary Fiber lg 4%');
      expect((l.nutrientId, l.amount, l.unit), ('fiber', 1, LabelUnit.g));
    });
  });

  group('dấu hiệu lượng của hàng khác', () {
    test('tên chất chỉ có sau lượng: lấy lượng đứng sau tên', () {
      final p = _one('|Tanin B:) 24 mg 200%| Iron 18 mg 100%');
      expect((p.nutrientId, p.amount, p.unit), ('iron', 18, LabelUnit.mg));
    });

    test('tên chất chỉ có sau lượng, không có lượng sau tên: hàng không chắc', () {
      final p = _one('as your health professional advises 264mg Iodine do not exceed');
      expect(p.nutrientId, 'iodine');
      expect(p.rowUncertain, isTrue);
    });

    test('Nutrition Facts in lượng trước tên đường bổ sung: không phải hàng không chắc', () {
      final p = _one('Includes 3g Added Sugars 6%');
      expect((p.nutrientId, p.amount, p.rowUncertain), ('addedSugar', 3, false));
    });

    test('số % giữa tên và lượng: hàng không chắc, số % dùng để so lượng', () {
      final shifted = _one('Pantothenic Acid 20% 260mg');
      expect(shifted.rowUncertain, isTrue);
      expect(shifted.labelPercents, [20]);
      final sameRow = _one('Iron 7% 1.2 mg');
      expect(sameRow.labelPercents, [7]);
      // % của cột bên cạnh đứng trước tên, hay % trong ngoặc: không tính.
      expect(_one('80% Magnesium 120 mg 30%').labelPercents, [30]);
      expect(_one('80% Magnesium 120 mg 30%').rowUncertain, isFalse);
      expect(_one('Vitamin A (14% as beta-carotene) 900 mcg').rowUncertain, isFalse);
    });

    test('đơn vị lệch hẳn cỡ thường in của chất: hàng không chắc', () {
      expect(_one('Iodine 301g').rowUncertain, isTrue);
      expect(_one('Vitamin E (as d-alpha tocopheryl acetate) 16 mcg').rowUncertain, isTrue);
      expect(_one('Iodine 150 mcg 100%').rowUncertain, isFalse);
      expect(_one('Vitamin C 1 g 1111%').rowUncertain, isFalse);
    });

    test('chữ dính ngay trước lượng, số % có chữ xen giữa: hàng không chắc', () {
      expect(_one('Thiamine Nitrate A4 mg 200%').rowUncertain, isTrue);
      expect(_one('Vitamin B6 2mg 1s3%').rowUncertain, isTrue);
      expect(_one('Vitamin B6 2 mg 118%').rowUncertain, isFalse);
      expect(_one('Vitamin A 900 mcg RAE 100%').rowUncertain, isFalse);
    });

    test('"ng" là mg đọc sai: đơn vị đoán, hàng không chắc', () {
      final p = _one('Vitamin C 35 ng 103%');
      expect((p.nutrientId, p.amount, p.unit, p.rowUncertain), ('vitC', 35, LabelUnit.mg, true));
    });

    test('"Vitamin C" dính cả một từ khác không phải vitamin C; dấu chú thích đọc thành chữ vẫn là', () {
      expect(_one('Vitamin CysteineCystine 434 mg').nutrientId, isNot('vitC'));
      expect(_one('Vitamin CT 70 mg 78%').nutrientId, 'vitC');
      expect(_one('Vitamin Dt 10 mcg 50%').nutrientId, 'vitD');
    });

    test('tên chất chỉ trong ngoặc nguồn, sau nhiều chữ khác hay là hỗn hợp: hàng không chắc', () {
      expect(_one('Advanced Formula Chloride (as Potassium Chloride) 2mg').rowUncertain, isTrue);
      expect(_one('AlphaSize alpha-glyceryl phosphoryl choline (A-GPC) 300mg').rowUncertain, isTrue);
      expect(
        _one('Do not purchase if seal is broken or Metafolin L-5-methyltetrahydrofolate 1020 mcg').rowUncertain,
        isTrue,
      );
      expect(_one('EFA Fiber Blend 636 mg').rowUncertain, isTrue);
      // Tên đứng đầu, tên đọc sai một chữ, một từ đứng trước: không đánh dấu.
      expect(_one('Potassium (as Potassium Chloride) 80 mg').rowUncertain, isFalse);
      expect(_one('Magnesiurm (from Magnesium Oxide) 125 mg').rowUncertain, isFalse);
      expect(_one('Elemental Calcium 500 mg').rowUncertain, isFalse);
    });

    test('µg DFE OCR cụt thành "mog DF"', () {
      final p = _one('Folate (as Calcium L-5-Methyltetrahydrofolate) 200 mog DF');
      expect((p.nutrientId, p.amount, p.unit), ('folate', 200, LabelUnit.ugDfe));
    });
  });
}
