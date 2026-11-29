/// Sao lưu tệp mã hóa và Google Drive (PR 6.2).
///
/// Tới PR 6.9, bản thật là `AppStateBackupRepository` (lớp chuyển tiếp, refactor-plan mục 6): chuyển lời gọi sang
/// `AppState`, nơi còn giữ phiên CSDL, tài khoản Drive và cờ chờ xóa. Kiểu kết quả là kiểu của app, để ViewModel và
/// widget không phải import `journal_db.dart`.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../platform/backup_provider.dart';

export '../../platform/backup_provider.dart' show CloudBackupInfo, GoogleAuthAccount, PickedBackupFile;

/// Kết quả khôi phục từ tệp hoặc Drive.
enum RestoreResult {
  succeeded,

  /// Sai mã khôi phục hoặc tệp hỏng (không phân biệt được).
  wrongSecretOrCorrupted,

  /// Tệp do bản app mới hơn tạo.
  needsUpdate,
  failed,
}

/// Kết quả đăng nhập Google Drive.
enum DriveSignInResult { signedIn, cancelled, networkError, failed }

/// Trạng thái Drive và thao tác sao lưu. Báo người nghe khi tài khoản Drive hoặc cờ chờ xóa đổi.
abstract interface class BackupRepository implements Listenable {
  /// Có CSDL mã hóa đang mở để xuất ra tệp.
  bool get canBackupToFile;

  /// Máy có kho khóa để tạo CSDL từ bản sao lưu.
  bool get canRestoreFromFile;

  /// Tài khoản Google đang đăng nhập (null: chưa đăng nhập).
  GoogleAuthAccount? get driveAccount;

  /// Còn bản trên Drive chưa xóa được (mất mạng hoặc hết phiên).
  bool get pendingDriveDelete;

  /// Cần đăng nhập lại mới xóa được bản trên Drive.
  bool get pendingDriveDeleteNeedsReauth;

  /// Mã khôi phục 24 ký tự mới.
  String newRecoveryKey();

  /// Mã hóa và lưu ra tệp; trả tên tệp, null khi chưa lưu (người dùng hủy chọn nơi lưu).
  Future<Result<String?>> createFileBackup(String secret);

  /// Xuất dữ liệu ra tệp JSON đọc được (không mã hóa); trả tên tệp, null khi chưa lưu (hủy hoặc chưa mở dữ liệu).
  Future<Result<String?>> exportReadableJson();

  /// Chọn tệp `.wwbackup`; null khi người dùng hủy.
  Future<Result<PickedBackupFile?>> pickBackupFile();

  Future<Result<RestoreResult>> restoreFromFile(Uint8List bytes, String secret);

  /// Đăng nhập Google Drive; [switchAccount] đăng xuất trước để chọn tài khoản khác.
  Future<Result<DriveSignInResult>> signInDrive({bool switchAccount = false});

  /// Lưu đồng ý bật sao lưu Drive.
  Future<Result<void>> grantDriveConsent();

  Future<Result<void>> createDriveBackup(String secret);

  Future<Result<List<CloudBackupInfo>>> listDriveBackups();

  Future<Result<RestoreResult>> restoreFromDrive(String backupId, String secret);

  /// Tắt Drive trên máy; trả `false` khi người dùng chọn xóa bản trên Drive mà chưa xóa được (đã ghi cờ chờ xóa).
  Future<Result<bool>> disconnectDrive({required bool deleteRemoteBackups});

  /// Xử lý cờ chờ xóa: đăng nhập lại để xóa ([interactiveSignIn]) hoặc bỏ cờ (người dùng tự xóa). Trả `true` khi xong.
  Future<Result<bool>> resolvePendingDriveDelete({required bool interactiveSignIn});
}
