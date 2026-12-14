import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/domain/label_ocr/label_table_builder.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

/// Dòng OCR dựng tay: chữ bắt đầu ở (x, y) trên nhãn phẳng, cao [h], mỗi ký tự rộng 0,5h, rồi cả nhãn xoay [deg] độ
/// quanh gốc tọa độ (như ảnh chụp nghiêng). Từ cách nhau một ký tự; hộp từ là hộp thẳng của ảnh (như ML Kit).
OcrTextLine _line(String text, double x, double y, {double h = 20, double deg = 0}) {
  final a = deg * math.pi / 180;
  OcrPoint rot(double px, double py) =>
      OcrPoint(px * math.cos(a) - py * math.sin(a), px * math.sin(a) + py * math.cos(a));
  final cw = h * 0.5;
  final words = <OcrWord>[];
  var cx = x;
  for (final w in text.split(' ')) {
    final ww = w.length * cw;
    words.add(OcrWord(w, OcrBox.ofPoints([rot(cx, y), rot(cx + ww, y), rot(cx + ww, y + h), rot(cx, y + h)])));
    cx += ww + cw;
  }
  final r = cx - cw;
  return OcrTextLine(text: text, corners: [rot(x, y), rot(r, y), rot(r, y + h), rot(x, y + h)], words: words);
}

List<String> _rows(List<OcrTextLine> lines) => LabelTableBuilder.buildLines(OcrPage(lines));

