/// Cỡ chữ riêng của app (đặc tả co-chu-rieng): các mức của thanh cỡ chữ trong Cài đặt của máy và cỡ thật của từng cỡ chữ
/// ở mỗi mức. Từ Android 14 chữ đã lớn phóng ít hơn chữ nhỏ, nên mỗi mức là một bảng chứ không chỉ một hệ số.
library;

import 'dart:math' as math;

/// Một mức cỡ chữ: hệ số [scale] và [sizes], cỡ hiện ra của chữ cỡ 1, 2, 3…
class TextScaleLevel {
  const TextScaleLevel(this.scale, this.sizes);

  /// Mọi cỡ chữ phóng như nhau (Android 13 trở xuống).
  TextScaleLevel.linear(this.scale) : sizes = [scale];

  final double scale;
  final List<double> sizes;

  /// Cỡ hiện ra của chữ cỡ [fontSize]: nội suy giữa hai cỡ liền nhau; ngoài bảng thì theo tỷ lệ của cỡ cuối (như Android).
  double apply(double fontSize) {
    if (fontSize <= 0) return 0;
    if (fontSize >= sizes.length) return fontSize * sizes.last / sizes.length;
    final i = fontSize.floor();
    final below = i == 0 ? 0.0 : sizes[i - 1];
    return below + (sizes[i] - below) * (fontSize - i);
  }

  int get percent => (scale * 100).round();
}

/// Các mức của máy, từ nhỏ tới lớn.
class TextScales {
  TextScales(Iterable<TextScaleLevel> levels)
    : levels = List.unmodifiable(<TextScaleLevel>[...levels]..sort((a, b) => a.scale.compareTo(b.scale))),
      assert(levels.isNotEmpty, 'cần ít nhất một mức');

  /// Bảy mức của Android gốc, dùng khi không hỏi được máy.
  static final standard = TextScales([
    for (final s in const [0.85, 1.0, 1.15, 1.3, 1.5, 1.8, 2.0]) TextScaleLevel.linear(s),
  ]);

  final List<TextScaleLevel> levels;

  /// Nấc gần [scale] nhất.
  int nearestIndex(double scale) {
    var best = 0;
    for (var i = 1; i < levels.length; i++) {
      if ((levels[i].scale - scale).abs() < (levels[best].scale - scale).abs()) best = i;
    }
    return best;
  }

  /// Mức [scale]; không có trên máy này (vd. khôi phục bản sao lưu của máy khác) thì nội suy giữa hai mức liền kề, ngoài
  /// khoảng thì phóng đều (cách Android làm với mức lạ).
  TextScaleLevel at(double scale) {
    final near = levels[nearestIndex(scale)];
    if ((near.scale - scale).abs() < 0.005) return near;
    if (scale < levels.first.scale || scale > levels.last.scale) return TextScaleLevel.linear(scale);
    final high = levels.indexWhere((l) => l.scale > scale);
    final (a, b) = (levels[high - 1], levels[high]);
    final t = (scale - a.scale) / (b.scale - a.scale);
    final count = math.max(a.sizes.length, b.sizes.length);
    return TextScaleLevel(scale, [
      for (var size = 1; size <= count; size++)
        a.apply(size.toDouble()) + (b.apply(size.toDouble()) - a.apply(size.toDouble())) * t,
    ]);
  }

  /// Đọc giá trị đã lưu; thiếu hay lạ thì null (dùng cỡ chữ của máy).
  static double? fromStored(String? value) {
    final v = value == null ? null : double.tryParse(value);
    return v != null && v >= 0.5 && v <= 3 ? v : null;
  }
}
