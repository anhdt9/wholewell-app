import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Tỷ lệ tương phản WCAG giữa hai màu đặc.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
