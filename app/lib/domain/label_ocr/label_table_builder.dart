/// Dựng các hàng của bảng Supplement Facts từ chữ OCR có tọa độ (đặc tả label-reading-accuracy, mục 1).
///
/// Dựa vào khuôn chung của bảng (21 CFR 101.36), không có luật riêng cho từng nhãn:
/// 1. Xoay thẳng theo góc nghiêng trung vị của các dòng; bảng in xoay ngang so với phần còn lại của nhãn thì xoay theo
///    tiêu đề bảng.
/// 2. Tách dòng OCR thành cụm chữ ở chỗ có khoảng trống lớn giữa hai từ (hai cột, hai mặt nhãn).
/// 3. Tìm khung bảng: từ tiêu đề "Supplement Facts" / "Nutrition Facts" xuống tới chú thích cuối bảng; bề ngang theo
///    tiêu đề, nới theo các cụm thẳng hàng. Không thấy tiêu đề thì dùng cả ảnh.
/// 4. Bảng hai cột: đọc hết cột trái rồi tới cột phải.
/// 5. Gom hàng theo đường đáy chữ, nối trái sang phải; ghép tên xuống dòng và lượng nằm riêng một hàng.
library;

import 'dart:math' as math;

import 'package:wholewell/domain/label_ocr/ocr_page.dart';

/// Một hàng đã dựng: chữ nối từ trái sang phải và hộp (tọa độ đã xoay thẳng).
///
/// [uncertain]: có lượng nằm gần hàng tên khác gần bằng hàng này (nhãn cong, chữ nhỏ): không chắc lượng thuộc hàng nào.
class LabelRow {
  final String text;
  final OcrBox box;
  final bool uncertain;
  const LabelRow(this.text, this.box, {this.uncertain = false});

  @override
  String toString() => 'LabelRow($text)';
}

/// Vùng bảng để đọc lại lần hai ([LabelTableBuilder.tableRegion]): hộp trên ảnh gốc (có thể tràn ra ngoài ảnh, bên
/// cắt ảnh tự giới hạn) và chiều cao chữ trung vị trong bảng (điểm ảnh).
class LabelTableRegion {
  final OcrBox box;
  final double textHeight;
  const LabelTableRegion(this.box, this.textHeight);
}

/// Cụm chữ liền nhau trên một dòng OCR, tọa độ đã xoay thẳng.
///
/// [slope]: độ dốc còn lại của dòng sau khi xoay thẳng theo góc chung (ảnh chụp có phối cảnh, mỗi vùng nghiêng một
/// góc). Chỉ tính cho cụm tên dài không có lượng; cụm ngắn để 0 vì góc của chữ ngắn không đáng tin.
class _Seg {
  final String text;
  final OcrBox box;
  final double slope;

  /// Đáy chữ thật ở giữa cụm (theo cạnh dưới của dòng), chỉ có khi [slope] khác 0.
  final double? _midBase;
  _Seg(this.text, this.box, [this.slope = 0, this._midBase]);

  double get h => box.height;

  /// Đáy chữ của cụm kéo dài tới hoành độ [x] theo độ dốc riêng; cụm không có độ dốc thì đáy hộp như trước.
  double bottomAt(double x) => slope == 0 ? box.bottom : _midBase! + (x - box.centerX) * slope;
}

abstract final class LabelTableBuilder {
  /// Các hàng của bảng (hoặc của cả ảnh khi không thấy tiêu đề bảng), theo thứ tự đọc.
  static List<LabelRow> build(OcrPage page) {
    if (page.lines.isEmpty) return const [];
    final theta = angleOf(page);
    final segs = _mergeSplitHeaders([for (final l in page.lines) ..._segments(l, theta)]);
    if (segs.isEmpty) return const [];

    final frames = _frames(segs);
    final rows = <LabelRow>[];
    if (frames.isEmpty) {
      rows.addAll(_rowsOf(segs));
    } else {
      for (final f in frames) {
        for (final col in _columns(f)) {
          rows.addAll(_rowsOf(col));
        }
      }
    }
    return _joinWrapped(rows);
  }

