/// Nhật ký lỗi trên máy (rà soát Flutter 08/12/2026, mục 1): lỗi Dart không làm app sập nên Play Console không thấy;
/// app ghi chúng vào một tệp xoay vòng trong thư mục riêng, không gửi đi đâu (không dùng SDK báo lỗi bên thứ ba).
///
/// Mỗi dòng chỉ có giờ, chỗ bắt lỗi, loại lỗi và các khung ngăn xếp (tệp, dòng trong mã). **Không ghi nội dung lời báo
/// lỗi**, vì lời báo có thể chứa tên chất, lượng, tên sản phẩm hay hồ sơ.
library;

import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class FileErrorLog {
  FileErrorLog(this.file, {this.maxBytes = 256 * 1024, this.maxFrames = 16});

  /// Tệp đang ghi; đầy thì đổi thành `<tên>.1` (thay bản cũ), nên tổng dung lượng không quá hai lần [maxBytes].
  final File file;
  final int maxBytes;
  final int maxFrames;

  File get rotated => File('${file.path}.1');

  /// Ghi một lỗi. Không ném lỗi.
  void record(Object error, StackTrace? stack, String source) {
    try {
      final b = StringBuffer()..writeln('${clock.now().toIso8601String()} [$source] ${error.runtimeType}');
      if (stack != null) {
        final frames = stack.toString().split('\n').where((l) => l.trim().isNotEmpty).take(maxFrames);
        for (final f in frames) {
          b.writeln('  ${f.trim()}');
        }
      }
      file.parent.createSync(recursive: true);
      if (file.existsSync() && file.lengthSync() > maxBytes) file.renameSync(rotated.path);
      // Không `flush`: đợi ghi xuống bộ nhớ flash có thể mất hàng chục ms trên luồng giao diện khi lỗi dồn dập (rà soát
      // 09/12/2026, mục 9.2). Dòng đã vào bộ đệm của hệ điều hành vẫn còn khi app sập ngay sau đó.
      file.writeAsStringSync(b.toString(), mode: FileMode.append);
    } on Object {
      // Không ghi được (hết chỗ, quyền): bỏ qua.
    }
  }

  /// Gắn làm bộ bắt lỗi toàn cục: lỗi khi dựng hay trong callback của widget (`FlutterError.onError`), lỗi không ai bắt
  /// của Future, `Timer` (`PlatformDispatcher.onError`), và mọi chỗ gọi [ErrorReporter.report]. App vẫn chạy tiếp.
  void installGlobal() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      record(details.exception, details.stack, 'flutter');
      previous?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      record(error, stack, 'uncaught');
      if (kDebugMode) debugPrint('Lỗi không ai bắt: $error\n$stack');
      return true;
    };
    ErrorReporter.install(record);
  }
}

/// Tệp log trong thư mục riêng của app (`filesDir/logs/errors.log`, không vào sao lưu tự động), gắn làm bộ bắt lỗi toàn
/// cục. Không lấy được thư mục thì thôi (app vẫn chạy).
Future<FileErrorLog?> installAppErrorLog() async {
  try {
    final dir = await getApplicationSupportDirectory();
    return FileErrorLog(File('${dir.path}/logs/errors.log'))..installGlobal();
  } on Object {
    return null;
  }
}
