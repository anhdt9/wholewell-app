// Nhật ký lỗi trên máy (rà soát Flutter 08/12/2026, mục 1).
import 'dart:convert';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/services/error_log.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ww_log_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('ghi loại lỗi, chỗ bắt và khung ngăn xếp; không ghi lời báo lỗi (có thể chứa dữ liệu sức khỏe)', () {
    final log = FileErrorLog(File('${dir.path}/logs/errors.log'));
    log.record(StateError('Canxi 1200 mg, Vitamin D3 Hãng A'), StackTrace.current, 'today');
    final text = log.file.readAsStringSync();
    expect(text, contains('[today] StateError'));
    expect(text, contains('error_log_test.dart'));
    expect(text, isNot(contains('Canxi')));
    expect(text, isNot(contains('Hãng A')));
  });

  test('đầy thì xoay vòng sang .1, tổng không quá hai lần giới hạn', () {
    final log = FileErrorLog(File('${dir.path}/errors.log'), maxBytes: 200);
    for (var i = 0; i < 50; i++) {
      log.record(StateError('x'), StackTrace.current, 's$i');
    }
    expect(log.rotated.existsSync(), isTrue);
    expect(log.file.lengthSync() + log.rotated.lengthSync(), lessThan(200 * 2 + 4096));
  });

  test('bộ bắt toàn cục: lỗi trong callback của widget, lỗi Future không ai bắt và ErrorReporter đều vào log', () {
    final savedFlutter = FlutterError.onError;
    final savedPlatform = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = savedFlutter;
      PlatformDispatcher.instance.onError = savedPlatform;
      ErrorReporter.install(null);
    });
    final log = FileErrorLog(File('${dir.path}/errors.log'));
    var forwarded = 0;
    FlutterError.onError = (_) => forwarded++;
    log.installGlobal();

    FlutterError.onError!(FlutterErrorDetails(exception: ArgumentError('Magie 400'), stack: StackTrace.current));
    expect(forwarded, 1, reason: 'vẫn chuyển cho bộ cũ (in ra console khi phát triển)');
    expect(PlatformDispatcher.instance.onError!(const FormatException('Kẽm'), StackTrace.current), isTrue);
    ErrorReporter.report(UnsupportedError('Omega 3'), StackTrace.current, source: 'today.journalDays');

    final text = log.file.readAsStringSync();
    expect(text, contains('[flutter] ArgumentError'));
    expect(text, contains('[uncaught] FormatException'));
    expect(text, contains('[today.journalDays] UnsupportedError'));
    for (final secret in ['Magie', 'Kẽm', 'Omega']) {
      expect(text, isNot(contains(secret)));
    }
  });

  test(
    'đọc bản cũ (.1) trước bản đang ghi, mã hỏng không làm lỗi; trống thì null; xóa cả hai tệp (error-log-export)',
    () async {
      final log = FileErrorLog.inSupportDir(dir);
      expect(log.file.path, endsWith('/logs/errors.log'));
      expect(await log.readAll(), isNull);
      log.file.parent.createSync(recursive: true);
      log.rotated.writeAsStringSync('cũ\n');
      log.file.writeAsBytesSync([...utf8.encode('mới '), 0xff, 0x0a]);
      final text = await log.readAll();
      expect(text, startsWith('cũ\nmới '));
      expect(text, contains('\uFFFD'));
      await log.clear();
      expect(log.file.existsSync() || log.rotated.existsSync(), isFalse);
      expect(await log.readAll(), isNull);
      await log.clear();
    },
  );
}