  /// Vùng bảng trên ảnh gốc để đọc lại lần hai (cắt riêng, phóng to khi chữ nhỏ): hộp thẳng quanh khung bảng, nới lề
  /// (bên phải nới nửa bề ngang khung để lấy cả cột phải nằm ngoài khung), và chiều cao chữ trung vị trong khung.
  /// Không thấy tiêu đề bảng thì lấy quanh mọi chữ. Null khi quá ít chữ.
  static LabelTableRegion? tableRegion(OcrPage page) {
    if (page.lines.length < 3) return null;
    final theta = angleOf(page);
    final segs = _mergeSplitHeaders([for (final l in page.lines) ..._segments(l, theta)]);
    if (segs.isEmpty) return null;
    final frames = _frames(segs);
    final picked = frames.isEmpty ? segs : [for (final f in frames) ...f];
    final u = picked.map((s) => s.box).reduce((a, b) => a.union(b));
    final hs = [for (final s in picked) s.h]..sort();
    final h = hs[hs.length ~/ 2];
    final grown = OcrBox(
      u.left - 2 * h,
      u.top - h,
      u.right + (frames.isEmpty ? 2 * h : math.max(2 * h, 0.5 * u.width)),
      u.bottom + 3 * h,
    );
    // Về tọa độ ảnh gốc: xoay ngược phép xoay thẳng.
    final cos = math.cos(theta);
    final sin = math.sin(theta);
    OcrPoint back(double x, double y) => OcrPoint(x * cos - y * sin, x * sin + y * cos);
    return LabelTableRegion(
      OcrBox.ofPoints([
        back(grown.left, grown.top),
        back(grown.right, grown.top),
        back(grown.right, grown.bottom),
        back(grown.left, grown.bottom),
      ]),
      h,
    );
  }

  /// Góc (radian) mà [build] xoay thẳng ảnh: hộp của các hàng nằm trong tọa độ đã xoay ngược góc này.
  static double angleOf(OcrPage page) => _tableAngle(page) ?? skewAngle(page);

  /// Chữ của các hàng, đưa vào bộ đọc nhãn.
  static List<String> buildLines(OcrPage page) => [for (final r in build(page)) r.text];

  // ---------------------------------------------------------------- xoay thẳng

  /// Góc nghiêng (radian) trung vị theo cạnh trên của các dòng đủ dài.
  static double skewAngle(OcrPage page) {
    final angles = <double>[];
    for (final l in page.lines) {
      final a = l.corners[0];
      final b = l.corners[1];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final len = math.sqrt(dx * dx + dy * dy);
      final h = _dist(l.corners[0], l.corners[3]);
      if (len < 2 * h || len == 0) continue;
      angles.add(math.atan2(dy, dx));
    }
    if (angles.isEmpty) return 0;
    angles.sort();
    return angles[angles.length ~/ 2];
  }

  static double _lineAngle(OcrTextLine l) =>
      math.atan2(l.corners[1].y - l.corners[0].y, l.corners[1].x - l.corners[0].x);

  /// Nhãn trải phẳng có bảng in xoay 90° so với mặt trước (chữ mặt trước nhiều hơn nên góc trung vị theo mặt trước):
  /// góc trung vị của các dòng cùng hướng với tiêu đề bảng. Tiêu đề cùng hướng với góc trung vị thì null.
  static double? _tableAngle(OcrPage page) {
    final header = page.lines.where((l) => isHeader(l.text)).firstOrNull;
    if (header == null) return null;
    final skew = skewAngle(page);
    double diff(double a, double b) {
      final d = (a - b) % (2 * math.pi);
      return math.min(d, 2 * math.pi - d);
    }

    final ha = _lineAngle(header);
    if (diff(ha, skew) < math.pi / 6) return null;
    final same = [
      for (final l in page.lines)
        if (diff(_lineAngle(l), ha) < math.pi / 12) _lineAngle(l),
    ]..sort();
    return same[same.length ~/ 2];
  }

  static double _dist(OcrPoint a, OcrPoint b) => math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

  static OcrPoint _rot(OcrPoint p, double cos, double sin) => OcrPoint(p.x * cos + p.y * sin, -p.x * sin + p.y * cos);

