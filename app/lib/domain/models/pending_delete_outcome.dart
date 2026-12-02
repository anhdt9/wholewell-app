/// Kết quả xử lý cờ chờ xóa bản sao lưu trên Google Drive (kiểm toán 02/12/2026, phần D).
library;

enum PendingDeleteStatus {
  /// Đã xóa bản trên Drive (hoặc người dùng bỏ cờ).
  deleted,

  /// Chưa xóa được (mất mạng, hủy đăng nhập, lỗi); cờ còn.
  failed,

  /// Tài khoản vừa đăng nhập không phải tài khoản đã yêu cầu xóa: không xóa gì, cờ còn.
  wrongAccount,

  /// Cờ chưa ghi tài khoản: cần người dùng xác nhận đúng tài khoản ([PendingDeleteOutcome.email]) trước khi xóa.
  needsConfirm,

  /// Người dùng không xác nhận: không xóa gì, cờ còn.
  cancelled,
}

class PendingDeleteOutcome {
  final PendingDeleteStatus status;

  /// Email tài khoản đang đăng nhập (chỉ khi [PendingDeleteStatus.needsConfirm]).
  final String? email;

  const PendingDeleteOutcome(this.status, {this.email});

  static const deleted = PendingDeleteOutcome(PendingDeleteStatus.deleted);
  static const failed = PendingDeleteOutcome(PendingDeleteStatus.failed);
  static const wrongAccount = PendingDeleteOutcome(PendingDeleteStatus.wrongAccount);
  static const cancelled = PendingDeleteOutcome(PendingDeleteStatus.cancelled);

  bool get isDeleted => status == PendingDeleteStatus.deleted;
}
