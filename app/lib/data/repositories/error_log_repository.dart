/// Xuất nhật ký lỗi trên máy ra tệp chữ qua hộp chọn tệp của hệ thống (đặc tả error-log-export). App không gửi đi
/// đâu; tệp chỉ có phiên bản app, Android, giờ xuất và nội dung nhật ký (không có lời báo lỗi, dữ liệu sức khỏe).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';

import '../../domain/models/error_log_export_outcome.dart';
import '../services/app_info_service.dart';
import '../services/backup_file_service.dart';
import '../services/error_log.dart';

export '../../domain/models/error_log_export_outcome.dart';

abstract interface class ErrorLogRepository {
  /// Đọc nhật ký, mở hộp chọn chỗ lưu và ghi tệp. Nhật ký trống thì không mở hộp chọn.
  Future<Result<ErrorLogExportOutcome>> export();
}

class FileErrorLogRepository implements ErrorLogRepository {
  FileErrorLogRepository({
    required ErrorLogService log,
    required AppInfoService appInfo,
    required BackupFileService files,
  }) : _log = log,
       _appInfo = appInfo,
       _files = files;

  final ErrorLogService _log;
  final AppInfoService _appInfo;
  final BackupFileService _files;

  @override
  Future<Result<ErrorLogExportOutcome>> export() async {
    try {
      final content = await _log.readAll();
      if (content == null) return const Result.ok(ErrorLogExportOutcome.empty);
      final now = clock.now();
      final text = errorLogFileText(info: await _appInfo.read(), exportedAt: now, log: content);
      final saved = await _files.saveFile(
        suggestedName: errorLogFileName(now),
        mimeType: 'text/plain',
        bytes: Uint8List.fromList(utf8.encode(text)),
      );
      return Result.ok(saved == null ? ErrorLogExportOutcome.cancelled : ErrorLogExportOutcome.saved);
    } on Exception catch (e) {
      return Result.error(e);
    } on Object catch (e) {
      return Result.error(UnknownException('$e', cause: e));
    }
  }
}

/// `wholewell-nhat-ky-loi-YYYYMMDD-HHmm.txt`.
String errorLogFileName(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'wholewell-nhat-ky-loi-${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}.txt';
}

/// Ba dòng đầu (phiên bản app, Android, giờ xuất), một dòng trống, rồi nhật ký.
String errorLogFileText({required AppInfo? info, required DateTime exportedAt, required String log}) {
  final app = info == null
      ? 'WholeWell (không rõ phiên bản)'
      : 'WholeWell ${info.versionName} (${info.versionCode})${info.flavor.isEmpty ? '' : ', bản ${info.flavor}'}';
  final os = info == null ? 'Android (không rõ phiên bản)' : 'Android ${info.osRelease} (API ${info.sdkInt})';
  return '$app\n$os\nXuất lúc ${exportedAt.toIso8601String()}\n\n$log';
}
