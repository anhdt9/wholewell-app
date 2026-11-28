/// Lỗi tầng dữ liệu, đã phân loại (ADR 0006). UI tự chọn lời hiển thị theo loại; [message] chỉ để ghi lỗi.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;

  /// Lỗi gốc (nếu có), giữ để chẩn đoán.
  final Object? cause;

  /// Tên loại lỗi (không dùng `runtimeType`, vì bị đổi tên khi obfuscate).
  String get kind;

  @override
  String toString() => '$kind: $message';
}

/// Không đọc hay ghi được dữ liệu trên máy; [full] khi bộ nhớ máy đầy.
final class StorageException extends AppException {
  const StorageException(super.message, {this.full = false, super.cause});
  final bool full;

  @override
  String get kind => 'StorageException';
}

/// Dữ liệu vào không hợp lệ (vd. lượng âm, thiếu đơn vị).
final class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause});

  @override
  String get kind => 'ValidationException';
}

/// Người dùng chưa cấp quyền (camera, thông báo…).
final class PermissionException extends AppException {
  const PermissionException(super.message, {super.cause});

  @override
  String get kind => 'PermissionException';
}

/// Tính năng hay dịch vụ không có trên máy hoặc tạm không dùng được (mạng, mô hình AI…).
final class UnavailableException extends AppException {
  const UnavailableException(super.message, {super.cause});

  @override
  String get kind => 'UnavailableException';
}

/// Lỗi chưa phân loại.
final class UnknownException extends AppException {
  const UnknownException(super.message, {super.cause});

  @override
  String get kind => 'UnknownException';
}
