/// Nhìn lại trên ảnh chữ đứng trước "-alpha" của vitamin E: "d" (tự nhiên) hay "dl" (tổng hợp), theo đặc tả
/// label-reading-accuracy, mục 2.
///
/// ML Kit bỏ mất chữ "l" gầy của "dl-alpha" ở khoảng một phần tư số lần đọc, nhiều nhãn thì lần nào cũng mất. Vitamin E
/// tổng hợp khi đó thành tự nhiên và lượng so với giới hạn an toàn chỉ còn khoảng một nửa. Chữ OCR không cho biết gì
/// thêm, nên đếm nét đứng ngay bên trái dấu gạch nối trên ảnh: "dl" có hai nét sát nhau, "d" có một nét kèm bụng chữ.
/// Nhìn không rõ thì đánh dấu để bộ đọc nhãn coi là chưa rõ dạng (tính thận trọng).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'ocr_page.dart';

/// Chữ trên ảnh đứng trước "-alpha".
enum AlphaPrefix { d, dl, unclear }

/// Một chỗ OCR đọc là "d-alpha": dòng, các từ (ML Kit có khi tách "d-" và "alpha"), và ô cần cắt từ ảnh để nhìn.
class AlphaMention {
  final int line;
  final int firstWord;
  final int wordCount;

  /// Ô cần cắt (tọa độ ảnh, có thể tràn ra ngoài ảnh) và chiều cao chữ trong ô (điểm ảnh).
  final OcrBox crop;
  final double textHeight;

  /// Góc của dòng chữ (độ, thuận chiều kim đồng hồ).
  final double angle;

  /// In chữ "D" hoa: "D-Alpha", "DL-Alpha".
  final bool capital;

  const AlphaMention({
    required this.line,
    required this.firstWord,
    required this.wordCount,
    required this.crop,
    required this.textHeight,
    required this.angle,
    required this.capital,
  });
}

abstract final class DlAlphaCheck {
  /// Ô chữ được phóng về chiều cao chữ này trước khi nhìn nét.
  static const double readHeight = 64;

  static const _alpha = r'(a)[l1i|]?ph?h?a';

  /// OCR đọc ra "d-alpha", kể cả khi mất dấu gạch, thêm chữ "h", sót chữ ("dalpha", "dh-alpha", "d-apha").
  static final _dRe = RegExp('(?<![a-z])(d)h?[-–—]?$_alpha', caseSensitive: false);

  /// OCR đọc ra chữ thứ hai: "l", hay "i", "1", "|" đọc sai từ "l". Nhãn "d-alpha" không bị đọc thế nên không cần nhìn ảnh.
  static final _dlRe = RegExp('(?<![a-z])(d)[li1|][-–—]?$_alpha', caseSensitive: false);

  /// Các chỗ "d-alpha" cần nhìn lại trên ảnh.
  static List<AlphaMention> find(OcrPage page) => [
    for (final (i, l) in page.lines.indexed)
      for (final (first, count, m) in _matches(l, _dRe)) _mention(i, l, first, count, capital: m[1] == 'D'),
  ];

  /// Từ đầu tiên, số từ (ML Kit có khi tách "d-" và "alpha") và phần khớp của mỗi chỗ [re] khớp trong [line].
  static Iterable<(int, int, RegExpMatch)> _matches(OcrTextLine line, RegExp re) sync* {
    for (final (i, first) in line.words.indexed) {
      for (var n = 1; n <= 3 && i + n <= line.words.length; n++) {
        final m = re.firstMatch(line.words.skip(i).take(n).map((w) => w.text).join());
        if (m == null) continue;
        if (m.start < first.text.length) yield (i, n, m);
        break;
      }
    }
  }

  static AlphaMention _mention(int index, OcrTextLine line, int first, int count, {required bool capital}) {
    final box = [for (final w in line.words.skip(first).take(count)) w.box].reduce((a, b) => a.union(b));
    final [a, b, _, d] = line.corners;
    final angle = math.atan2(b.y - a.y, b.x - a.x) * 180 / math.pi;
    final turns = (angle / 90).round() % 4;
    final (along, across) = turns.isEven ? (box.width, box.height) : (box.height, box.width);
    // Hộp từ của dòng nghiêng cao hơn chữ; khung của dòng cong thì cao hơn hộp từ.
    final h = math.min(across, math.sqrt(math.pow(d.x - a.x, 2) + math.pow(d.y - a.y, 2)));
    // Nới phía đầu chữ (hộp của ML Kit hay cắt sát chữ "d"); từ dài ("d-alpha-tocopheryl") chỉ lấy phần đầu. Bên cắt ảnh
    // không nhận ô dưới 20 điểm ảnh.
    final before = 0.6 * h;
    final side = math.max(0.15 * h, (22 - across) / 2);
    final after = side - math.max(0, along - 7 * h);
    final crop = switch (turns) {
      0 => OcrBox(box.left - before, box.top - side, box.right + after, box.bottom + side),
      1 => OcrBox(box.left - side, box.top - before, box.right + side, box.bottom + after),
      2 => OcrBox(box.left - after, box.top - side, box.right + before, box.bottom + side),
      _ => OcrBox(box.left - side, box.top - after, box.right + side, box.bottom + before),
    };
    return AlphaMention(
      line: index,
      firstWord: first,
      wordCount: count,
      crop: crop,
      textHeight: h,
      angle: angle,
      capital: capital,
    );
  }

