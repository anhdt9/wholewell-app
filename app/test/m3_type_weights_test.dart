/// Độ đậm chữ theo thang M3: chỉ 400 (regular) và 500 (medium). Kiểm toán M3 06/12/2026, mục F1
/// (docs/design/audit-m3-2026-12-06.md): không đặt 600, 700 hay `bold` trong mã giao diện.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mã giao diện không dùng độ đậm ngoài 400 và 500', () {
    final heavy = RegExp(r'FontWeight\.(w[6-9]00|bold)');
    final offenders = <String>[];
    for (final root in ['lib', '../packages/design_system/lib']) {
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
