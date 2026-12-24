/// Độ cong của bảng trên ảnh nhãn (đặc tả label-reading-accuracy, mục 1, "Nắn bảng cong").
///
/// Nhãn dán quanh lọ, hay ảnh chụp chéo, làm hàng chữ thành đường cong: cột số ở bên phải lệch lên hay xuống so với tên
/// chất cả một hàng. Các hàng trong một bảng cong gần giống nhau, nên ước một độ cong chung cho cả bảng rồi trừ đi, thay
/// vì kéo dài từng hàng theo độ nghiêng riêng (chữ ngắn báo góc không đáng tin).
library;

import 'dart:math' as math;

/// Một từ của dòng OCR: tâm (đã xoay thẳng theo góc chung), bề rộng và chiều cao hộp thẳng trên ảnh gốc.
typedef LabelWord = ({double x, double y, double width, double height});

/// Các từ nằm trên cùng một hàng chữ và chiều cao chữ của hàng.
typedef LabelWordRow = ({List<LabelWord> words, double textHeight});

/// Độ lệch dọc của từng điểm so với hàng đã nắn thẳng: `u·(k0 + k2·v) + u²·(k1 + k3·v)`, với u, v là x, y đưa về -1..1
/// trong vùng có chữ. Bốn hệ số: nghiêng, võng, và hai thứ đó đổi dần từ trên xuống dưới (phối cảnh).
class LabelBend {
  final double _midX;
  final double _halfX;
  final double _midY;
  final double _halfY;
  final List<double> _k;
  const LabelBend._(this._midX, this._halfX, this._midY, this._halfY, this._k);

  /// Cột số nằm ngoài bề ngang cột tên đã đo: kéo dài theo đường cong tới chừng này lần nửa bề ngang, xa hơn thì theo
  /// tiếp tuyến (sai số của độ võng tăng theo bình phương khoảng cách).
  static const _maxU = 3.0;

  double _u(double x) => (x - _midX) / _halfX;
  double _v(double y) => ((y - _midY) / _halfY).clamp(-1.3, 1.3);

  /// Độ lệch dọc tại (x, y).
  double at(double x, double y) {
    final u = _u(x).clamp(-_maxU, _maxU);
    final v = _v(y);
    final inside = u * (_k[0] + _k[2] * v) + u * u * (_k[1] + _k[3] * v);
    return inside + (x - _midX - u * _halfX) * slopeAt(x, y);
  }

  /// Độ dốc của hàng chữ tại (x, y).
  double slopeAt(double x, double y) {
    final u = _u(x).clamp(-_maxU, _maxU);
    final v = _v(y);
    return (_k[0] + _k[2] * v + 2 * u * (_k[1] + _k[3] * v)) / _halfX;
  }

  /// Tung độ của hàng chữ chứa [words] sau khi nắn.
  double levelOf(List<LabelWord> words) => words.map((w) => w.y - at(w.x, w.y)).reduce((a, b) => a + b) / words.length;

