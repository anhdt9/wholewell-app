import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:platform_bridge/platform_bridge.dart';

void main() {
  test('PbKeyStoreConfig và PbKeyReadReply mã hóa, giải mã giữ nguyên giá trị', () {
    final cfg = PbKeyStoreConfig(alias: 'a', fileName: 'f.bin');
    final back = PbKeyStoreConfig.decode(cfg.encode());
    expect(back.alias, 'a');
    expect(back.fileName, 'f.bin');

    final reply = PbKeyReadReply(status: PbKeyStatus.present, key: Uint8List.fromList(List.filled(32, 7)));
    final r = PbKeyReadReply.decode(reply.encode());
    expect(r.status, PbKeyStatus.present);
    expect(r.key, hasLength(32));
  });

  test('lib/ không import gì riêng của app (khung: chỉ Flutter, meta và mã Pigeon)', () {
    final directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      for (final m in directive.allMatches(f.readAsStringSync())) {
        final uri = m[1]!;
        if (uri.contains(':') &&
            !uri.startsWith('dart:') &&
            !uri.startsWith('package:flutter/') &&
            !uri.startsWith('package:meta/')) {
          bad.add('${f.path}: $uri');
        }
      }
    }
    expect(bad, isEmpty);
  });
}
