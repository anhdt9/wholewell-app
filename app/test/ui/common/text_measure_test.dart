// Đo chữ cho cùng kết quả như TextPainter.
// (Tách từ `audit_flow_perf_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/core/text_measure.dart';

void main() {
  testWidgets('H8: đo chữ cho cùng kết quả như TextPainter', (tester) async {
    const style = TextStyle(fontSize: 14);
    const scaler = TextScaler.linear(1.5);
    final direct = TextPainter(
      text: const TextSpan(text: 'Hôm nay, 3 tháng 12', style: style),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
    )..layout();
    addTearDown(direct.dispose);
    expect(measureTextWidth('Hôm nay, 3 tháng 12', style, scaler: scaler, direction: TextDirection.ltr), direct.width);
    expect(
      measureTextLines('Kẽm 15 · 1 viên', style, maxWidth: 40, scaler: scaler, direction: TextDirection.ltr),
      greaterThan(1),
    );
  });
}
