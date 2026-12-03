/// Đo chữ để chọn bố cục (nút cạnh tên hay dưới tên, nhãn ngắn hay đầy đủ): tạo `TextPainter`, đo, rồi `dispose`; nhớ
/// kết quả theo chữ, kiểu chữ, cỡ chữ hệ thống và bề rộng, để dựng lại màn không đo lại (rà soát 03/12, H8).
library;

import 'package:material_ui/material_ui.dart';

const _maxEntries = 256;
final _widths = <(String, TextStyle?, double, TextDirection), double>{};
final _lines = <(String, TextStyle?, double, TextDirection, double), int>{};

V _remember<K, V>(Map<K, V> cache, K key, V Function() compute) {
  final hit = cache.remove(key);
  if (hit != null) return cache[key] = hit;
  if (cache.length >= _maxEntries) cache.remove(cache.keys.first);
  return cache[key] = compute();
}

T _measure<T>(
  String text,
  TextStyle? style,
  TextScaler scaler,
  TextDirection direction,
  double maxWidth,
  T Function(TextPainter p) read,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textScaler: scaler,
    textDirection: direction,
  )..layout(maxWidth: maxWidth);
  try {
    return read(painter);
  } finally {
    painter.dispose();
  }
}

/// Bề rộng của [text] trên một dòng.
double measureTextWidth(
  String text,
  TextStyle? style, {
  required TextScaler scaler,
  required TextDirection direction,
}) => _remember(_widths, (
  text,
  style,
  scaler.scale(1),
  direction,
), () => _measure(text, style, scaler, direction, double.infinity, (p) => p.width));

/// Số dòng của [text] khi xuống dòng trong bề rộng [maxWidth].
int measureTextLines(
  String text,
  TextStyle? style, {
  required double maxWidth,
  required TextScaler scaler,
  required TextDirection direction,
}) => _remember(_lines, (
  text,
  style,
  scaler.scale(1),
  direction,
  maxWidth,
), () => _measure(text, style, scaler, direction, maxWidth, (p) => p.computeLineMetrics().length));
