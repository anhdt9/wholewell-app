/// Kết quả xuất nhật ký lỗi (đặc tả error-log-export).
library;

enum ErrorLogExportOutcome {
  /// Chưa có lỗi nào được ghi: không mở hộp chọn tệp.
  empty,

  /// Người dùng đóng hộp chọn tệp: không báo gì.
  cancelled,

  /// Đã lưu tệp.
  saved,
}
