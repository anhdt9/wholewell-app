/// Độ đậm chữ: thang chữ của `design_system` có 400, 500, 600, 700 (thiết kế dai-tu-giao-dien, thay mục F1 của kiểm
/// toán M3 06/12/2026). Mã màn hình của app dùng vai chữ của theme, không tự đặt 600, 700 hay `bold`.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mã màn hình không tự đặt độ đậm 600, 700 (chỉ thang chữ của design_system)', () {
    final heavy = RegExp(r'FontWeight\.(w[6-9]00|bold)');
    final offenders = <String>[];
    for (final root in ['lib']) {
      for (final file in Directory(root).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart') || file.path.contains('l10n')) continue;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (heavy.hasMatch(lines[i])) offenders.add('${file.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
