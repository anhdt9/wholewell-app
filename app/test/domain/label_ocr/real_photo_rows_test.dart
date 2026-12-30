/// Các hàng chữ OCR đọc ra từ ảnh chụp thật (30/12/2026): lọ cong, có vệt lóa, nhãn hai cột, bảng in thành đoạn văn, nhãn
/// song ngữ. Chỉ chép hàng chữ OCR, không có ảnh.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

ParsedIngredientLine _row(List<String> rows, String nutrientId) =>
    SupplementLabelParser.parseLines(rows).singleWhere((p) => p.nutrientId == nutrientId);

(double?, LabelUnit?) _amount(List<String> rows, String nutrientId) {
  final p = _row(rows, nutrientId);
  return (p.amount, p.unit);
}

void main() {
  group('Nhãn hai cột: số % của cột bên trái dính đầu hàng', () {
    test('không cản nhận tên chất', () {
      expect(_amount(['125% Chloride 72 mg 3%'], 'chloride'), (72, LabelUnit.mg));
      expect(_amount(['15%% Vanadium 10 mcg'], 'vanadium'), (10, LabelUnit.ug));
    });
    test('đơn vị đọc hỏng, không có số % theo sau: ra dòng chưa có lượng, không mất chất', () {
      final p = _row(['50% Selenium 55 m'], 'selenium');
      expect(p.amount, isNull);
    });
    test('"(29% as beta-carotene)" vẫn là phần nêu dạng', () {
      final lines = SupplementLabelParser.parseLines(['Vitamin A 1050 mcg 117%', '29% as Beta-Carotene']);
      expect(lines.where((p) => p.nutrientId == 'vitA'), hasLength(1));
    });
  });

  group('Số và đơn vị đọc hỏng', () {
    test('"10G mg" là 100 mg, cần kiểm; không phải 10 g', () {
      final p = _row(['Magnesium 10G mg 249%'], 'magnesium');
      expect((p.amount, p.unit, p.rowUncertain), (100, LabelUnit.mg, true));
    });
    test('"mcg" đọc thành "mg": màn Xác nhận nhắc kiểm lại đơn vị mg/µg', () {
      final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
      bool warns(String row) {
        final p = _row([row], 'vanadium');
        return SupplementIngredientHelper.checkSanity(
          pack,
          profile: null,
          nutrientId: p.nutrientId,
          form: p.form,
          amount: p.amount,
          unit: p.unit,
          isCompound: false,
        ).sanity.hasWarning;
      }

      expect(warns('15%% Vanadium 10 mg'), isTrue);
      expect(warns('Vanadium 10 mcg'), isFalse);
    });
    test('"micrograms" mất hay thừa chữ', () {
      for (final u in ['micogams', 'micograms', 'icrograms', 'C ograms', 'n ograms', 'mi ograms']) {
        final p = _row(['Folic acid 100 $u'], 'folicAcid');
        expect((p.amount, p.unit, p.rowUncertain), (100, LabelUnit.ug, true), reason: u);
      }
      expect(_row(['Folic acid 100 micrograms'], 'folicAcid').rowUncertain, isFalse);
    });
    test('kilogram, milligram không thành microgram', () {
      expect(SupplementLabelParser.parseLines(['Iron 18 kilograms']).where((p) => p.amount != null), isEmpty);
      expect(_amount(['Iron 18 milligrams'], 'iron'), (18, LabelUnit.mg));
    });
    test('"25my", "1.4n9" là mg, cần kiểm', () {
      final c = _row(['Ascorbic acid (Vtamin (| 25my'], 'vitC');
      expect((c.amount, c.unit, c.rowUncertain, c.labelForm), (25, LabelUnit.mg, true, null));
      final z = _row(['Zinc (as Zinc oxide) 1.4n9'], 'zinc');
      expect((z.amount, z.unit, z.rowUncertain), (1.4, LabelUnit.mg, true));
    });
    test('lượng IU không gán cho chất không tính bằng IU', () {
      final lines = SupplementLabelParser.parseLines(['Vtamin E) 3 IU, ,lodine (as Potassium iodide)O mi ograms,']);
      final e = lines.singleWhere((p) => p.nutrientId == 'vitE');
      expect((e.amount, e.unit), (3, LabelUnit.iu));
      expect(lines.singleWhere((p) => p.nutrientId == 'iodine').amount, isNull);
    });
  });

  group('Bảng in thành đoạn văn', () {
    test('tên và phần nguồn ở hàng trên, lượng ở hàng dưới', () {
      final lines = SupplementLabelParser.parseLines([
        'Iron (as Ferrous fumarate) 1.9 mg, Manganese (as',
        'Vnganese sulfate monohydrate) 1 mg, Biotin 30 micrograms, Chromium (as Chromic chloride',
        'Techydrste) 5 micrograms, Magnesium (as Heavy magnesium oxide) 42 mg.',
      ]);
      expect(
        {for (final p in lines) p.nutrientId: (p.amount, p.unit)},
        {
          'iron': (1.9, LabelUnit.mg),
          'manganese': (1.0, LabelUnit.mg),
          'biotin': (30.0, LabelUnit.ug),
          'chromium': (5.0, LabelUnit.ug),
          'magnesium': (42.0, LabelUnit.mg),
        },
      );
    });
    test('phần nguồn ở hàng trên đã đóng ngoặc: lượng hàng dưới là của chất khác', () {
      final lines = SupplementLabelParser.parseLines(['Thiamin (as thiamine mononitrate)', 'arinamde) 20mg 125%']);
      expect(lines.where((p) => p.nutrientId == 'thiamin' && p.amount == 20), isEmpty);
    });
    test('"equiv. to": lấy lượng vitamin, không lấy khối lượng muối', () {
      final lines = SupplementLabelParser.parseLines([
        'Calcium pantothenate 2.18 mg, equiv. to pantothenic acid (Vitamin B5) 2 mg, Pyridoxine hydrochloride',
        '700 micrograms equiv. to Pyridoxine (Vitamin B6) 600 micrograms, Retinol acetate 258.7 micrograms equiv.',
        'to Vitamin A 225 micrograms RE, Folic acid 100 micrograms',
      ]);
      (double?, LabelUnit?) of(String id) {
        final p = lines.singleWhere((p) => p.nutrientId == id);
        return (p.amount, p.unit);
      }

      expect(of('pantothenic'), (2, LabelUnit.mg));
      expect(of('vitB6'), (600, LabelUnit.ug));
      expect(of('vitA'), (225, LabelUnit.ug));
      expect(of('folicAcid'), (100, LabelUnit.ug));
      expect(lines.map((p) => p.labelForm ?? ''), everyElement(isNot(contains('equiv'))));
    });
    test('đoạn mất lượng ra dòng chưa có lượng', () {
      final lines = SupplementLabelParser.parseLines(['Zinc (as Zinc oxide) 1.4 mg, Copper (as Cupric oxide']);
      final p = lines.singleWhere((p) => p.nutrientId == 'copper');
      expect((p.amount, p.labelForm), (null, 'Cupric oxide'));
    });
  });

  test('câu cảnh báo quá liều không phải thành phần', () {
    for (final warning in [
      'or pharmacist. When taken in excess of 3000 micrograms retinol',
      'or pharmacist. When taken in excess s of 3000 micrograms retinol',
      'Do not take more than 3000 mcg vitamin A',
      'Không dùng vượt quá 3000 mcg vitamin A',
    ]) {
      expect(SupplementLabelParser.parseLines([warning]).where((p) => p.amount == 3000), isEmpty, reason: warning);
    }
  });

  group('Dạng chất trên nhãn Canada ngắt hai hàng', () {
    test('giữ đủ hai dạng, bỏ chữ của cột bên cạnh', () {
      final p = _row([
        'Magnesium (magnesium bisglycinate, A factor in the',
        'magnesium oxide),.. .200 mg Recommende',
      ], 'magnesium');
      expect((p.amount, p.unit), (200, LabelUnit.mg));
      expect(p.labelForm, 'magnesium bisglycinate, magnesium oxide');
    });
  });

  group('Một hàng đọc hai lần', () {
    test('chữ khác một, hai chữ cái: một dòng', () {
      expect(SupplementLabelParser.parseLines(['Vtamin E) 3 IU', 'Ntamin E) 3 IU']), hasLength(1));
    });
    test('D2 và D3, hay hai dạng khác nhau: hai dòng', () {
      expect(SupplementLabelParser.parseLines(['Vitamin D2 10 mcg', 'Vitamin D3 10 mcg']), hasLength(2));
      expect(
        SupplementLabelParser.parseLines(['Magnesium glycinate 100 mg', 'Magnesium gluconate 100 mg']),
        hasLength(2),
      );
    });
    test('hàng mất chữ cái của vitamin: bỏ khi trùng dòng đã đọc, không thì vào mục Chưa nhận ra', () {
      final both = SupplementLabelParser.parsePackage([
        'Vtamin 25 mcg (1000 IU) 125%',
        'Vianin D 25 mcg (1000 IU) 125%',
      ]);
      expect(both.ingredients.single.nutrientId, 'vitD');
      expect(both.unrecognized, isEmpty);
      final alone = SupplementLabelParser.parsePackage(['Vtamin 25 mcg 125%']);
      expect(alone.ingredients, isEmpty);
      expect(alone.unrecognized.single.amount, 25);
    });
  });
}
