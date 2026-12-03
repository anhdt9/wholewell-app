import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/services/backup_file_service.dart';

const _channel = 'dev.flutter.pigeon.platform_bridge.FileAccessApi.saveFileFromPath';
const _codec = StandardMessageCodec();

/// Rà tải 2 năm (03/12/2026): xuất dữ liệu lớn ghi dần ra tệp tạm rồi để nền tảng chép, không gửi cả khối byte.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late PlatformBridgeBackupFileService service;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ww_bfs_');
    service = PlatformBridgeBackupFileService(tempDir: () async => tmp);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(_channel, null);
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  void mockPlatform(List<Object?> Function(String path) reply) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(_channel, (msg) async {
      final args = _codec.decodeMessage(msg)! as List<Object?>;
      return _codec.encodeMessage(reply(args[2]! as String));
    });
  }

  Stream<List<int>> chunks() => Stream.fromIterable(['{"a":', '[1,', '2]}']).transform(utf8.encoder);

  test('saveStream ghi đủ nội dung vào tệp tạm, nền tảng chép từ đường dẫn, rồi xóa tệp tạm', () async {
    String? seen;
    mockPlatform((path) {
      seen = File(path).readAsStringSync();
      return ['wholewell-export.json'];
    });
    final name = await service.saveStream(suggestedName: 'x.json', mimeType: 'application/json', content: chunks());
    expect(name, 'wholewell-export.json');
    expect(seen, '{"a":[1,2]}');
    expect(tmp.listSync(), isEmpty);
  });

  test('nhiều mảnh nhỏ và vượt một khối ghi: tệp đủ nội dung, đúng thứ tự', () async {
    String? seen;
    mockPlatform((path) {
      seen = File(path).readAsStringSync();
      return ['x.json'];
    });
    final parts = [for (var i = 0; i < 40000; i++) '${i % 10}'];
    await service.saveStream(
      suggestedName: 'x.json',
      mimeType: 'application/json',
      content: Stream.fromIterable(parts).map(utf8.encode),
    );
    expect(seen, parts.join());
    final big = 'a' * (PlatformBridgeBackupFileService.writeBlockBytes + 7);
    await service.saveStream(
      suggestedName: 'x.json',
      mimeType: 'application/json',
      content: Stream.fromIterable(['[', big, ']']).map(utf8.encode),
    );
    expect(seen, '[$big]');
  });

  test('người dùng hủy: trả null, vẫn xóa tệp tạm', () async {
    mockPlatform((_) => [null]);
    expect(await service.saveStream(suggestedName: 'x.json', mimeType: 'application/json', content: chunks()), isNull);
    expect(tmp.listSync(), isEmpty);
  });

  test('nền tảng báo lỗi hay luồng dữ liệu lỗi: ném lỗi, vẫn xóa tệp tạm', () async {
    mockPlatform((_) => ['write_failed', 'x', null]);
    await expectLater(
      service.saveStream(suggestedName: 'x.json', mimeType: 'application/json', content: chunks()),
      throwsA(isA<PlatformException>()),
    );
    expect(tmp.listSync(), isEmpty);

    mockPlatform((_) => ['never']);
    Stream<List<int>> broken() async* {
      yield utf8.encode('{');
      throw StateError('db');
    }

    await expectLater(
      service.saveStream(suggestedName: 'x.json', mimeType: 'application/json', content: broken()),
      throwsA(isA<StateError>()),
    );
    expect(tmp.listSync(), isEmpty);
  });
}