void main() {
  group('LabelTableBuilder', () {
    test('ảnh nghiêng 4°: hai hàng sát nhau không dính (lỗi B12 nhận số của biotin)', () {
      // Bảng một cột: tên ở x=0, lượng ở x=600, mỗi hàng cách 26 px. Nghiêng 4° thì cuối hàng trên thấp ngang đầu
      // hàng dưới, gom theo tọa độ dọc của ảnh chưa xoay sẽ ghép sai.
      const deg = 4.0;
      final lines = [
        _line('Supplement Facts', 0, 0, h: 40, deg: deg),
        _line('Vitamin B12 (as methylcobalamin)', 0, 60, deg: deg),
        _line('12 mcg', 600, 60, deg: deg),
        _line('500%', 720, 60, deg: deg),
        _line('Biotin (as d-biotin)', 0, 86, deg: deg),
        _line('300 mcg', 600, 86, deg: deg),
        _line('1000%', 720, 86, deg: deg),
        _line('Daily Value not established.', 0, 120, deg: deg),
      ];
      final rows = _rows(lines);
      expect(rows, contains('Vitamin B12 (as methylcobalamin) 12 mcg 500%'));
      expect(rows, contains('Biotin (as d-biotin) 300 mcg 1000%'));
      final parsed = SupplementLabelParser.parsePackage(rows).ingredients;
      expect([for (final p in parsed) (p.nutrientId, p.amount)], containsAll([('vitB12', 12.0), ('biotin', 300.0)]));
    });

    test('bảng rộng hơn tiêu đề: tên chất cột phải dính số % vẫn trong bảng', () {
      final rows = _rows([
        _line('Supplement Facts', 0, 0, h: 40),
        _line('Vitamin A', 0, 60),
        _line('3500 IU 70% Niacin', 200, 60),
        _line('16 mg', 420, 60),
        _line('80% Magnesium', 500, 60),
        _line('120 mg 30%', 800, 60),
        _line('Daily Value not established.', 0, 100),
      ]);
      expect(rows, contains('Vitamin A 3500 IU 70% Niacin 16 mg 80% Magnesium 120 mg 30%'));
    });

    test('bảng hai cột rộng hơn tiêu đề: tên chất cột phải đứng trước lượng vẫn trong bảng', () {
      final rows = _rows([
        _line('Supplement Facts', 0, 0, h: 40),
        _line('Vitamin A (as beta carotene)', 0, 60),
        _line('900 mcg', 300, 60),
        _line('Calcium (as citrate)', 420, 60),
        _line('200 mg', 650, 60),
        _line('Vitamin C (as ascorbic acid)', 0, 90),
        _line('70 mg', 300, 90),
        _line('Iron (as glycinate)', 420, 90),
        _line('..27 mg', 650, 90),
        _line('Daily Value not established.', 0, 130),
      ]);
      expect(rows, contains(allOf(contains('Calcium (as citrate)'), contains('200 mg'))));
      expect(rows, contains(allOf(contains('Iron (as glycinate)'), contains('27 mg'))));
    });

    test('chú thích cuối cột phải không kết thúc cột trái', () {
      final rows = _rows([
        _line('Supplement Facts', 0, 0, h: 40),
        _line('Vitamin A', 0, 60),
        _line('900 mcg', 200, 60),
        _line('Zinc', 400, 60),
        _line('11 mg', 600, 60),
        _line('Vitamin C', 0, 90),
        _line('70 mg', 200, 90),
        _line('* Daily Value not established', 400, 90),
        _line('Folate', 0, 120),
        _line('400 mcg', 200, 120),
        _line('Biotin', 0, 150),
        _line('30 mcg', 200, 150),
        _line('Keep out of reach of children', 400, 400),
      ]);
      expect(rows, containsAll(['Folate 400 mcg', 'Biotin 30 mcg']));
      expect(rows.where((r) => r.contains('Keep out')), isEmpty);
    });

    test('chữ mặt bên ngoài khung bảng bị bỏ', () {
      final lines = [
        _line('Zinc may support a healthy immune', -900, 80),
        _line('Supplement Facts', 0, 0, h: 40),
        _line('Zinc (as zinc citrate)', 0, 80),
        _line('10 mg', 400, 80),
        _line('Selenium (as selenomethionine)', 0, 110),
        _line('55 mcg', 400, 110),
        _line('Daily Value not established.', 0, 140),
        _line('Take 1 capsule daily with 10 mg food', 0, 400),
      ];
      final rows = _rows(lines);
      expect(rows, contains('Zinc (as zinc citrate) 10 mg'));
      expect(rows.where((r) => r.contains('immune')), isEmpty);
      expect(rows.where((r) => r.contains('Take 1')), isEmpty, reason: 'dưới chú thích cuối bảng');
    });

    test('bảng hai cột: đọc hết cột trái rồi cột phải, không nối ngang', () {
      // Tiêu đề bảng hai cột trải hết bề ngang hai cột.
      final lines = [
        _line('Supplement Facts', 0, -120, h: 140),
        _line('Vitamin A (as retinyl palmitate)', 0, 60),
        _line('450 mcg RAE', 380, 60),
        _line('Iodine (as potassium iodide)', 600, 60),
        _line('150 mcg', 960, 60),
        _line('Vitamin C (as ascorbic acid)', 0, 90),
        _line('90 mg', 380, 90),
        _line('Zinc (as zinc oxide)', 600, 90),
        _line('11 mg', 960, 90),
        _line('Vitamin D3 (as cholecalciferol)', 0, 120),
        _line('20 mcg', 380, 120),
        _line('Selenium (as sodium selenate)', 600, 120),
        _line('55 mcg', 960, 120),
        _line('Daily Value not established.', 0, 160),
      ];
      final rows = _rows(lines);
      expect(rows, contains('Vitamin A (as retinyl palmitate) 450 mcg RAE'));
      expect(rows, contains('Iodine (as potassium iodide) 150 mcg'));
      expect(rows, contains('Zinc (as zinc oxide) 11 mg'));
      expect(
        rows.indexOf('Vitamin D3 (as cholecalciferol) 20 mcg'),
        lessThan(rows.indexOf('Iodine (as potassium iodide) 150 mcg')),
      );
      final parsed = SupplementLabelParser.parsePackage(rows).ingredients;
      expect([for (final p in parsed) (p.nutrientId, p.amount)], containsAll([('iodine', 150.0), ('zinc', 11.0)]));
    });

    test('bảng một cột có khoảng trống giữa tên và số không bị tách thành hai cột', () {
      final lines = [
        _line('Supplement Facts', 0, 0, h: 40),
        for (final (i, (n, a)) in [
          ('Calcium', '123 mg'),
          ('Magnesium', '50 mg'),
          ('Zinc', '5 mg'),
          ('Copper', '1 mg'),
          ('Manganese', '2 mg'),
          ('Chromium', '45 mcg'),
        ].indexed) ...[_line(n, 0, 60.0 + 30 * i), _line(a, 500, 60.0 + 30 * i)],
      ];
      expect(_rows(lines), containsAll(['Calcium 123 mg', 'Chromium 45 mcg']));
    });

    test('lượng xuống hàng riêng thì ghép vào tên ở trên; tên xuống dòng "(as …)" ghép vào tên', () {
      final lines = [
        _line('Supplement Facts', 0, 0, h: 40),
        _line('Folate', 0, 60),
        _line('(as L-5-MTHF)', 0, 84),
        _line('680 mcg DFE', 400, 84),
        _line('Vitamin K2', 0, 120),
        _line('100 mcg', 30, 144),
      ];
      final rows = _rows(lines);
      expect(rows, contains('Folate (as L-5-MTHF) 680 mcg DFE'));
      expect(rows, contains('Vitamin K2 100 mcg'));
    });

    test('tiêu đề in giãn bị OCR tách đôi vẫn nhận ra', () {
      final lines = [
        _line('Lorem ipsum side panel text', -700, 70),
        _line('Sup p le m en t', 0, 0, h: 40),
        _line('FactS', 300, 0, h: 40),
        _line('Iron (as ferrous bisglycinate)', 0, 70),
        _line('18 mg', 420, 70),
      ];
      final rows = _rows(lines);
      expect(rows, contains('Iron (as ferrous bisglycinate) 18 mg'));
      expect(rows.where((r) => r.contains('Lorem')), isEmpty);
    });

    test('bảng in xoay 90° so với mặt trước nhiều chữ hơn: xoay theo tiêu đề bảng', () {
      final lines = [
        for (var i = 0; i < 8; i++) _line('Front panel directions and warnings line $i', 2000, 100.0 + 30 * i),
        _line('Supplement Facts', 0, 0, h: 30, deg: -90),
        _line('Serving Size 1 Drop', 0, 40, deg: -90),
        _line('Vitamin D', 0, 80, deg: -90),
        _line('25 mcg', 260, 80, deg: -90),
        _line('125%', 400, 80, deg: -90),
        _line('Daily Value not established.', 0, 120, deg: -90),
      ];
      final rows = _rows(lines);
      expect(rows, contains('Vitamin D 25 mcg 125%'));
      expect(rows.where((r) => r.contains('Front panel')), isEmpty);
    });

    test('không có tiêu đề: dùng cả ảnh', () {
      final lines = [_line('Vitamin C', 0, 0), _line('500 mg', 300, 0)];
      expect(_rows(lines), ['Vitamin C 500 mg']);
    });

    test('nhận tiêu đề', () {
      expect(LabelTableBuilder.isHeader('Supplement Facts'), isTrue);
      expect(LabelTableBuilder.isHeader('Supplemernt Facts'), isTrue);
      expect(LabelTableBuilder.isHeader('Nutrition Facts'), isTrue);
      expect(LabelTableBuilder.isHeader('Dietary Supplement'), isFalse);
      expect(LabelTableBuilder.isHeader('Supplement'), isFalse);
    });
  });

  group('OcrPage JSON', () {
    test('ghi rồi đọc lại giữ chữ, góc, từ', () {
      final page = OcrPage([_line('Zinc 10 mg', 1.25, 2)]);
      final back = OcrPage.fromJson(page.toJson());
      expect(back.lines.single.text, 'Zinc 10 mg');
      expect(back.lines.single.words.map((w) => w.text), ['Zinc', '10', 'mg']);
      expect(back.lines.single.corners.first.x, closeTo(1.3, 0.051));
    });
  });

  group('LabelTableBuilder.tableRegion', () {
    test('quanh khung bảng, nới lề, bỏ chữ mặt bên; chiều cao chữ trung vị trong bảng', () {
      final region = LabelTableBuilder.tableRegion(
        OcrPage([
          _line('Keep out of reach of children and pets at all times', 1400, 0),
          _line('Supplement Facts', 0, 0, h: 40),
          _line('Vitamin C', 0, 60),
          _line('90 mg', 400, 60),
          _line('Zinc', 0, 90),
          _line('11 mg', 400, 90),
          _line('Daily Value not established.', 0, 120),
        ]),
      )!;
      expect(region.textHeight, 20);
      // Khung: x 0..~450, y 0..140. Lề trái 2h, trên 1h, dưới 3h; phải nới nửa bề ngang khung.
      expect(region.box.left, closeTo(-40, 0.1));
      expect(region.box.top, closeTo(-20, 0.1));
      expect(region.box.bottom, closeTo(200, 0.1));
      expect(region.box.right, greaterThan(600));
      expect(region.box.right, lessThan(1400));
    });

    test('ảnh nghiêng: hộp trả về theo tọa độ ảnh gốc, vẫn chứa cả bảng', () {
      const deg = 5.0;
      final lines = [
        _line('Supplement Facts', 0, 0, h: 40, deg: deg),
        _line('Vitamin C', 0, 60, deg: deg),
        _line('90 mg', 400, 60, deg: deg),
        _line('Daily Value not established.', 0, 100, deg: deg),
      ];
      final box = LabelTableBuilder.tableRegion(OcrPage(lines))!.box;
      for (final l in lines) {
        for (final c in l.corners) {
          expect(c.x, inInclusiveRange(box.left, box.right));
          expect(c.y, inInclusiveRange(box.top, box.bottom));
        }
      }
    });

    test('không có tiêu đề bảng: quanh mọi chữ; quá ít chữ: null', () {
      final region = LabelTableBuilder.tableRegion(
        OcrPage([_line('Vitamin C 90 mg', 100, 100), _line('Zinc 11 mg', 100, 130), _line('Iron 8 mg', 100, 160)]),
      )!;
      expect(region.box.left, closeTo(60, 0.1));
      expect(region.box.top, closeTo(80, 0.1));
      expect(LabelTableBuilder.tableRegion(OcrPage([_line('Zinc 11 mg', 0, 0)])), isNull);
    });
  });
}