  /// Sửa chữ của [page] theo kết quả nhìn ảnh ([seen], theo thứ tự của [find]): thành "d-alpha" hay "dl-alpha"; nhìn không
  /// rõ thì giữ chữ đã đọc, chỉ thêm [unreadableChar] sau "d".
  static OcrPage apply(OcrPage page, List<(AlphaMention, AlphaPrefix)> seen) {
    final lines = [...page.lines];
    void replace(int i, int first, int count, String text) {
      final l = lines[i];
      final box = l.words.skip(first).take(count).map((w) => w.box).reduce((a, b) => a.union(b));
      final words = [...l.words]..replaceRange(first, first + count, [OcrWord(text, box)]);
      lines[i] = OcrTextLine(
        text: words.map((w) => w.text).join(' '),
        corners: l.corners,
        angle: l.angle,
        words: words,
      );
    }

    String joined(RegExpMatch m, String prefix) => m.input.replaceRange(m.start, m.end, '$prefix-${m[2]}lpha');

    // Từ cuối dòng trước: gộp hai từ làm đổi chỉ số các từ sau.
    for (final (mention, prefix) in seen.reversed) {
      final (first, count) = (mention.firstWord, mention.wordCount);
      final words = lines[mention.line].words;
      final m = _dRe.firstMatch(words.skip(first).take(count).map((w) => w.text).join())!;
      switch (prefix) {
        case AlphaPrefix.d:
          replace(mention.line, first, count, joined(m, m[1]!));
        case AlphaPrefix.dl:
          replace(mention.line, first, count, joined(m, mention.capital ? 'DL' : 'dl'));
        case AlphaPrefix.unclear:
          final at = m.start + 1;
          replace(mention.line, first, 1, words[first].text.replaceRange(at, at, unreadableChar));
      }
    }
    for (var i = 0; i < lines.length; i++) {
      for (final (first, count, m) in _matches(lines[i], _dlRe).toList().reversed) {
        replace(i, first, count, joined(m, m[1] == 'D' ? 'DL' : 'dl'));
      }
    }
    return OcrPage(lines);
  }

  /// Nhìn ô chữ [gray] (thang xám, [width] × [height], chữ cao khoảng [readHeight]) cắt theo [AlphaMention.crop].
  static AlphaPrefix read(Uint8List gray, int width, int height, {required double angle, required bool capital}) {
    final turns = (angle / 90).round();
    final word = _WordImage.of(
      _upright(gray, width, height, turns % 4),
      math.tan((angle - 90 * turns) * math.pi / 180),
    );
    return word == null ? AlphaPrefix.unclear : word.prefix(capital: capital);
  }

  /// Xoay ô theo bội 90° cho chữ nằm ngang; [turns]: số lần 90° dòng chữ đã xoay thuận chiều kim đồng hồ.
  static (Uint8List, int, int) _upright(Uint8List gray, int w, int h, int turns) {
    if (turns == 0) return (gray, w, h);
    final (nw, nh) = turns.isOdd ? (h, w) : (w, h);
    final out = Uint8List(w * h);
    for (var y = 0; y < nh; y++) {
      for (var x = 0; x < nw; x++) {
        final (sx, sy) = switch (turns) {
          1 => (w - 1 - y, x),
          2 => (w - 1 - x, h - 1 - y),
          _ => (y, h - 1 - x),
        };
        out[y * nw + x] = gray[sy * w + sx];
      }
    }
    return (out, nw, nh);
  }
}

/// Các cột liền nhau: từ cột `from` tới trước cột `to`.
typedef _Span = ({int from, int to});

/// Ô chữ đã tách mực khỏi nền, nắn thẳng và biết thân chữ (phần cao bằng chữ "a") nằm ở đâu.
class _WordImage {
  final Float64List _ink;
  final int width;
  final int height;
  final double _slope;

