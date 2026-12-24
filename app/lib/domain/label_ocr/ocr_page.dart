/// Chữ OCR của một ảnh nhãn kèm tọa độ (đặc tả label-reading-accuracy, mục 1).
///
/// Thuần Dart để bước dựng bảng test được bằng dữ liệu ghi sẵn: `OcrService` chuyển kết quả ML Kit sang các lớp này,
/// test đọc từ JSON (bộ thử nhãn DSLD).
library;

import 'dart:math' as math;

/// Đứng sau một chữ mà trên ảnh có thể còn chữ khác không đọc được: "d\uFFFD-alpha" là "d-alpha" hay "dl-alpha" (xem
/// `DlAlphaCheck`). Bộ đọc nhãn bỏ ký tự này khỏi chữ, chỉ nhớ hàng nào có.
const unreadableChar = '\uFFFD';

class OcrPoint {
  final double x;
  final double y;
  const OcrPoint(this.x, this.y);

  @override
  String toString() => '($x, $y)';
}

/// Hộp chữ nhật thẳng (trái, trên, phải, dưới) theo tọa độ ảnh.
class OcrBox {
  final double left;
  final double top;
  final double right;
  final double bottom;
  const OcrBox(this.left, this.top, this.right, this.bottom);

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  OcrBox union(OcrBox o) =>
      OcrBox(math.min(left, o.left), math.min(top, o.top), math.max(right, o.right), math.max(bottom, o.bottom));

  static OcrBox ofPoints(Iterable<OcrPoint> pts) {
    var l = double.infinity;
    var t = double.infinity;
    var r = -double.infinity;
    var b = -double.infinity;
    for (final p in pts) {
      l = math.min(l, p.x);
      t = math.min(t, p.y);
      r = math.max(r, p.x);
      b = math.max(b, p.y);
    }
    return OcrBox(l, t, r, b);
  }

  @override
  String toString() => 'OcrBox($left, $top, $right, $bottom)';
}

/// Một từ trong dòng OCR.
class OcrWord {
  final String text;
  final OcrBox box;
  const OcrWord(this.text, this.box);
}

/// Một dòng chữ ML Kit: chữ, bốn góc (trên trái, trên phải, dưới phải, dưới trái), góc nghiêng (độ), các từ.
class OcrTextLine {
  final String text;
  final List<OcrPoint> corners;
  final double angle;
  final List<OcrWord> words;

  OcrTextLine({required this.text, required this.corners, this.angle = 0, this.words = const []})
    : assert(corners.length == 4, 'cần đủ 4 góc');

  /// Dòng thẳng từ hộp chữ nhật (test, ảnh không có góc).
  factory OcrTextLine.box(String text, OcrBox b, {List<OcrWord> words = const []}) => OcrTextLine(
    text: text,
    corners: [
      OcrPoint(b.left, b.top),
      OcrPoint(b.right, b.top),
      OcrPoint(b.right, b.bottom),
      OcrPoint(b.left, b.bottom),
    ],
    words: words,
  );
}

/// Chữ OCR của một ảnh.
class OcrPage {
  final List<OcrTextLine> lines;
  const OcrPage(this.lines);

  /// Định dạng gọn dùng cho tệp mẫu trong test:
  /// `{"lines": [{"t": chữ, "c": [x0, y0, x1, y1, x2, y2, x3, y3], "a": góc, "w": [[chữ, trái, trên, phải, dưới]]}]}`.
  factory OcrPage.fromJson(Map<String, Object?> json) => OcrPage([
    for (final raw in (json['lines'] as List? ?? const []).cast<Map<String, Object?>>())
      OcrTextLine(
        text: raw['t']! as String,
        corners: _points((raw['c']! as List).cast<num>()),
        angle: (raw['a'] as num?)?.toDouble() ?? 0,
        words: [
          for (final w in (raw['w'] as List? ?? const []).cast<List<Object?>>())
            OcrWord(
              w[0]! as String,
              OcrBox(
                (w[1]! as num).toDouble(),
                (w[2]! as num).toDouble(),
                (w[3]! as num).toDouble(),
                (w[4]! as num).toDouble(),
              ),
            ),
        ],
      ),
  ]);

  Map<String, Object?> toJson() => {
    'lines': [
      for (final l in lines)
        {
          't': l.text,
          'c': [
            for (final p in l.corners) ...[_round(p.x), _round(p.y)],
          ],
          if (l.angle != 0) 'a': _round(l.angle),
          if (l.words.isNotEmpty)
            'w': [
              for (final w in l.words)
                [w.text, _round(w.box.left), _round(w.box.top), _round(w.box.right), _round(w.box.bottom)],
            ],
        },
    ],
  };

  static num _round(double v) => v == v.roundToDouble() ? v.round() : (v * 10).round() / 10;

  static List<OcrPoint> _points(List<num> c) => [
    for (var i = 0; i + 1 < c.length; i += 2) OcrPoint(c[i].toDouble(), c[i + 1].toDouble()),
  ];
}
