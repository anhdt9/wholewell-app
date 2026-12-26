/// Nhãn ghi khoáng bằng tên hợp chất (kiểm toán 24/12/2026, D04; đặc tả label-scan-inventory, mục B1.8): nhãn có ghi
/// lượng của chính chất thì lấy số đó; không ghi thì dòng cần kiểm, app không tự quy đổi.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

List<ParsedIngredientLine> _parse(List<String> rows) => SupplementLabelParser.parseLines(rows);

ParsedIngredientLine _one(List<String> rows) {
  final lines = _parse(rows);
  expect(lines, hasLength(1), reason: '$rows ra ${[for (final l in lines) '${l.nutrientId} ${l.amount}']}');
  return lines.single;
}

void main() {
  group('nhãn ghi kèm lượng của chính chất: lấy số đó', () {
    const mg = LabelUnit.mg;
    for (final (rows, id, amount, unit) in <(List<String>, String, double, LabelUnit)>[
      // Nhãn Việt Nam.
      (['Kẽm gluconat (tương đương 10 mg kẽm) 70 mg'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg (tương đương 10 mg kẽm)'], 'zinc', 10, mg),
      (['Kẽm gluconat 70mg (tương đương với kẽm nguyên tố: 10mg)'], 'zinc', 10, mg),
      (['Kẽm gluconat (tương đương 10 mg kẽm nguyên tố) ........ 70 mg'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg tương đương 10 mg kẽm'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg, tương đương 10 mg kẽm'], 'zinc', 10, mg),
      (['Kẽm gluconat tương đương 10 mg kẽm 70 mg'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg tương ứng với 10 mg Zn'], 'zinc', 10, mg),
      (['Magnesi oxyd 400 mg (tuong duong 241 mg magnesi)'], 'magnesium', 241, mg),
      (['Kẽm gluconat tương đương 10 mg kẽm nguyên tố 70 mg'], 'zinc', 10, mg),
      (['Magnesi lactat dihydrat 470 mg (tương đương 48 mg Mg2+)'], 'magnesium', 48, mg),
      (['Magnesi lactat dihydrat 470 mg (tương đương với Mg 48 mg)'], 'magnesium', 48, mg),
      (['Magie oxid 400 mg (chứa 241 mg magie)'], 'magnesium', 241, mg),
      (['Kali clorid 600 mg (cung cấp 315 mg kali)'], 'potassium', 315, mg),
      // Nhãn Úc.
      (['Zinc gluconate 35 mg equiv. zinc 5 mg'], 'zinc', 5, mg),
      (['Zinc amino acid chelate 40 mg [equiv. zinc 8 mg]'], 'zinc', 8, mg),
      (['Magnesium citrate (dihydrate) 935 mg, equiv. magnesium 150 mg'], 'magnesium', 150, mg),
      (['Magnesium oxide - heavy 440 mg equivalent to magnesium 250 mg'], 'magnesium', 250, mg),
      // Nhãn Mỹ.
      (['Magnesium oxide 400 mg (241 mg elemental magnesium)'], 'magnesium', 241, mg),
      (['Zinc sulfate 220 mg (50 mg elemental zinc) 455%'], 'zinc', 50, mg),
      (['Zinc sulfate 220 mg (zinc 50 mg)'], 'zinc', 50, mg),
      (['Zinc sulfate 220 mg elemental zinc 50 mg'], 'zinc', 50, mg),
      (['Potassium Gluconate (yielding 99 mg potassium) 595 mg'], 'potassium', 99, mg),
      (['Potassium iodide 150 mcg (equivalent to 115 mcg iodine)'], 'iodine', 115, LabelUnit.ug),
      (['Sodium selenite 440 mcg (providing 200 mcg of selenium)'], 'selenium', 200, LabelUnit.ug),
      (['Zinc gluconate 70 mg (10 mg zinc per serving)'], 'zinc', 10, mg),
      // Phần ghi kèm nằm ở hàng khác.
      (['Kẽm gluconat 70 mg', '(tương đương 10 mg kẽm)'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg', 'tương đương 10 mg kẽm'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg (tương đương', '10 mg kẽm)'], 'zinc', 10, mg),
      (['Kẽm gluconat 70 mg (tương đương 10 mg', 'kẽm)'], 'zinc', 10, mg),
      (['Kẽm gluconat', '(tương đương 10 mg kẽm) 70 mg'], 'zinc', 10, mg),
      (['Kẽm gluconat', '70 mg', '(tương đương 10 mg kẽm)'], 'zinc', 10, mg),
      (['Zinc gluconate 35 mg', 'equiv. zinc', '5 mg'], 'zinc', 5, mg),
      (['Magnesium glycinate 1000 mg', 'Elemental Magnesium 100 mg'], 'magnesium', 100, mg),
      (['Kẽm gluconat 70 mg', 'Kẽm nguyên tố: 10 mg'], 'zinc', 10, mg),
      // Tên không nêu hợp chất nhưng nhãn nói rõ lượng nguyên tố.
      (['Magnesium Complex 1000 mg (providing 200 mg elemental magnesium)'], 'magnesium', 200, mg),
      (['Magnesium Complex 1000 mg', '(providing 200 mg elemental magnesium)'], 'magnesium', 200, mg),
      // Canxi, sắt: số nhãn ghi được ưu tiên hơn tỷ lệ của gói.
      (['Canxi carbonat 1250 mg (tương đương 500 mg canxi)'], 'calcium', 500, mg),
      (['Calcium carbonate 1.25 g (equiv. calcium 500 mg)'], 'calcium', 500, mg),
      (['Calcium lactate 500 mg (providing 65 mg calcium)'], 'calcium', 65, mg),
      (['Calcium phosphate 500 mg (providing 115 mg calcium, 90 mg phosphorus)'], 'calcium', 115, mg),
      (['Ferrous sulfate 325 mg (65 mg elemental iron)'], 'iron', 65, mg),
      (['Sắt (II) fumarat 162 mg (tương đương 53,25 mg sắt nguyên tố)'], 'iron', 53.25, mg),
      (['Sắt (III) hydroxid polymaltose 357 mg (tương đương 100 mg sắt (III))'], 'iron', 100, mg),
    ]) {
      test(rows.join(' / '), () {
        final p = _one(rows);
        expect((p.nutrientId, p.amount, p.unit), (id, amount, unit));
        expect(p.compoundKind, CompoundKind.elemental);
        expect(p.compoundNameOnly, isFalse);
        expect(p.rowUncertain, isFalse);
      });
    }

    test('giữ tên hợp chất làm dạng trên nhãn, giữ dạng canxi, sắt cho quy tắc lịch', () {
      for (final (row, labelForm, form) in [
        ('Kẽm gluconat 70 mg (tương đương 10 mg kẽm)', 'Kẽm gluconat', NutrientForm.unknown),
        ('Kẽm gluconat tương đương 10 mg kẽm 70 mg', 'Kẽm gluconat', NutrientForm.unknown),
        ('Zinc gluconate 35 mg equiv. zinc 5 mg', 'Zinc gluconate', NutrientForm.unknown),
        ('Canxi carbonat 1250 mg (tương đương 500 mg canxi)', 'Canxi carbonat', 'calcium_carbonate'),
        ('Ferrous sulfate 325 mg (65 mg elemental iron)', 'Ferrous sulfate', 'ferrous_sulfate'),
      ]) {
        final p = _one([row]);
        expect((p.labelForm, p.form), (labelForm, form), reason: row);
      }
    });

    test('số % và dấu thập phân tính theo lượng của chính chất', () {
      final p = _one(['Zinc sulfate 220 mg (50 mg elemental zinc) 455%']);
      expect(p.labelPercents.first, 455);
      final lost = _one(['Kẽm gluconat 70 mg (tương đương 05 mg kẽm)']);
      expect((lost.amount, lost.lostDecimal), (5, true));
    });

    test('dải ảnh gồm cả hàng ghi lượng của chính chất', () {
      expect(_one(['Kẽm gluconat 70 mg', '(tương đương 10 mg kẽm)']).rawRows, [0, 1]);
    });

    test('dòng trên nhãn giữ đủ chữ của hàng', () {
      for (final (rows, rawLine) in [
        (
          ['Zinc sulfate 220 mg (50 mg elemental zinc) dạng viên nang'],
          'Zinc sulfate 220 mg (50 mg elemental zinc) dạng viên nang',
        ),
        (['Kẽm gluconat tương đương 10 mg kẽm 70 mg'], 'Kẽm gluconat tương đương 10 mg kẽm 70 mg'),
        (['Kẽm gluconat 70 mg', '(tương đương 10 mg kẽm)'], 'Kẽm gluconat 70 mg (tương đương 10 mg kẽm)'),
      ]) {
        expect(_one(rows).rawLine, rawLine);
      }
    });

    test('hàng sau của chất khác vẫn đọc bình thường', () {
      final lines = _parse([
        'Kẽm gluconat 70 mg tương đương 10 mg kẽm',
        'Magnesi oxyd 100 mg (tương đương 60 mg magnesi)',
        'Vitamin C 100 mg',
      ]);
      expect([for (final l in lines) (l.nutrientId, l.amount)], [('zinc', 10), ('magnesium', 60), ('vitC', 100)]);
      final sameRow = _parse(['Kẽm gluconat 70 mg tương đương 10 mg kẽm, Vitamin C 100 mg']);
      expect([for (final l in sameRow) (l.nutrientId, l.amount)], [('zinc', 10), ('vitC', 100)]);
    });
  });

  group('chỉ ghi tên hợp chất: giữ số đọc được, dòng cần kiểm', () {
    for (final (row, id, amount) in [
      ('Magnesium oxide 600 mg', 'magnesium', 600.0),
      ('Magie oxid 600 mg', 'magnesium', 600.0),
      ('Magie oxyd 600 mg', 'magnesium', 600.0),
      ('Magnesium Oxlde 600 mg', 'magnesium', 600.0),
      ('Magnesium Taurate 1000 mg', 'magnesium', 1000.0),
      ('Zinc gluconate 100 mg', 'zinc', 100.0),
      ('Kẽm gluconat 70 mg', 'zinc', 70.0),
      ('Zinc (zinc gluconate) 15 mg', 'zinc', 15.0),
      ('Zinc Picolinate 271 mg', 'zinc', 271.0),
      ('Chromium Picolinate 200 mcg', 'chromium', 200.0),
      ('Potassium Citrate 99 mg', 'potassium', 99.0),
      ('Potassium iodide 150 mcg', 'iodine', 150.0),
      ('Natri selenit 100 mcg', 'selenium', 100.0),
      ('Selenium Yeast 200 mcg', 'selenium', 200.0),
      ('Sodium Copper Chlorophyllin 100 mg', 'copper', 100.0),
      // Canxi, sắt: hợp chất chưa có tỷ lệ trong gói.
      ('Calcium lactate 500 mg', 'calcium', 500.0),
      ('Calcium D-Glucarate 500 mg', 'calcium', 500.0),
      ('Canxi san hô 1000 mg', 'calcium', 1000.0),
      ('Canxi tự nhiên san hô 1000 mg', 'calcium', 1000.0),
      ('Sắt bisglycinat 30 mg', 'iron', 30.0),
      // Có chữ "tương đương" mà không nói chất nào, hay số ghi kèm lớn hơn cả hợp chất (đọc sai): không lấy.
      ('Kẽm gluconat 70 mg (tương đương 10 mg)', 'zinc', 70.0),
      ('Kẽm gluconat 7 mg (tương đương 10 mg kẽm)', 'zinc', 7.0),
      // Lượng ghi kèm là của một viên, không phải của cả khẩu phần.
      ('Zinc gluconate 140 mg (10 mg zinc per capsule)', 'zinc', 140.0),
      ('Zinc gluconate 140 mg (zinc 10 mg per capsule)', 'zinc', 140.0),
      // Nhãn ghi tỷ lệ phần trăm: app không tự đổi.
      ('Magnesium oxide 400 mg (60% elemental magnesium)', 'magnesium', 400.0),
      ('Các nguyên tố vi lượng: Kẽm gluconat 70 mg', 'zinc', 70.0),
    ]) {
      test(row, () {
        final p = _one([row]);
        expect((p.nutrientId, p.amount, p.compoundNameOnly), (id, amount, true));
        expect(p.compoundKind, CompoundKind.elemental, reason: 'không thêm tỷ lệ quy đổi');
        expect(p.labelForm, isNotNull, reason: 'màn Xác nhận phải cho thấy tên hợp chất');
      });
    }

    test('dạng trên nhãn là tên hợp chất, không kèm ngoặc thừa', () {
      for (final (row, form) in [
        ('Zinc Alpha-Ketoglutarate ( 50 mg', 'Zinc Alpha-Ketoglutarate'),
        ('Canxi san hô 1000 mg', 'Canxi san hô'),
        ('intracellular health. Zinc Lipoic Acid 20 mg', 'Zinc Lipoic Acid'),
        ('Magnesium oxide 600 mg', 'Magnesium oxide'),
      ]) {
        expect(_one([row]).labelForm, form, reason: row);
      }
    });

    test('tên hợp chất ở hàng trên, lượng ở hàng dưới', () {
      final p = _one(['Kẽm gluconat', '70 mg']);
      expect((p.amount, p.compoundNameOnly), (70, true));
    });
  });

  group('con số là lượng của chất: không đánh dấu', () {
    for (final (row, id, amount) in [
      ('Magnesium (as magnesium oxide) 250 mg', 'magnesium', 250.0),
      ('Magnesium (from magnesium oxide - heavy) 57 mg', 'magnesium', 57.0),
      ('Magnesium (from 2,000 mg magnesium L-threonate) 144 mg', 'magnesium', 144.0),
      ('Zinc as zinc gluconate 15 mg', 'zinc', 15.0),
      ('Zinc 15 mg (as zinc gluconate)', 'zinc', 15.0),
      ('Zinc 15 mg (zinc gluconate)', 'zinc', 15.0),
      ('Zinc (zinc gluconate 105 mg) 15 mg', 'zinc', 15.0),
      ('Kẽm (dưới dạng kẽm gluconat) 10 mg', 'zinc', 10.0),
      ('Kẽm (dưới dạng kẽm gluconat 70 mg) 10 mg', 'zinc', 10.0),
      ('Kẽm dạng gluconat 10 mg', 'zinc', 10.0),
      ('Magie (từ magie oxid) 100 mg', 'magnesium', 100.0),
      ('Elemental Magnesium 200 mg (from magnesium oxide 330 mg)', 'magnesium', 200.0),
      ('Magnesium Oxide (elemental) 200 mg', 'magnesium', 200.0),
      ('Magnesium 200 mg', 'magnesium', 200.0),
      ('Magnesium Complex 400 mg', 'magnesium', 400.0),
      ('Antioxidant Zinc 10 mg', 'zinc', 10.0),
      ('Iodide 150 mcg', 'iodine', 150.0),
      ('Chloride (as potassium chloride) 72 mg', 'chloride', 72.0),
      ('Zinc (with vitamin C ascorbate) 10 mg', 'zinc', 10.0),
      // Chữ "as", "from" OCR đọc sai hay đọc dính.
      ('Magnesium (trom Magnesium Oxide) 50 mg', 'magnesium', 50.0),
      ('Magnesium (rom Coral Minerals) 50 mg', 'magnesium', 50.0),
      ('Selenium (fas Selenomethionine) 70 mcg', 'selenium', 70.0),
      ('Selenium (ļas Selenomethionine) 70 mcg', 'selenium', 70.0),
      ('Potassium (asPotassium Gluconate) 99 mg', 'potassium', 99.0),
      // Chữ có "oxid" mà không phải oxit.
      ('Glutathione peroxidase. Selenium 55 mcg', 'selenium', 55.0),
      ('Superoxide dismutase, Zinc 10 mg', 'zinc', 10.0),
      ('Yeast-free Selenium 200 mcg', 'selenium', 200.0),
      // Phần ghi kèm nói về cả hợp chất, về chất khác hay chỉ đổi đơn vị: giữ lượng của chất.
      ('Zinc 10 mg (equivalent to 70 mg zinc gluconate)', 'zinc', 10.0),
      ('Magnesium 200 mg (equivalent to 100 mg magnesium per capsule)', 'magnesium', 200.0),
      ('Zinc 10 mg (equivalent to 70 mg zinc complex)', 'zinc', 10.0),
      ('Iodine 3 mg (equivalent to 3,000 mcg)', 'iodine', 3.0),
      ('Magnesium 100 mg (magnesium 50 mg per capsule)', 'magnesium', 100.0),
      ('Magnesium 200 mg (100 mg elemental magnesium per capsule)', 'magnesium', 200.0),
      ('Magie 200 mg (100 mg magie nguyên tố mỗi viên)', 'magnesium', 200.0),
      ('Canxi từ san hô 500 mg', 'calcium', 500.0),
    ]) {
      test(row, () {
        final p = _one([row]);
        expect((p.nutrientId, p.amount, p.compoundNameOnly), (id, amount, false));
        expect(p.compoundKind, CompoundKind.elemental);
      });
    }

    test('tên hợp chất nằm trong ngoặc "(as/from …" mở từ hàng trên', () {
      for (final (rows, id, amount) in [
        (
          ['Potassium (from EDTA dipotassium magnesium salt', 'dihydrate, potassium bicarbonate) 390 mg 8%'],
          'potassium',
          390.0,
        ),
        (['Copper (as', 'Copper citrate) 0.2 mg'], 'copper', 0.2),
        (['Magnesium (from', 'Magnesium Oxide, Magnesium Citrate) 33 mg'], 'magnesium', 33.0),
        // Ngoặc mở đọc thành chữ l.
        (['Potassium las Potassium Bicarbonate,', 'Potassium Chloride) 150 mg'], 'potassium', 150.0),
      ]) {
        final p = _one(rows);
        expect((p.nutrientId, p.amount, p.compoundNameOnly), (id, amount, false), reason: '$rows');
      }
      // Ngoặc ở hàng trên không có "as", "from": chưa rõ như khi in cùng hàng.
      expect(_one(['Zinc (', 'zinc gluconate) 15 mg']).compoundNameOnly, isTrue);
    });

    test('tên hợp chất của cột bên cạnh không tính cho dòng này', () {
      // Nhãn 317393: hai cột bị ghép, tên sắt đọc hỏng.
      final p = _one(['|bn sfeus fumarate) 1 mg 6% Molybdenum 10 mcg']);
      expect((p.nutrientId, p.amount, p.compoundNameOnly), ('molybdenum', 10, false));
      expect(_one(['Serving lactating women Zinc (as zinc citrate) 15 mg']).compoundNameOnly, isFalse);
    });

    test('canxi, sắt có tỷ lệ trong gói và bo, vanadi: cách tính như trước', () {
      final stated = _one(['Calcium 500 mg (equivalent to 1250 mg calcium carbonate)']);
      expect((stated.amount, stated.compoundKind, stated.compoundNameOnly), (500, CompoundKind.unknown, false));
      final calcium = _one(['Calcium carbonate 1250 mg']);
      expect(
        (calcium.form, calcium.compoundKind, calcium.compoundNameOnly),
        ('calcium_carbonate', CompoundKind.compound, false),
      );
      final iron = _one(['Iron (ferrous fumarate) 100 mg']);
      expect((iron.compoundKind, iron.compoundNameOnly), (CompoundKind.unknown, false));
      final boron = _one(['Boron Citrate 200 mg']);
      expect((boron.compoundKind, boron.compoundNameOnly), (CompoundKind.unknown, false));
    });

    test('vitamin không thuộc quy tắc này', () {
      expect(_one(['Vitamin C (calcium ascorbate) 500 mg']).compoundNameOnly, isFalse);
      expect(_one(['Thiamine mononitrate 5 mg']).compoundNameOnly, isFalse);
    });
  });

  group('hợp chất khác có tên gần giống hợp chất có tỷ lệ trong gói', () {
    test('sắt glycinat không phải sắt gluconat: giữ số trên nhãn, dòng cần kiểm', () {
      for (final row in [
        'Iron Glycinate 25 mg',
        'Ferrous Glycinate 25 mg',
        'Ferric Glycinate 25 mg',
        'Ferrous Bis-Glycinate 25 mg',
        'Iron Bisglycinate 25 mg',
        'Sắt glycinate 25 mg',
        // "Glycinate" mà ảnh nhãn mẫu đọc sai.
        'Iron Glvcinate 25 mg',
        'Iron Glycnate 25 mg',
        'Iron Glcinate 25 mg',
      ]) {
        final p = _one([row]);
        expect((p.nutrientId, p.amount, p.form), ('iron', 25, NutrientForm.unknown), reason: row);
        expect((p.compoundKind, p.compoundNameOnly), (CompoundKind.elemental, true), reason: row);
      }
    });

    test('ghi là nguồn của chất: lượng giữ nguyên, không mang tên dạng khác', () {
      for (final (row, id, amount, labelForm) in [
        ('Iron (as Iron Glycinate) 18 mg', 'iron', 18, 'Iron Glycinate'),
        ('Iron (as Ferrous Bis-Glycinate Chelate) 18 mg', 'iron', 18, 'Ferrous Bis-Glycinate Chelate'),
        ('Iron (as Sumalate) 18 mg', 'iron', 18, 'Sumalate'),
        ('Iron Glycinate 125 mg (providing 25 mg elemental iron)', 'iron', 25, 'Iron Glycinate'),
        ('Calcium (as Calcium Nitrate) 200 mg', 'calcium', 200, 'Calcium Nitrate'),
      ]) {
        final p = _one([row]);
        expect((p.nutrientId, p.amount, p.labelForm), (id, amount, labelForm), reason: row);
        expect(
          (p.form, p.compoundKind, p.compoundNameOnly),
          (NutrientForm.unknown, CompoundKind.elemental, false),
          reason: row,
        );
      }
    });

    test('tên có tỷ lệ mà ảnh đọc sai vài chữ thì vẫn nhận', () {
      for (final (row, form) in [
        ('Ferrous Giuconate 240 mg', 'ferrous_gluconate'),
        ('Ferrous Guconate 240 mg', 'ferrous_gluconate'),
        ('Ferrous Guconato 240 mg', 'ferrous_gluconate'),
        ('Ferrous Gluconale 240 mg', 'ferrous_gluconate'),
        ('Ferrous Tumarate 100 mg', 'ferrous_fumarate'),
        ('Ferrous Fumerate 100 mg', 'ferrous_fumarate'),
        ('Calcium itrate 950 mg', 'calcium_citrate'),
        ('Calcium Citate 950 mg', 'calcium_citrate'),
      ]) {
        final p = _one([row]);
        expect((p.form, p.compoundKind, p.compoundNameOnly), (form, CompoundKind.compound, false), reason: row);
      }
    });
  });
}