  /// Ước độ cong chung của các hàng: sau khi nắn, các từ của một hàng phải thẳng hàng. Bình phương tối thiểu, giảm dần
  /// trọng số của từ lệch xa. [left], [right]: hai mép của bảng, có thể rộng hơn các hàng đã cho. Null khi ít hơn bốn
  /// hàng, cả bảng đã phẳng, hay độ cong không rõ hơn sai số vị trí từ.
  static LabelBend? fit(List<LabelWordRow> rows, {required double left, required double right}) {
    if (rows.length < 4) return null;
    final xs = [
      for (final r in rows)
        for (final w in r.words) w.x,
    ];
    final mids = [for (final r in rows) r.words.map((w) => w.y).reduce((a, b) => a + b) / r.words.length];
    final from = xs.reduce(math.min);
    final to = xs.reduce(math.max);
    final top = mids.reduce(math.min);
    final bottom = mids.reduce(math.max);
    final h = median([for (final r in rows) r.textHeight]);
    if (to <= from || bottom <= top || h <= 0) return null;
    LabelBend bendWith(List<double> k) =>
        LabelBend._((from + to) / 2, (to - from) / 2, (top + bottom) / 2, (bottom - top) / 2, k);

    // Mỗi từ một phương trình: y trừ trung bình của hàng = tổng hệ số nhân (cơ sở trừ trung bình cơ sở của hàng).
    final norm = bendWith(const [0, 0, 0, 0]);
    final equations = <_Equation>[];
    for (final (i, r) in rows.indexed) {
      final v = norm._v(mids[i]);
      final basis = [
        for (final u in r.words.map((w) => norm._u(w.x))) [u, u * u, u * v, u * u * v],
      ];
      final mean = [for (var m = 0; m < 4; m++) basis.map((b) => b[m]).reduce((a, b) => a + b) / basis.length];
      // Chữ to (tiêu đề) thì tâm từ lệch nhiều hơn.
      final weight = math.pow(h / math.max(r.textHeight, h), 2).toDouble();
      for (final (j, b) in basis.indexed) {
        equations.add((basis: [for (var m = 0; m < 4; m++) b[m] - mean[m]], y: r.words[j].y - mids[i], weight: weight));
      }
    }

    var k = List<double>.filled(4, 0);
    for (var round = 0; round < 6; round++) {
      final a = List.generate(4, (_) => List<double>.filled(5, 0));
      for (final e in equations) {
        final off = _residual(e, k).abs();
        final w = e.weight * (round == 0 || off <= 0.15 * h ? 1 : 0.15 * h / off);
        for (var i = 0; i < 4; i++) {
          for (var j = 0; j < 4; j++) {
            a[i][j] += w * e.basis[i] * e.basis[j];
          }
          a[i][4] += w * e.basis[i] * e.y;
        }
      }
      // Ít chữ thì nghiêng về phẳng, nhất là hai hệ số phối cảnh.
      for (var i = 0; i < 4; i++) {
        a[i][i] += i < 2 ? 0.05 : 0.25;
      }
      k = _solve(a);
    }

    final bend = bendWith(k);
    // Lệch chưa tới 1/4 chiều cao chữ thì cách ghép theo đáy chữ đã đúng.
    final offsets = [
      for (final x in [math.min(left, from), (from + to) / 2, math.max(right, to)])
        for (final y in [top, (top + bottom) / 2, bottom]) bend.at(x, y),
    ];
    if (offsets.reduce(math.max) - offsets.reduce(math.min) < 0.25 * h) return null;
    double cost(List<double> k) => equations
        .map((e) => e.weight * math.pow(math.min(_residual(e, k).abs(), 0.5 * h), 2))
        .fold(0, (sum, c) => sum + c);
    final after = cost(k);
    final free = equations.length - rows.length - 4;
    if (free < 4 || cost(const [0, 0, 0, 0]) - after < 40 * after / free) return null;
    return bend;
  }

  static double _residual(_Equation e, List<double> k) {
    var r = e.y;
    for (var m = 0; m < 4; m++) {
      r -= k[m] * e.basis[m];
    }
    return r;
  }

  /// Giải hệ tuyến tính [a] (cột cuối là vế phải) bằng khử Gauss. Đường chéo đã cộng thêm nên hệ luôn có nghiệm.
  static List<double> _solve(List<List<double>> a) {
    final n = a.length;
    for (var i = 0; i < n; i++) {
      var pivot = i;
      for (var r = i + 1; r < n; r++) {
        if (a[r][i].abs() > a[pivot][i].abs()) pivot = r;
      }
      final row = a[pivot];
      a[pivot] = a[i];
      a[i] = row;
      for (var r = i + 1; r < n; r++) {
        final f = a[r][i] / a[i][i];
        for (var c = i; c <= n; c++) {
          a[r][c] -= f * a[i][c];
        }
      }
    }
    final x = List<double>.filled(n, 0);
    for (var i = n - 1; i >= 0; i--) {
      var v = a[i][n];
      for (var c = i + 1; c < n; c++) {
        v -= a[i][c] * x[c];
      }
      x[i] = v / a[i][i];
    }
    return x;
  }

  static double median(List<double> values) {
    final sorted = [...values]..sort();
    return sorted[sorted.length ~/ 2];
  }
}

typedef _Equation = ({List<double> basis, double y, double weight});
