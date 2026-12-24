import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/domain/label_ocr/label_table_builder.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import 'bent_label.dart';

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

/// Dòng OCR thật chép từ kết quả ML Kit: chữ, bốn góc (x, y nối tiếp), hộp từng từ (trái, trên, phải, dưới).
OcrTextLine _real(String text, List<double> corners, List<List<double>> boxes) {
  final words = text.split(' ');
  return OcrTextLine(
    text: text,
    corners: [for (var i = 0; i < 8; i += 2) OcrPoint(corners[i], corners[i + 1])],
    words: [for (final (i, b) in boxes.indexed) OcrWord(words[i], OcrBox(b[0], b[1], b[2], b[3]))],
  );
}

/// Bảng một cột tên ở x=0, lượng ở x=620, số % ở x=760, hàng cách nhau 28 px (chữ cao 20); cong theo [dy].
List<OcrTextLine> _bentTable(double Function(double x) dy) => [
  for (final l in [
    _line('Supplement Facts', 0, 0, h: 40),
    _line('Serving Size 1 Tablet', 0, 60),
    _line('Amount Per Serving', 0, 90),
    for (final (i, r) in _bentRows.indexed) ...[
      _line(r.$1, 0, 130 + 28.0 * i),
      _line(r.$2, 620, 130 + 28.0 * i),
      _line(r.$3, 760, 130 + 28.0 * i),
    ],
    _line('Daily Value not established.', 0, 310),
  ])
    movedLine(l, (p) => OcrPoint(p.x, p.y + dy(p.x))),
];

const _bentRows = [
  ('Vitamin C (as ascorbic acid)', '90 mg', '100%'),
  ('Calcium (as calcium carbonate)', '260 mg', '20%'),
  ('Magnesium (as magnesium oxide)', '133 mg', '32%'),
  ('Zinc (as zinc sulfate)', '5 mg', '45%'),
  ('Copper (as copper gluconate)', '2 mg', '222%'),
  ('Iron (as ferrous fumarate)', '18 mg', '101%'),
];