  static OcrBox _rotBox(OcrBox b, double cos, double sin) => OcrBox.ofPoints([
    _rot(OcrPoint(b.left, b.top), cos, sin),
    _rot(OcrPoint(b.right, b.top), cos, sin),
    _rot(OcrPoint(b.right, b.bottom), cos, sin),
    _rot(OcrPoint(b.left, b.bottom), cos, sin),
  ]);

  /// Tách dòng OCR ở khoảng trống giữa hai từ lớn hơn 1,5 lần chiều cao chữ.
  static List<_Seg> _segments(OcrTextLine line, double theta) {
    final cos = math.cos(theta);
    final sin = math.sin(theta);
    final text = line.text.trim();
    if (text.isEmpty) return const [];
    final lineBox = OcrBox.ofPoints([for (final p in line.corners) _rot(p, cos, sin)]);
    // Độ dốc còn lại theo cạnh dưới của dòng (đã xoay); chỉ dùng cho cụm dài, xem [_Seg.slope].
    final bl = _rot(line.corners[3], cos, sin);
    final br = _rot(line.corners[2], cos, sin);
    final rest = br.x - bl.x == 0 ? 0.0 : (br.y - bl.y) / (br.x - bl.x);
    _Seg seg(String t, OcrBox box) {
      // Chỉ cụm tên không có lượng: cụm có lượng tự là chỗ của lượng, kéo dài sang cột tên dễ lệch (nhãn cong).
      final ok =
          box.width >= 4 * lineBox.height &&
          rest.abs() < 0.2 &&
          rest != 0 &&
          !_hasAmountRe.hasMatch(t) &&
          !_isAmountOnly(t);
      return ok ? _Seg(t, box, rest, bl.y + (box.centerX - bl.x) * rest) : _Seg(t, box);
    }

    if (line.words.length < 2) return [seg(text, lineBox)];
    // Hộp từ của ML Kit là hộp thẳng của ảnh chưa xoay: chỉ dùng tọa độ ngang (đã xoay) để tìm khoảng trống.
    final words = [for (final w in line.words) (w.text, _rotBox(w.box, cos, sin))]
      ..sort((a, b) => a.$2.left.compareTo(b.$2.left));
    final h = lineBox.height;
    final out = <_Seg>[];
    var start = 0;
    for (var i = 1; i <= words.length; i++) {
      final split = i == words.length || words[i].$2.left - words[i - 1].$2.right > 1.5 * h;
      if (!split) continue;
      final part = words.sublist(start, i);
      final l = part.first.$2.left;
      final r = part.last.$2.right;
      out.add(seg(part.map((w) => w.$1).join(' '), OcrBox(l, lineBox.top, r, lineBox.bottom)));
      start = i;
    }
    return out;
  }

  // ---------------------------------------------------------------- khung bảng

  static final _headerRe = RegExp(r'^(supp?l?e?m?e?n?t|nutr?i?t?i?o?n)\w*\s*f\w{2,3}ts?\b', caseSensitive: false);
  static final _endRe = RegExp(
    r'not\s+established|daily\s+values?\s+(are\s+)?based|percent\s+daily|other\s+ingred|^\W*[†*]+\s*daily',
    caseSensitive: false,
  );

  static bool isHeader(String text) {
    final t = text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (_headerRe.hasMatch(t)) return true;
    // Chữ tiêu đề in giãn, OCR tách thành từng mẩu: "Sup p le m en t FactS".
    final squeezed = t.replaceAll(RegExp('[^a-z]'), '');
    for (final h in const ['supplementfacts', 'nutritionfacts']) {
      if (squeezed.length >= h.length && _edit(squeezed.substring(0, h.length), h) <= 2) return true;
    }
    // OCR hay đọc sai một vài chữ: so mờ hai từ đầu.
    final words = t.split(' ');
    if (words.length < 2) return false;
    final w0 = words[0];
    final w1 = words[1];
    final factsLike = _edit(w1.replaceAll(RegExp('[^a-z]'), ''), 'facts') <= 1;
    return factsLike && (_edit(w0, 'supplement') <= 2 || _edit(w0, 'nutrition') <= 2);
  }

