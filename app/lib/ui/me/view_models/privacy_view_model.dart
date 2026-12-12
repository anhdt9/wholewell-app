/// ViewModel của màn Quyền riêng tư (`Tôi -> Quyền riêng tư`), PR 6.8b.
///
/// Đồng ý đã cho, trạng thái Google Drive và thẻ chờ xóa Drive, xuất dữ liệu JSON, xuất nhật ký lỗi, rút đồng ý và xóa
/// toàn bộ dữ liệu.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/error_log_repository.dart';
import '../../../domain/models/pending_delete_outcome.dart';
import '../../../data/repositories/onboarding_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';

class PrivacyViewModel extends ChangeNotifier {
  PrivacyViewModel({
    required SettingsRepository settings,
    required BackupRepository backup,
    required OnboardingRepository onboarding,
    required ErrorLogRepository errorLog,
  }) : _backup = backup {
    _settings = settings.watch(notifyListeners);
    _backup.addListener(notifyListeners);
    exportData = Command0(_backup.exportReadableJson);
    exportErrorLog = Command0(errorLog.export);
    wipeAll = Command1((deleteDrive) => onboarding.withdrawConsentAndReset(deleteDriveBackup: deleteDrive));
    resolvePendingDriveDelete = Command1(
      (interactive) => _backup.resolvePendingDriveDelete(interactiveSignIn: interactive),
    );
    confirmPendingDriveDelete = Command1((confirm) => _backup.confirmPendingDriveDelete(confirm: confirm));
  }

  final BackupRepository _backup;
  late final CacheHandle<SettingsData> _settings;

  /// Xuất dữ liệu ra tệp JSON; kết quả là tên tệp, null khi chưa lưu.
  late final Command0<String?> exportData;

  /// Xuất nhật ký lỗi ra tệp chữ (đặc tả error-log-export). Không tính vào [busy]: các dòng khác vẫn bấm được.
  late final Command0<ErrorLogExportOutcome> exportErrorLog;

  /// Rút đồng ý hoặc xóa toàn bộ dữ liệu; tham số: xóa cả bản trên Google Drive. Kết quả `false` khi bản trên Drive
  /// chưa xóa được.
  late final Command1<bool, bool> wipeAll;

  /// ViewModel và các lệnh của màn, gộp một lần cho `ListenableBuilder` (rà soát 09/12/2026, mục 9.1).
  late final Listenable changes = Listenable.merge([this, exportData, exportErrorLog, wipeAll]);

  /// Thẻ chờ xóa Drive: `true` đăng nhập lại để xóa, `false` bỏ cờ. Kết quả `true` khi xong.
  late final Command1<PendingDeleteOutcome, bool> resolvePendingDriveDelete;

  /// Trả lời hộp xác nhận xóa bản trên Drive (sau `needsConfirm`).
  late final Command1<PendingDeleteOutcome, bool> confirmPendingDriveDelete;

  /// Lúc đồng ý xử lý dữ liệu sức khỏe; null khi chưa có thông tin.
  DateTime? get healthConsentAt => _settings.value.healthConsent?.grantedAt;

  bool get driveEnabled => _settings.value.driveConsent != null;

  /// Email tài khoản Google đang đăng nhập; null khi chưa đăng nhập trong phiên này.
  String? get driveEmail => _backup.driveAccount?.email;

  bool get pendingDriveDelete => _backup.pendingDriveDelete;
  bool get pendingDriveDeleteNeedsReauth => _backup.pendingDriveDeleteNeedsReauth;
  bool get pendingDriveDeleteWrongAccount => _backup.pendingDriveDeleteWrongAccount;

  bool get busy => exportData.running || wipeAll.running;

  @override
  void dispose() {
    _settings.cancel();
    _backup.removeListener(notifyListeners);
    exportData.dispose();
    exportErrorLog.dispose();
    wipeAll.dispose();
    resolvePendingDriveDelete.dispose();
    confirmPendingDriveDelete.dispose();
    super.dispose();
  }
}