void main() {
  group('LabelTableBuilder', () {
    test('ảnh chụp có phối cảnh (tọa độ OCR thật, nhãn DSLD 56187): mỗi tên nhận đúng lượng của hàng mình', () {
      // Tên nghiêng khoảng 6°, cột số khoảng 10°: gom theo đáy chữ thì mỗi tên nhận lượng của hàng ngay dưới.
      final rows = LabelTableBuilder.build(OcrPage(_perspective56187));
      const truth = {
        'Magnesium': '250 mg',
        'Zinc': '15 mg',
        'Selenium': '200 mcg',
        'Copper': '2 mg',
        'Manganese': '10 mg',
        'Chromium': '200 mcg',
      };
      for (final MapEntry(key: name, value: amount) in truth.entries) {
        final row = rows.firstWhere((r) => r.text.startsWith(name));
        expect(row.text, contains(' $amount'));
        expect(row.uncertain, isFalse, reason: row.text);
      }
    });

    test('nhãn dán quanh lọ (tọa độ OCR thật, nhãn DSLD 273642): magie không nhận 5 mg của kẽm', () {
      // Tên chất võng xuống, cột số vểnh lên khoảng một hàng rưỡi so với đầu hàng.
      final rows = LabelTableBuilder.build(OcrPage(_bottle273642));
      expect(rows.where((r) => r.uncertain), isEmpty);
      final parsed = SupplementLabelParser.parsePackage([for (final r in rows) r.text]).ingredients;
      expect([
        for (final p in parsed) (p.nutrientId, p.amount),
      ], containsAll([('calcium', 333.0), ('magnesium', 133.0), ('zinc', 5.0)]));
    });

    for (final (name, dy) in <(String, double Function(double))>[
      ('cột số vểnh lên', (x) => -45 * math.pow(x / 800, 2).toDouble()),
      ('cột số võng xuống', (x) => 45 * math.pow(x / 800, 2).toDouble()),
      ('giữa bảng võng xuống', (x) => 60 * (1 - math.pow((x - 400) / 400, 2)).toDouble()),
      ('nghiêng thêm', (x) => 0.08 * x),
    ]) {
      test('bảng cong, $name quá một hàng: mỗi tên nhận đúng lượng, hộp hàng vẫn theo ảnh', () {
        final lines = _bentTable(dy);
        final rows = LabelTableBuilder.build(OcrPage(lines));
        for (final (label, amount, percent) in _bentRows) {
          final row = rows.firstWhere((r) => r.text.startsWith(label), orElse: () => fail('mất hàng $label'));
          expect(row.text, '$label $amount $percent');
          expect(row.uncertain, isFalse, reason: row.text);
        }
        // Dải ảnh hàng cắt từ ảnh chưa nắn: hộp phải ôm cả tên lẫn số của hàng trên ảnh.
        final angle = LabelTableBuilder.angleOf(OcrPage(lines));
        OcrPoint upright(OcrPoint p) =>
            OcrPoint(p.x * math.cos(angle) + p.y * math.sin(angle), -p.x * math.sin(angle) + p.y * math.cos(angle));
        final zinc = rows.firstWhere((r) => r.text.startsWith('Zinc')).box;
        for (final l in lines.where((l) => l.text.startsWith('Zinc') || l.text == '5 mg' || l.text == '45%')) {
          for (final w in l.words) {
            final center = upright(OcrPoint(w.box.centerX, w.box.centerY));
            expect(center.x, inInclusiveRange(zinc.left, zinc.right));
            expect(center.y, inInclusiveRange(zinc.top + 8, zinc.bottom - 8));
          }
        }
      });
    }

    test('nhãn phẳng: lượng ngắn bị OCR báo nghiêng không làm lệch bảng', () {
      // ML Kit báo "30 mg" nghiêng 2-4° dù nhãn phẳng, vì đuôi chữ g thấp hơn các chữ số.
      final flat = _bentTable((x) => 0);
      final tilted = [
        for (final l in flat)
          l.text.endsWith('mg')
              ? OcrTextLine(
                  text: l.text,
                  corners: [
                    l.corners[0],
                    OcrPoint(l.corners[1].x, l.corners[1].y + 3),
                    OcrPoint(l.corners[2].x, l.corners[2].y + 3),
                    l.corners[3],
                  ],
                  words: [
                    l.words.first,
                    OcrWord(
                      'mg',
                      OcrBox(
                        l.words[1].box.left,
                        l.words[1].box.top + 3,
                        l.words[1].box.right,
                        l.words[1].box.bottom + 3,
                      ),
                    ),
                  ],
                )
              : l,
      ];
      expect(_rows(tilted), _rows(flat));
      expect(LabelTableBuilder.build(OcrPage(tilted)).where((r) => r.uncertain), isEmpty);
    });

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

/// Bảng của ảnh giống chụp (bản `photo`) nhãn DSLD 273642, dán quanh lọ, chép từ kết quả ML Kit.
final _bottle273642 = [
  _real(
    'Supplement Facts',
    [112, 184, 710, 91, 729, 214, 131, 307],
    [
      [121, 183, 540, 245],
      [575, 113, 720, 200],
    ],
  ),
  _real(
    'Sering Size:1 Tablet',
    [111, 237, 290, 259, 286, 288, 107, 266],
    [
      [107, 237, 164, 272],
      [165, 245, 229, 280],
      [224, 252, 290, 287],
    ],
  ),
  _real(
    'Amount Per Serving',
    [116, 280, 277, 305, 272, 331, 111, 306],
    [
      [111, 280, 173, 314],
      [169, 289, 202, 319],
      [202, 294, 277, 330],
    ],
  ),
  _real(
    '(from Calcium Carbonate)',
    [185, 325, 435, 334, 433, 367, 183, 358],
    [
      [184, 331, 236, 357],
      [240, 335, 316, 362],
      [332, 333, 434, 362],
    ],
  ),
  _real(
    'Magnesim (from Magnesium Oxide)',
    [129, 346, 465, 361, 462, 406, 126, 391],
    [
      [127, 346, 222, 393],
      [222, 366, 271, 394],
      [281, 365, 399, 398],
      [408, 361, 463, 391],
    ],
  ),
  _real(
    'nc (trom Zinc Sulfate)',
    [146, 382, 329, 404, 325, 429, 142, 407],
    [
      [142, 382, 166, 409],
      [165, 385, 209, 414],
      [215, 391, 252, 420],
      [261, 397, 329, 428],
    ],
  ),
  _real(
    '333 mg',
    [528, 316, 598, 300, 602, 320, 532, 336],
    [
      [528, 307, 568, 336],
      [572, 301, 602, 326],
    ],
  ),
  _real(
    '133 mg',
    [532, 347, 599, 331, 603, 350, 536, 366],
    [
      [532, 338, 570, 366],
      [574, 331, 603, 356],
    ],
  ),
  _real(
    '5 mg',
    [555, 374, 598, 358, 604, 376, 561, 392],
    [
      [555, 370, 574, 392],
      [571, 358, 604, 386],
    ],
  ),
  _real(
    '% Daiy lale',
    [624, 248, 696, 214, 705, 234, 633, 268],
    [
      [624, 246, 638, 268],
      [638, 227, 675, 261],
      [669, 214, 705, 246],
    ],
  ),
  _real(
    '265',
    [658, 273, 686, 257, 694, 272, 666, 288],
    [
      [658, 257, 694, 288],
    ],
  ),
  _real(
    '459',
    [657, 333, 681, 318, 690, 334, 666, 349],
    [
      [657, 318, 690, 349],
    ],
  ),
];

/// Vùng bảng của ảnh giống chụp (bản `pcs`) của nhãn DSLD 56187, chép từ kết quả ML Kit.
final _perspective56187 = [
  OcrTextLine(
    text: 'Magnesium (as Magnesium Oxide)',
    corners: [const OcrPoint(143, 792), const OcrPoint(560, 841), const OcrPoint(556, 874), const OcrPoint(139, 825)],
    words: [
      const OcrWord('Magnesium', OcrBox(139.0, 792.0, 280.0, 841.0)),
      const OcrWord('(as', OcrBox(282.0, 809.0, 328.0, 847.0)),
      const OcrWord('Magnesium', OcrBox(342.0, 816.0, 482.0, 865.0)),
      const OcrWord('Oxide)', OcrBox(489.0, 833.0, 560.0, 873.0)),
    ],
  ),
  OcrTextLine(
    text: 'Zinc (as Zinc Ascorbate)',
    corners: [const OcrPoint(136, 824), const OcrPoint(425, 857), const OcrPoint(421, 888), const OcrPoint(132, 855)],
    words: [
      const OcrWord('Zinc', OcrBox(132.0, 824.0, 185.0, 860.0)),
      const OcrWord('(as', OcrBox(191.0, 831.0, 229.0, 866.0)),
      const OcrWord('Zinc', OcrBox(234.0, 836.0, 293.0, 873.0)),
      const OcrWord('Ascorbate)', OcrBox(294.0, 843.0, 425.0, 888.0)),
    ],
  ),
  OcrTextLine(
    text: 'Selenium (as Selenium Amino Acid Complex)tt',
    corners: [const OcrPoint(146, 857), const OcrPoint(713, 926), const OcrPoint(708, 960), const OcrPoint(141, 891)],
    words: [
      const OcrWord('Selenium', OcrBox(141.0, 857.0, 246.0, 903.0)),
      const OcrWord('(as', OcrBox(251.0, 871.0, 292.0, 908.0)),
      const OcrWord('Selenium', OcrBox(304.0, 877.0, 417.0, 924.0)),
      const OcrWord('Amino', OcrBox(424.0, 892.0, 506.0, 934.0)),
      const OcrWord('Acid', OcrBox(503.0, 902.0, 561.0, 941.0)),
      const OcrWord('Complex)tt', OcrBox(572.0, 910.0, 713.0, 960.0)),
    ],
  ),
  OcrTextLine(
    text: 'Copper (as Copper Amino Acid Chelate)tt',
    corners: [const OcrPoint(125, 892), const OcrPoint(635, 948), const OcrPoint(631, 981), const OcrPoint(121, 925)],
    words: [
      const OcrWord('Copper', OcrBox(121.0, 892.0, 209.0, 934.0)),
      const OcrWord('(as', OcrBox(213.0, 902.0, 252.0, 938.0)),
      const OcrWord('Copper', OcrBox(259.0, 908.0, 348.0, 949.0)),
      const OcrWord('Amino', OcrBox(351.0, 918.0, 432.0, 959.0)),
      const OcrWord('Acid', OcrBox(437.0, 927.0, 493.0, 965.0)),
      const OcrWord('Chelate)tt', OcrBox(502.0, 935.0, 636.0, 981.0)),
    ],
  ),
  OcrTextLine(
    text: 'Manganese (as Manganese Amino Acid Chelate) tt',
    corners: [const OcrPoint(118, 925), const OcrPoint(736, 994), const OcrPoint(732, 1028), const OcrPoint(114, 959)],
    words: [
      const OcrWord('Manganese', OcrBox(114.0, 925.0, 254.0, 974.0)),
      const OcrWord('(as', OcrBox(262.0, 942.0, 299.0, 979.0)),
      const OcrWord('Manganese', OcrBox(307.0, 947.0, 450.0, 996.0)),
      const OcrWord('Amino', OcrBox(454.0, 964.0, 535.0, 1005.0)),
      const OcrWord('Acid', OcrBox(547.0, 974.0, 598.0, 1013.0)),
      const OcrWord('Chelate)', OcrBox(612.0, 982.0, 701.0, 1024.0)),
      const OcrWord('tt', OcrBox(705.0, 992.0, 735.0, 1028.0)),
    ],
  ),
  OcrTextLine(
    text: 'Chromium (as Chromium Amino Acid Chelate)tt',
    corners: [const OcrPoint(113, 956), const OcrPoint(702, 1023), const OcrPoint(698, 1057), const OcrPoint(109, 990)],
    words: [
      const OcrWord('Chromium', OcrBox(109.0, 956.0, 234.0, 1002.0)),
      const OcrWord('(as', OcrBox(241.0, 972.0, 279.0, 1007.0)),
      const OcrWord('Chromium', OcrBox(287.0, 977.0, 416.0, 1024.0)),
      const OcrWord('Amino', OcrBox(419.0, 992.0, 500.0, 1032.0)),
      const OcrWord('Acid', OcrBox(505.0, 1002.0, 561.0, 1040.0)),
      const OcrWord('Chelate)tt', OcrBox(568.0, 1009.0, 702.0, 1056.0)),
    ],
  ),
  OcrTextLine(
    text: 'Molybdenum (as Molybdenum Amino Acid Chelate)tt',
    corners: [
      const OcrPoint(122, 991),
      const OcrPoint(763, 1063),
      const OcrPoint(759, 1096),
      const OcrPoint(118, 1024),
    ],
    words: [
      const OcrWord('Molybdenum', OcrBox(118.0, 991.0, 267.0, 1040.0)),
      const OcrWord('(as', OcrBox(266.0, 1008.0, 313.0, 1044.0)),
      const OcrWord('Molybdenum', OcrBox(325.0, 1015.0, 481.0, 1064.0)),
      const OcrWord('Amino', OcrBox(486.0, 1033.0, 562.0, 1073.0)),
      const OcrWord('Acid', OcrBox(575.0, 1043.0, 618.0, 1080.0)),
      const OcrWord('Chelate)tt', OcrBox(637.0, 1050.0, 764.0, 1096.0)),
    ],
  ),
  OcrTextLine(
    text: '500 mg',
    corners: [const OcrPoint(899, 790), const OcrPoint(988, 807), const OcrPoint(982, 834), const OcrPoint(893, 817)],
    words: [
      const OcrWord('500', OcrBox(893.0, 791.0, 945.0, 826.0)),
      const OcrWord('mg', OcrBox(949.0, 801.0, 988.0, 834.0)),
    ],
  ),
  OcrTextLine(
    text: '10 mg',
    corners: [
      const OcrPoint(870, 1016),
      const OcrPoint(943, 1030),
      const OcrPoint(937, 1059),
      const OcrPoint(864, 1045),
    ],
    words: [
      const OcrWord('10', OcrBox(864.0, 1017.0, 901.0, 1051.0)),
      const OcrWord('mg', OcrBox(904.0, 1024.0, 943.0, 1059.0)),
    ],
  ),
  OcrTextLine(
    text: '150 mcg',
    corners: [const OcrPoint(873, 851), const OcrPoint(976, 872), const OcrPoint(969, 901), const OcrPoint(866, 880)],
    words: [
      const OcrWord('150', OcrBox(866.0, 852.0, 921.0, 890.0)),
      const OcrWord('mcg', OcrBox(922.0, 863.0, 976.0, 902.0)),
    ],
  ),
  OcrTextLine(
    text: '250 mg',
    corners: [const OcrPoint(880, 885), const OcrPoint(971, 902), const OcrPoint(965, 930), const OcrPoint(874, 913)],
    words: [
      const OcrWord('250', OcrBox(874.0, 886.0, 926.0, 922.0)),
      const OcrWord('mg', OcrBox(930.0, 896.0, 971.0, 930.0)),
    ],
  ),
  OcrTextLine(
    text: '2 mg',
    corners: [const OcrPoint(893, 990), const OcrPoint(950, 999), const OcrPoint(945, 1026), const OcrPoint(888, 1017)],
    words: [
      const OcrWord('2', OcrBox(888.0, 991.0, 906.0, 1019.0)),
      const OcrWord('mg', OcrBox(911.0, 994.0, 950.0, 1025.0)),
    ],
  ),
  OcrTextLine(
    text: '200 mcg',
    corners: [
      const OcrPoint(836, 1043),
      const OcrPoint(938, 1063),
      const OcrPoint(932, 1092),
      const OcrPoint(830, 1072),
    ],
    words: [
      const OcrWord('200', OcrBox(830.0, 1043.0, 881.0, 1080.0)),
      const OcrWord('mcg', OcrBox(885.0, 1054.0, 938.0, 1092.0)),
    ],
  ),
  OcrTextLine(
    text: '18 mg',
    corners: [const OcrPoint(919, 825), const OcrPoint(983, 839), const OcrPoint(976, 868), const OcrPoint(912, 854)],
    words: [
      const OcrWord('18', OcrBox(912.0, 825.0, 951.0, 861.0)),
      const OcrWord('mg', OcrBox(943.0, 833.0, 983.0, 868.0)),
    ],
  ),
  OcrTextLine(
    text: '15 mg',
    corners: [const OcrPoint(890, 918), const OcrPoint(962, 935), const OcrPoint(955, 964), const OcrPoint(883, 947)],
    words: [
      const OcrWord('15', OcrBox(883.0, 918.0, 920.0, 954.0)),
      const OcrWord('mg', OcrBox(923.0, 928.0, 963.0, 963.0)),
    ],
  ),
  OcrTextLine(
    text: '200 mcg',
    corners: [const OcrPoint(851, 946), const OcrPoint(958, 966), const OcrPoint(952, 995), const OcrPoint(845, 975)],
    words: [
      const OcrWord('200', OcrBox(845.0, 946.0, 900.0, 984.0)),
      const OcrWord('mcg', OcrBox(896.0, 956.0, 957.0, 995.0)),
    ],
  ),
  OcrTextLine(
    text: '50%',
    corners: [
      const OcrPoint(1090, 818),
      const OcrPoint(1145, 827),
      const OcrPoint(1140, 854),
      const OcrPoint(1085, 845),
    ],
    words: [const OcrWord('50%', OcrBox(1085.0, 818.0, 1145.0, 854.0))],
  ),
  OcrTextLine(
    text: '100%',
    corners: [
      const OcrPoint(1074, 850),
      const OcrPoint(1141, 861),
      const OcrPoint(1136, 886),
      const OcrPoint(1069, 875),
    ],
    words: [const OcrWord('100%', OcrBox(1069.0, 850.0, 1141.0, 886.0))],
  ),
  OcrTextLine(
    text: '100%',
    corners: [
      const OcrPoint(1069, 880),
      const OcrPoint(1134, 890),
      const OcrPoint(1129, 916),
      const OcrPoint(1064, 906),
    ],
    words: [const OcrWord('100%', OcrBox(1064.0, 880.0, 1134.0, 916.0))],
  ),
  OcrTextLine(
    text: '63%',
    corners: [
      const OcrPoint(1076, 916),
      const OcrPoint(1126, 924),
      const OcrPoint(1121, 949),
      const OcrPoint(1071, 941),
    ],
    words: [const OcrWord('63%', OcrBox(1071.0, 916.0, 1126.0, 949.0))],
  ),
  OcrTextLine(
    text: '500%',
    corners: [
      const OcrPoint(1085, 784),
      const OcrPoint(1154, 795),
      const OcrPoint(1149, 823),
      const OcrPoint(1080, 812),
    ],
    words: [const OcrWord('500%', OcrBox(1080.0, 784.0, 1154.0, 823.0))],
  ),
  OcrTextLine(
    text: '100%',
    corners: [
      const OcrPoint(1055, 944),
      const OcrPoint(1119, 955),
      const OcrPoint(1114, 981),
      const OcrPoint(1050, 970),
    ],
    words: [const OcrWord('100%', OcrBox(1050.0, 944.0, 1119.0, 981.0))],
  ),
  OcrTextLine(
    text: '500%',
    corners: [
      const OcrPoint(1033, 1041),
      const OcrPoint(1101, 1050),
      const OcrPoint(1096, 1078),
      const OcrPoint(1028, 1069),
    ],
    words: [const OcrWord('500%', OcrBox(1028.0, 1041.0, 1101.0, 1078.0))],
  ),
  OcrTextLine(
    text: '286%',
    corners: [
      const OcrPoint(1045, 976),
      const OcrPoint(1114, 986),
      const OcrPoint(1110, 1011),
      const OcrPoint(1041, 1001),
    ],
    words: [const OcrWord('286%', OcrBox(1041.0, 976.0, 1114.0, 1011.0))],
  ),
  OcrTextLine(
    text: '100%',
    corners: [
      const OcrPoint(1042, 1011),
      const OcrPoint(1107, 1021),
      const OcrPoint(1102, 1046),
      const OcrPoint(1037, 1036),
    ],
    words: [const OcrWord('100%', OcrBox(1037.0, 1011.0, 1107.0, 1046.0))],
  ),
];