  /// Hàng thuộc vạch kẻ bảng: bỏ qua khi đo mực.
  final List<bool> _rule;

  /// Hàng ngay dưới chân chữ và chiều cao thân chữ.
  final int _base;
  final int _body;
  _WordImage._(this._ink, this.width, this.height, this._slope, this._rule, this._base, this._body);

  /// Mực đậm từ mức này trở lên (0 là nền, 1 là chữ) thì tính là có nét.
  static const _on = 0.35;

  static _WordImage? of((Uint8List, int, int) image, double slope) {
    final (gray, w, h) = image;
    final sorted = Uint8List.fromList(gray)..sort();
    int at(double q) => sorted[((sorted.length - 1) * q).round()];
    final paper = at(0.5);
    final darker = paper - at(0.02);
    final lighter = at(0.98) - paper;
    final contrast = math.max(darker, lighter);
    if (contrast < 30) return null;
    final sign = darker >= lighter ? -1 : 1;
    final ink = Float64List(w * h);
    for (var i = 0; i < ink.length; i++) {
      ink[i] = ((gray[i] - paper) * sign / contrast).clamp(0, 1);
    }

    // Nắn thẳng: quanh góc của dòng, lấy độ dốc làm ranh giới giữa các hàng rõ nhất.
    var level = slope;
    var sharpest = -1.0;
    var rows = Float64List(h);
    for (var k = -8; k <= 8; k++) {
      final s = slope + k / 100;
      final r = Float64List(h);
      for (var x = 0; x < w; x++) {
        final dy = ((x - w / 2) * s).round();
        for (var y = math.max(0, -dy); y < math.min(h, h - dy); y++) {
          r[y] += ink[(y + dy) * w + x] / w;
        }
      }
      var e = 0.0;
      for (var y = 2; y < h; y++) {
        e += (r[y] - r[y - 2]) * (r[y] - r[y - 2]);
      }
      if (e > sharpest) (sharpest, level, rows) = (e, s, r);
    }

    // Vạch kẻ bảng: hàng có mực gần suốt bề ngang.
    final rule = List.filled(h, false);
    for (var y = 0; y < h; y++) {
      var on = 0;
      for (var x = 0; x < w; x++) {
        final yy = y + ((x - w / 2) * level).round();
        if (yy >= 0 && yy < h && ink[yy * w + x] > _on) on++;
      }
      if (on >= 0.85 * w) rule.fillRange(math.max(0, y - 2), math.min(h, y + 3), true);
    }

    // Thân chữ: hai chỗ mực đổi mạnh nhất theo hàng (đỉnh chữ "a" và chân chữ), cách nhau 0,38 tới 0,68 chiều cao chữ.
    double row(int y) => y < 0 || y >= h || rule[y] ? 0 : rows[y];
    double smooth(int y) => (row(y - 1) + row(y) + row(y + 1)) / 3;
    double drop(int y) => smooth(y - 2) - smooth(y + 1);
    var base = 0;
    var top = 0;
    var best = 0.0;
    for (var b = (0.5 * h).round(); b <= 0.9 * h; b++) {
      for (var t = b - (0.68 * DlAlphaCheck.readHeight).round(); t <= b - 0.38 * DlAlphaCheck.readHeight; t++) {
        if (t < 2 || drop(b) - drop(t) <= best) continue;
        (best, base, top) = (drop(b) - drop(t), b, t);
      }
    }
    return best == 0 ? null : _WordImage._(ink, w, h, level, rule, base, base - top);
  }

  double _at(int x, int y) {
    final yy = y + ((x - width / 2) * _slope).round();
    return x < 0 || x >= width || yy < 0 || yy >= height ? 0 : _ink[yy * width + x];
  }

  /// Mực trung bình (hay đậm nhất) của cột [x], từ độ cao [from] tới [to] so với chân chữ, tính bằng thân chữ.
  double _column(int x, double from, double to, {bool strongest = false}) {
    var sum = 0.0;
    var max = 0.0;
    var n = 0;
    final end = math.min(height, (_base - from * _body).round());
    for (var y = math.max(0, (_base - to * _body).round()); y < end; y++) {
      if (_rule[y]) continue;
      final v = _at(x, y);
      sum += v;
      max = math.max(max, v);
      n++;
    }
    return strongest ? max : (n == 0 ? 0 : sum / n);
  }

  /// Phần nhô lên trên thân chữ: nét đứng của "d", "l", "h", đỉnh "A", nửa trên chữ hoa.
  double _above(int x) => _column(x, 1.1, 1.3);