  static int _edit(String a, String b) {
    if (a == b) return 0;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        cur[j] = math.min(math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static String _letters(String t) => t.toLowerCase().replaceAll(RegExp('[^a-z]'), '');

  static bool _like(String text, String word) {
    final sq = _letters(text);
    return sq.isNotEmpty && _edit(sq, word) <= (word.length >= 8 ? 2 : 1);
  }

  /// Tiêu đề in giãn bị OCR tách hai cụm cùng hàng ("Sup p le m en t" và "FactS"): ghép làm một.
  static List<_Seg> _mergeSplitHeaders(List<_Seg> segs) {
    final out = [...segs];
    for (final a in segs) {
      if (!out.contains(a) || !(_like(a.text, 'supplement') || _like(a.text, 'nutrition'))) continue;
      for (final c in segs) {
        if (c == a || !out.contains(c) || !_like(c.text, 'facts')) continue;
        final gap = c.box.left - a.box.right;
        if ((c.box.centerY - a.box.centerY).abs() < a.h && gap >= 0 && gap < 3 * a.h) {
          out
            ..remove(a)
            ..remove(c)
            ..add(_Seg('${a.text} ${c.text}', a.box.union(c.box)));
          break;
        }
      }
    }
    return out;
  }

  /// Mỗi tiêu đề bảng một khung: các cụm dưới tiêu đề, chồng ngang với khung, tới chú thích cuối bảng.
  static List<List<_Seg>> _frames(List<_Seg> segs) {
    final headers = segs.where((s) => isHeader(s.text)).toList()..sort((a, b) => a.box.top.compareTo(b.box.top));
    final frames = <List<_Seg>>[];
    final taken = <_Seg>{};
    for (final hdr in headers) {
      if (taken.contains(hdr)) continue;
      final w = hdr.box.width;
      var left = hdr.box.left - 0.1 * w;
      var right = hdr.box.right + 0.1 * w;
      final below = segs.where((s) => s != hdr && s.box.centerY > hdr.box.bottom - hdr.h * 0.3).toList()
        ..sort((a, b) => a.box.top.compareTo(b.box.top));
      final frame = <_Seg>[hdr];
      // Chú thích cuối bảng ("Daily Value not established") chỉ kết thúc cột chứa nó: bảng hai cột in chú thích dưới
      // cột phải thì cột trái vẫn tiếp tục xuống dưới. Sau chú thích đầu tiên chỉ nhận cụm nằm ngoài bề ngang các chú
      // thích và liền với khung (không cách quá 3 hàng chữ).
      final ends = <_Seg>[];
      var lastBottom = hdr.box.bottom;
      bool closed(_Seg s) {
        if (ends.isEmpty || s.box.top <= ends.first.box.bottom + 0.2 * s.h) return false;
        if (s.box.top - lastBottom > 3 * s.h) return true;
        return ends.any(
          (e) => s.box.top > e.box.bottom && math.min(e.box.right, s.box.right) > math.max(e.box.left, s.box.left),
        );
      }

      for (final s in below) {
        if (ends.isNotEmpty && s.box.top - lastBottom > 3 * s.h) break;
        if (closed(s)) continue;
        final ov = math.min(right, s.box.right) - math.max(left, s.box.left);
        if (ov < 0.5 * s.box.width) continue;
        if (isHeader(s.text)) break; // bảng kế tiếp
        frame.add(s);
        lastBottom = math.max(lastBottom, s.box.bottom);
        if (_endRe.hasMatch(s.text)) {
          ends.add(s);
          continue;
        }
        // Nới khung theo cụm thẳng hàng, giới hạn để không ăn sang mặt bên.
        left = math.max(math.min(left, s.box.left), hdr.box.left - 0.3 * w);
        right = math.min(math.max(right, s.box.right), hdr.box.right + 0.3 * w);
      }
      // Cột số có thể nằm ngoài bề ngang tiêu đề (tiêu đề hẹp hơn bảng): nhận cụm chỉ gồm số, đơn vị, % nằm cùng hàng
      // và gần một cụm đã trong khung. Chữ mặt bên hiếm khi chỉ là số.
      var grew = true;
      while (grew) {
        grew = false;
        for (final s in below) {
          if (frame.contains(s) || closed(s)) continue;
          bool sameRow(_Seg f) => f != hdr && (f.box.bottom - s.box.bottom).abs() <= 0.6 * math.min(f.h, s.h);
          if (_isAmountOnly(s.text)) {
            // Cùng hàng với một cụm trong khung và không xa mép phải khung quá một bề ngang tiêu đề.
            if (!frame.any(sameRow) || s.box.left >= right + w || s.box.right <= left) continue;
          } else {
            // Bảng rộng hơn tiêu đề nhiều (hai cột): tên chất cột phải nằm ngoài bề ngang tiêu đề.
            // - Tên đứng ngay trước một cụm lượng đã trong khung cùng hàng, mép trái không ra ngoài khung: chữ mặt bên
            //   trái nằm ngoài khung, chữ mặt bên phải nằm sau lượng.
            // - Tên dính số % của cột trái ("80% Magnesium", "150%| Zinc"), sát ngay sau một cụm trong khung cùng hàng.
            final words = s.text.trim().split(RegExp(r'\s+')).length;
            final beforeAmount =
                words <= 8 &&
                s.box.left >= left &&
                frame.any((f) => sameRow(f) && _isAmountOnly(f.text) && f.box.left >= s.box.right - 0.2 * s.h);
            final afterPercent =
                words <= 4 &&
                _percentLeadRe.hasMatch(s.text) &&
                frame.any(
                  (f) => sameRow(f) && s.box.left > f.box.right - 0.2 * s.h && s.box.left - f.box.right < 2.5 * s.h,
                );
            if (!beforeAmount && !afterPercent) continue;
          }
          frame.add(s);
          right = math.max(right, s.box.right);
          grew = true;
        }
      }
      taken.addAll(frame);
      frames.add(frame);
    }
    return frames;
  }

  // ---------------------------------------------------------------- cột

  /// Bảng hai cột: có khoảng trống dọc ở giữa khung mà ít cụm nào cắt qua.
  static List<List<_Seg>> _columns(List<_Seg> frame) {
    if (frame.length < 8) return [frame];
    final left = frame.map((s) => s.box.left).reduce(math.min);
    final right = frame.map((s) => s.box.right).reduce(math.max);
    final width = right - left;
    if (width <= 0) return [frame];
    // Bỏ tiêu đề và cụm rộng hơn nửa khung (tiêu đề, khẩu phần, chú thích) khi tìm khoảng trống.
    final body = frame.where((s) => s.box.width < 0.45 * width).toList();
    if (body.length < 6) return [frame];
    const bins = 100;
    final cover = List<int>.filled(bins, 0);
    for (final s in body) {
      final a = ((s.box.left - left) / width * bins).floor().clamp(0, bins - 1);
      final b = ((s.box.right - left) / width * bins).ceil().clamp(0, bins);
      for (var i = a; i < b; i++) {
        cover[i]++;
      }
    }
    // Khoảng trống dài nhất trong vùng 30–70% bề ngang.
    var bestStart = -1;
    var bestLen = 0;
    var i = 30;
    while (i < 70) {
      if (cover[i] == 0) {
        var j = i;
        while (j < 70 && cover[j] == 0) {
          j++;
        }
        if (j - i > bestLen) {
          bestLen = j - i;
          bestStart = i;
        }
        i = j;
      } else {
        i++;
      }
    }
    if (bestLen < 2) return [frame];
    final splitX = left + (bestStart + bestLen / 2) / bins * width;
    final leftSegs = body.where((s) => s.box.centerX < splitX).toList();
    final rightSegs = body.where((s) => s.box.centerX >= splitX).toList();
    // Bảng hai cột thật: mỗi bên có cả tên chất và lượng. Bảng một cột cũng có khoảng trống giữa cột tên và cột số,
    // nhưng bên phải chỉ có số.
    bool isTableHalf(List<_Seg> side) =>
        side.where((s) => _nameRe.hasMatch(s.text)).length >= 3 &&
        side.where((s) => _hasAmountRe.hasMatch(s.text)).length >= 2;
    if (!isTableHalf(leftSegs) || !isTableHalf(rightSegs)) return [frame];
    final wide = frame.where((s) => s.box.width >= 0.45 * width).toList();
    return [
      [...wide.where((s) => s.box.centerY < _minTop(body)), ...leftSegs],
      rightSegs,
      [...wide.where((s) => s.box.centerY >= _minTop(body))],
    ];
  }

  static double _minTop(List<_Seg> segs) => segs.map((s) => s.box.top).reduce(math.min);

  // ---------------------------------------------------------------- hàng

  /// Gom cụm thành hàng theo đường đáy (sai lệch ≤ 0,5 chiều cao chữ), nối trái sang phải.
  static List<LabelRow> _rowsOf(List<_Seg> segs) {
    if (segs.isEmpty) return const [];
    double baseAt(List<_Seg> r, double x) => r.map((m) => m.bottomAt(x)).reduce((a, b) => a + b) / r.length;
    double flatBase(List<_Seg> r) => r.map((m) => m.box.bottom).reduce((a, b) => a + b) / r.length;
    final sorted = [...segs]..sort((a, b) => a.box.bottom.compareTo(b.box.bottom));
    final rows = <List<_Seg>>[];
    for (final s in sorted) {
      List<_Seg>? target;
      for (final r in rows.reversed) {
        final base = flatBase(r);
        final hh = math.min(s.h, r.map((x) => x.h).reduce(math.min));
        if ((s.box.bottom - base).abs() <= 0.5 * hh && !_overlapsX(r, s)) {
          target = r;
          break;
        }
        if (s.box.bottom - base > 2 * s.h) break;
      }
      if (target != null) {
        target.add(s);
      } else {
        rows.add([s]);
      }
    }
    // Đáy chữ của phần tên trong mỗi hàng (cụm có chữ, không phải chỉ có lượng), kéo dài tới hoành độ x.
    List<_Seg>? namesOf(List<_Seg> r) {
      final names = r.where((x) => !_isAmountOnly(x.text) && _nameRe.hasMatch(x.text)).toList();
      return names.isEmpty ? null : names;
    }

    final names = [for (final r in rows) namesOf(r)];
    bool uncertain(int i) {
      final own = names[i];
      if (own == null) return false;
      for (final s in rows[i].where((x) => _isAmountOnly(x.text))) {
        final dOwn = (s.box.bottom - flatBase(own)).abs();
        if (dOwn > 0.2 * s.h) {
          for (var j = 0; j < rows.length; j++) {
            final other = names[j];
            if (j == i || other == null) continue;
            if ((s.box.bottom - flatBase(other)).abs() < 2 * dOwn) return true;
          }
        }
        // Ảnh chụp có phối cảnh: kéo dài các hàng tên theo độ dốc riêng thì lượng gần hàng tên khác hơn hàng của nó
        // (thử trên bộ ảnh chụp: tên nhận lượng của hàng dưới). Không đổi cách ghép, chỉ đánh dấu cần kiểm, vì độ dốc
        // của dòng OCR trên nhãn cong không đáng tin.
        final x = s.box.centerX;
        final sOwn = (s.box.bottom - baseAt(own, x)).abs();
        for (var j = 0; j < rows.length; j++) {
          final other = names[j];
          if (j == i || other == null || !other.any((m) => m.slope != 0)) continue;
          if ((s.box.bottom - baseAt(other, x)).abs() < sOwn - 0.3 * s.h) return true;
        }
      }
      return false;
    }

    return [
      for (final (i, r) in rows.indexed)
        () {
          r.sort((a, b) => a.box.left.compareTo(b.box.left));
          return LabelRow(
            r.map((s) => s.text).join(' '),
            r.map((s) => s.box).reduce((a, b) => a.union(b)),
            uncertain: uncertain(i),
          );
        }(),
    ];
  }

  /// Hai cụm chồng nhau theo chiều ngang thì không cùng hàng (chữ nhỏ nằm ngay dưới chữ khác).
  static bool _overlapsX(List<_Seg> row, _Seg s) => row.any(
    (x) =>
        math.min(x.box.right, s.box.right) - math.max(x.box.left, s.box.left) >
        0.3 * math.min(x.box.width, s.box.width),
  );

  // Dấu chấm dẫn dòng có thể đứng trước số ("..150 mg", ".... 13 mcg").
  static final _amountOnlyRe = RegExp(
    r'^[\s.…·:]*([<≤]?\s*\d[\d.,]*\s*(mcg\s*dfe|mcg\s*rae|mg\s*ne|mg|mcg|µg|ug|g|iu|i\.u\.|%)?\s*[†*]*\s*)+$',
    caseSensitive: false,
  );

  /// Có một từ từ 4 chữ cái trở lên (tên chất), không tính đơn vị.
  static final _nameRe = RegExp('[A-Za-z]{4,}');

  /// Cụm chỉ có lượng: số kèm đơn vị hay %, hoặc một số ngắn (đơn vị nằm ở cột riêng). Dãy số dài (mã vạch) không tính.
  static bool _isAmountOnly(String t) =>
      _amountOnlyRe.hasMatch(t) &&
      (RegExp(r'[a-zA-Zµ%]').hasMatch(t) || RegExp(r'^\s*[<≤]?\s*\d[\d.,]{0,5}\s*[†*]*\s*$').hasMatch(t));

  static final _percentLeadRe = RegExp(r'^\s*\d{1,4}\s*%\s*\|?\s*[A-Za-z]{3,}');

  static final _hasAmountRe = RegExp(r'\d[\d.,]*\s*(mg|mcg|µg|ug|g|iu)\b', caseSensitive: false);

  /// Ghép hàng bắt đầu bằng "(" hay "as" vào tên ở trên; ghép hàng chỉ có lượng vào hàng tên gần nhất còn thiếu lượng (trên
  /// hoặc dưới). Hai hàng tên gần ngang nhau thì hàng được ghép là "không chắc".
  static List<LabelRow> _joinWrapped(List<LabelRow> rows) {
    // 1. Tên xuống dòng.
    final named = <LabelRow>[];
    for (final r in rows) {
      final t = r.text.trim();
      if (named.isNotEmpty) {
        final prev = named.last;
        final near = r.box.top - prev.box.bottom < 1.5 * math.max(r.box.height, prev.box.height);
        final continuation = t.startsWith('(') || RegExp(r'^as\s', caseSensitive: false).hasMatch(t);
        if (near && continuation && !_hasAmountRe.hasMatch(prev.text)) {
          named[named.length - 1] = LabelRow(
            '${prev.text} $t',
            prev.box.union(r.box),
            uncertain: prev.uncertain || r.uncertain,
          );
          continue;
        }
      }
      named.add(r);
    }

    // 2. Hàng chỉ có lượng.
    bool amountOnly(LabelRow r) => _amountOnlyRe.hasMatch(r.text.trim()) && _hasAmountRe.hasMatch(r.text);
    bool wantsAmount(LabelRow r) => !amountOnly(r) && !_hasAmountRe.hasMatch(r.text) && _nameRe.hasMatch(r.text);
    final extra = <int, List<(LabelRow, bool)>>{};
    final dropped = <int>{};
    for (var i = 0; i < named.length; i++) {
      final a = named[i];
      if (!amountOnly(a)) continue;
      final h = a.box.height;
      int? pick(int step) {
        for (var j = i + step; j >= 0 && j < named.length; j += step) {
          final r = named[j];
          if (amountOnly(r)) continue;
          final gap = step < 0 ? a.box.top - r.box.bottom : r.box.top - a.box.bottom;
          if (gap > 1.5 * math.max(h, r.box.height)) return null;
          return wantsAmount(r) && !extra.containsKey(j) ? j : null;
        }
        return null;
      }

      final up = pick(-1);
      final down = pick(1);
      if (up == null && down == null) continue;
      double dist(int j) => (named[j].box.bottom - a.box.bottom).abs();
      final int target;
      var unsure = false;
      if (up != null && down != null) {
        final du = dist(up);
        final dd = dist(down);
        target = du <= dd ? up : down;
        unsure = math.max(du, dd) < 2 * math.min(du, dd) + 0.2 * h;
      } else {
        target = (up ?? down)!;
      }
      extra[target] = [(a, unsure)];
      dropped.add(i);
    }
    return [
      for (var i = 0; i < named.length; i++)
        if (!dropped.contains(i))
          extra[i] == null
              ? named[i]
              : LabelRow(
                  '${named[i].text} ${extra[i]!.first.$1.text.trim()}',
                  named[i].box.union(extra[i]!.first.$1.box),
                  uncertain: named[i].uncertain || extra[i]!.first.$2,
                ),
    ];
  }
}
