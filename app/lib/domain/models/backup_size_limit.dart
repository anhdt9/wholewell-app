/// Bản sao lưu vượt giới hạn mà app khôi phục được (đặc tả audit-logic-2026-12, mục 4): không tạo tệp, không tải lên.
library;

class BackupSizeLimitExceeded implements Exception {
  const BackupSizeLimitExceeded();

  @override
  String toString() => 'BackupSizeLimitExceeded';
}
