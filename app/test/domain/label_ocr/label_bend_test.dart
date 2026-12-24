import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/domain/label_ocr/label_bend.dart';

/// Hàng chữ cao 20: từ rộng 60 đặt ở các hoành độ [xs], hàng ở tung độ [y], lệch dọc theo [dy].
LabelWordRow _row(double y, List<double> xs, double Function(double x) dy) =>
    (words: [for (final x in xs) (x: x, y: y + dy(x), width: 60.0, height: 20.0)], textHeight: 20);

/// Các hàng tên chất: từ ở x = 30..350, cách nhau 28.
List<LabelWordRow> _names(double Function(double x) dy, {int count = 6}) => [
  for (var i = 0; i < count; i++) _row(100 + 28.0 * i, const [30, 110, 190, 270, 350], dy),
];

double _flat(double x) => 0;
double _curve(double x) => 50 * (1 - math.pow((x - 350) / 350, 2)).toDouble();

void main() {
  group('LabelBend.fit', () {
    test('hàng cong đều: nắn xong các từ của một hàng thẳng hàng, kéo dài đúng tới cột số bên phải', () {
      final rows = _names(_curve);
      final bend = LabelBend.fit(rows, left: 0, right: 700)!;
      for (final r in rows) {
        final level = bend.levelOf(r.words);
        for (final w in r.words) {
          expect(w.y - bend.at(w.x, w.y), closeTo(level, 1));
        }
        // Lượng ở x = 600, ngoài các từ đã đo: vẫn về đúng hàng (các hàng cách nhau 28).
        final amount = (x: 600.0, y: r.words.first.y - _curve(30) + _curve(600), width: 60.0, height: 20.0);
        expect(bend.levelOf([amount]), closeTo(level, 5));
      }
    });

    test('độ dốc theo đường cong, đổi dấu ở đỉnh', () {
      final bend = LabelBend.fit(_names(_curve), left: 0, right: 700)!;
      expect(bend.slopeAt(30, 150), greaterThan(0.1));
      expect(bend.slopeAt(350, 150).abs(), lessThan(0.03));
      expect(bend.slopeAt(600, 150), lessThan(-0.05));
    });

    test('nhãn phẳng, vị trí từ lệch một vài điểm ảnh: không nắn', () {
      final r = math.Random(7);
      final rows = [
        for (final row in _names(_flat, count: 10))
          (
            words: [
              for (final w in row.words)
                (x: w.x, y: w.y + (r.nextDouble() - 0.5) * 3, width: w.width, height: w.height),
            ],
            textHeight: row.textHeight,
          ),
      ];
      expect(LabelBend.fit(rows, left: 0, right: 700), isNull);
    });

    test('ít hơn bốn hàng: không đủ để ước', () {
      expect(LabelBend.fit(_names(_curve, count: 3), left: 0, right: 700), isNull);
      expect(LabelBend.fit(_names(_curve, count: 4), left: 0, right: 700), isNotNull);
    });

    test('một dòng lạc hướng (chữ mặt bên) không kéo lệch cả bảng', () {
      final clean = LabelBend.fit(_names(_curve), left: 0, right: 700)!;
      final stray = _row(180, const [30, 110, 190, 270, 350], (x) => _curve(x) + 0.3 * x);
      final bend = LabelBend.fit([..._names(_curve), stray], left: 0, right: 700)!;
      for (final x in [30.0, 190.0, 350.0]) {
        expect(bend.at(x, 150) - bend.at(190, 150), closeTo(clean.at(x, 150) - clean.at(190, 150), 4));
      }
    });
  });
}
