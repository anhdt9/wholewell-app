/// Điểm ghi lỗi chung: bộ bắt lỗi toàn cục và các chỗ bỏ qua lỗi có chủ đích gọi [ErrorReporter.report]; app gắn nơi
/// ghi thật (tệp log trên máy) bằng [ErrorReporter.install]. Chưa gắn thì không làm gì (test, chạy nền).
///
/// Không gửi lỗi đi đâu; nơi ghi tự lo không chứa dữ liệu người dùng (chỉ loại lỗi và vị trí trong mã).
abstract final class ErrorReporter {
  static void Function(Object error, StackTrace? stack, String source)? _sink;

  /// Gắn nơi ghi; gọi lại thì thay nơi cũ, `null` để gỡ.
  static void install(void Function(Object error, StackTrace? stack, String source)? sink) => _sink = sink;

  /// Ghi [error] kèm [source] (chỗ bắt lỗi, vd. `today.journalDays`). Không bao giờ ném lỗi.
  static void report(Object error, StackTrace? stack, {required String source}) {
    try {
      _sink?.call(error, stack, source);
    } on Object {
      // Ghi log hỏng thì thôi, không làm hỏng việc đang chạy.
    }
  }
}