  bool _isHyphen(int x) =>
      _column(x, 0.25, 0.75, strongest: true) >= 0.4 &&
      _column(x, 0.8, 1) < _on &&
      _column(x, 0, 0.18) < _on &&
      _above(x) < _on;

  /// Dấu gạch nối đầu tiên sau một nét đứng: các cột chỉ có mực ở giữa thân chữ.
  _Span? _hyphen() {
    var x = 0;
    while (x < width && _above(x) < _on) {
      x++;
    }
    while (x < width) {
      final from = x;
      while (x < width && _isHyphen(x)) {
        x++;
      }
      if (x - from >= 0.18 * _body) return (from: from, to: x);
      x++;
    }
    return null;
  }

  /// Các nét đứng từ cột [from] tới trước cột [to], trái sang phải.
  List<_Span> _strokes(int from, int to) {
    final out = <_Span>[];
    for (var x = from; x < to; x++) {
      if (_above(x) < _on) continue;
      final start = x;
      while (x < to && _above(x) >= _on) {
        x++;
      }
      out.add((from: start, to: x));
    }
    return out;
  }

  /// Bề rộng chữ chứa cột [x], đo từ [right] sang trái tới cột trống đầu tiên (mực đậm nhất dưới [blank]).
  double _letterWidth(int x, int right, double blank) {
    var left = x;
    while (left >= 0 && _column(left, 0, 1.25, strongest: true) >= blank) {
      left--;
    }
    return (right - left - 1) / _body;
  }

  AlphaPrefix prefix({required bool capital}) {
    final hyphen = _hyphen();
    if (hyphen == null) return AlphaPrefix.unclear;
    final strokes = _strokes(0, hyphen.from);
    if (strokes.isEmpty) return AlphaPrefix.unclear;
    final last = strokes.last;
    // Khoảng cách từ nét cuối tới gạch nối, từ nét kế trước tới nét cuối; đơn vị chiều cao thân chữ.
    final toHyphen = (hyphen.from - last.to) / _body;
    final gap = strokes.length < 2 ? double.infinity : (last.from - strokes[strokes.length - 2].to) / _body;
    return capital ? _capital(last, hyphen.from, toHyphen) : _small(last, hyphen, toHyphen, gap);
  }

  /// "d-" hay "dl-": nét của "d" và "l" cách nhau dưới 0,3 thân chữ; trước nét của "d" là bụng chữ, trên nhãn thật cách
  /// nét khác từ 0,55 thân chữ trở lên. Ở giữa hai mức thì không đoán.
  AlphaPrefix _small(_Span last, _Span hyphen, double toHyphen, double gap) {
    final thickness = (last.to - last.from) / _body;
    // Nét "l", "h" của "alpha" cho biết một nét dày bao nhiêu: dày hơn hẳn là hai nét dính vào nhau do ảnh mờ.
    final alpha = [
      for (final s in _strokes(hyphen.to, width))
        if (s.to < width) (s.to - s.from) / _body,
    ];
    final thinnest = alpha.isEmpty ? 0.0 : alpha.take(4).reduce(math.min);
    if (thickness > 0.5 || thickness > 1.6 * thinnest || toHyphen > 0.45) return AlphaPrefix.unclear;
    if (gap <= 0.36) return AlphaPrefix.dl;
    final letter = _letterWidth(last.to - 1, last.to, 0.35);
    return gap >= 0.5 && letter >= 0.5 && letter <= 1.5 ? AlphaPrefix.d : AlphaPrefix.unclear;
  }

  /// "D-", "Dl-" hay "DL-": chữ sát gạch nối là "l" gầy, "L" (bên phải chỉ có mực ở chân) hay "D" (có mực ở giữa).
  AlphaPrefix _capital(_Span last, int hyphenFrom, double toHyphen) {
    if (toHyphen > 1.2) return AlphaPrefix.unclear;
    var right = last.to;
    while (right < hyphenFrom && _column(right, 0, 1.25, strongest: true) >= 0.5) {
      right++;
    }
    final letter = _letterWidth(last.to - 1, right, 0.5);
    if (letter < 0.55) return AlphaPrefix.dl;
    var middle = 0.0;
    var foot = 0.0;
    for (var x = last.to; x < hyphenFrom; x++) {
      middle = math.max(middle, _column(x, 0.35, 0.75));
      foot = math.max(foot, _column(x, 0, 0.18));
    }
    if (toHyphen >= 0.3 && foot > middle + 0.25) return AlphaPrefix.dl;
    return letter <= 1.6 && toHyphen < 0.55 && middle >= 0.45 && foot < middle ? AlphaPrefix.d : AlphaPrefix.unclear;
  }
}
