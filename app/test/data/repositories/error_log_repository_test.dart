// Xuất nhật ký lỗi (đặc tả error-log-export).
import 'dart:convert';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/repositories/error_log_repository.dart';
import 'package:wholewell/data/services/app_info_service.dart';
import 'package:wholewell/data/services/backup_file_service.dart';
import 'package:wholewell/data/services/error_log.dart';

const _info = AppInfo(versionName: '0.1.0', versionCode: 1, flavor: 'prod', osRelease: '15', sdkInt: 35);

void main() {
  final at = DateTime(2026, 12, 12, 9, 5, 7);

  Future<Result<ErrorLogExportOutcome>> export(FileErrorLogRepository repo) => withClock(Clock.fixed(at), repo.export);

  test('nhật ký trống: không mở hộp chọn tệp', () async {
    final files = FakeBackupFileService();
    final repo = FileErrorLogRepository(log: FakeErrorLogService(), appInfo: FakeAppInfoService(_info), files: files);
    expect(((await export(repo)) as Ok<ErrorLogExportOutcome>).value, ErrorLogExportOutcome.empty);
    expect(files.savedFiles, isEmpty);
  });

  test('tệp: tên theo giờ, chữ thường UTF-8, ba dòng đầu rồi dòng trống rồi nhật ký; không xóa nhật ký', () async {
    final files = FakeBackupFileService();
    final log = FakeErrorLogService('2026-12-12T08:00:00 [today] StateError\n  #0 a.dart:1\n');
    final repo = FileErrorLogRepository(log: log, appInfo: FakeAppInfoService(_info), files: files);
    expect(((await export(repo)) as Ok<ErrorLogExportOutcome>).value, ErrorLogExportOutcome.saved);
    final f = files.savedFiles.single;
    expect(f.suggestedName, 'wholewell-nhat-ky-loi-20261212-0905.txt');
    expect(f.mimeType, 'text/plain');
    expect(
      utf8.decode(f.bytes),
      'WholeWell 0.1.0 (1), bản prod\n'
      'Android 15 (API 35)\n'
      'Xuất lúc 2026-12-12T09:05:07.000\n'
      '\n'
      '2026-12-12T08:00:00 [today] StateError\n  #0 a.dart:1\n',
    );
    expect(log.clears, 0);
  });

  test('không lấy được phiên bản: vẫn xuất, ghi "không rõ"', () {
    final text = errorLogFileText(info: null, exportedAt: at, log: 'x');
    expect(text, startsWith('WholeWell (không rõ phiên bản)\nAndroid (không rõ phiên bản)\n'));
  });

  test('hủy chọn chỗ lưu: cancelled; lỗi đọc hoặc ghi: lỗi, không ném', () async {
    final files = FakeBackupFileService()..cancelSave = true;
    final log = FakeErrorLogService('x');
    final repo = FileErrorLogRepository(log: log, appInfo: FakeAppInfoService(), files: files);
    expect(((await export(repo)) as Ok<ErrorLogExportOutcome>).value, ErrorLogExportOutcome.cancelled);
    files
      ..cancelSave = false
      ..saveError = const FileSystemException('đầy');
    expect(await export(repo), isA<Err<ErrorLogExportOutcome>>());
    log.readError = const FileSystemException('không đọc được');
    expect(await export(repo), isA<Err<ErrorLogExportOutcome>>());
  });

  test('tệp xuất không có lời báo lỗi: ghi lỗi có tên chất qua nhật ký thật rồi xuất', () async {
    final dir = Directory.systemTemp.createTempSync('ww_logx_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final log = FileErrorLog.inSupportDir(dir)
      ..record(StateError('Canxi 1200 mg, Vitamin D3 Hãng A'), StackTrace.current, 'today');
    final files = FakeBackupFileService();
    final repo = FileErrorLogRepository(log: log, appInfo: FakeAppInfoService(_info), files: files);
    await export(repo);
    final text = utf8.decode(files.savedFiles.single.bytes);
    expect(text, contains('[today] StateError'));
    for (final secret in ['Canxi', '1200', 'Hãng A']) {
      expect(text, isNot(contains(secret)));
    }
  });
}
