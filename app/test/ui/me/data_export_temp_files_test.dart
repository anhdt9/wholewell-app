// Xuất dữ liệu: dọn tệp JSON và ảnh nhãn tạm.
// (Tách từ `audit_chat_luong_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/services/error_log.dart';

import '../../helpers/pump_app.dart';

void main() {
  final pack = testPack;

  group('mục 3: tệp JSON tạm khi xuất', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('ww_export_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('tệp tạm còn sót (app bị đóng lúc bộ chọn đang mở) bị xóa; tệp khác trong thư mục tạm giữ nguyên', () async {
      final service = PlatformBridgeBackupFileService(tempDir: () async => tmp);
      final left = File('${tmp.path}/${PlatformBridgeBackupFileService.exportTempName}')..writeAsStringSync('{}');
      final other = File('${tmp.path}/other.tmp')..writeAsStringSync('x');
      await service.purgeTempFiles();
      expect(left.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      await service.purgeTempFiles(); // không có tệp: không lỗi
    });

    test('mở app và xóa toàn bộ dữ liệu đều dọn tệp tạm (cả ảnh nhãn)', () async {
      final files = FakeBackupFileService();
      final ocr = FakeOcrService();
      final errorLog = FakeErrorLogService('x');
      final state = testApp(pack: pack, backupFiles: files, ocr: ocr, errorLog: errorLog);
      addTearDown(state.dispose);
      await state.start();
      await Future<void>.delayed(Duration.zero);
      expect((files.purgeCalls, ocr.purgeCalls), (1, 1));
      expect(errorLog.clears, 0, reason: 'mở app không xóa nhật ký lỗi');
      await state.clear();
      expect((files.purgeCalls, ocr.purgeCalls), (2, 2));
      // Xóa toàn bộ dữ liệu xóa cả nhật ký lỗi (đặc tả error-log-export).
      expect(errorLog.clears, 1);
    });
  });
}
