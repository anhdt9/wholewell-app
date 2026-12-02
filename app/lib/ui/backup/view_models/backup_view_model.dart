/// ViewModel của tính năng Sao lưu (PR 6.2): màn Sao lưu và khôi phục, tạo tệp, khôi phục từ tệp, đồng ý Drive,
/// sao lưu và khôi phục Drive. Mỗi route tạo một bản riêng (builder của route, `ChangeNotifierProvider(create:)`).
///
/// Trạng thái Drive (tài khoản, cờ chờ xóa) đọc từ `BackupRepository`; lần sao lưu gần nhất và đồng ý Drive đọc từ
/// cache của `SettingsRepository`.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/backup_repository.dart';
import '../../../domain/models/pending_delete_outcome.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';

export '../../../data/repositories/backup_repository.dart'
    show CloudBackupInfo, DriveSignInResult, GoogleAuthAccount, PickedBackupFile, RestoreResult;

class BackupViewModel extends ChangeNotifier {
  BackupViewModel({required BackupRepository backup, required SettingsRepository settings}) : _backup = backup {
    _settings = settings.watch(notifyListeners);
    _backup.addListener(notifyListeners);
    createFileBackup = Command1(_backup.createFileBackup);
    pickBackupFile = Command0(_backup.pickBackupFile);
    restoreFromFile = Command1((a) => _backup.restoreFromFile(a.bytes, a.secret));
    signInDrive = Command1((switchAccount) => _backup.signInDrive(switchAccount: switchAccount));
    grantDriveConsent = Command0(_backup.grantDriveConsent);
    createDriveBackup = Command1(_backup.createDriveBackup);
    listDriveBackups = Command0(_backup.listDriveBackups);
    restoreFromDrive = Command1((a) => _backup.restoreFromDrive(a.backupId, a.secret));
    disconnectDrive = Command1((deleteRemote) => _backup.disconnectDrive(deleteRemoteBackups: deleteRemote));
    resolvePendingDriveDelete = Command1(
      (interactive) => _backup.resolvePendingDriveDelete(interactiveSignIn: interactive),
    );
    confirmPendingDriveDelete = Command1((confirm) => _backup.confirmPendingDriveDelete(confirm: confirm));
  }

  final BackupRepository _backup;
  late final CacheHandle<SettingsData> _settings;

  /// Tên tệp đã lưu; null khi người dùng chưa chọn nơi lưu.
  late final Command1<String?, String> createFileBackup;
  late final Command0<PickedBackupFile?> pickBackupFile;
  late final Command1<RestoreResult, ({Uint8List bytes, String secret})> restoreFromFile;

  /// Đối số: đổi tài khoản (đăng xuất trước).
  late final Command1<DriveSignInResult, bool> signInDrive;
  late final Command0<void> grantDriveConsent;
  late final Command1<void, String> createDriveBackup;
  late final Command0<List<CloudBackupInfo>> listDriveBackups;
  late final Command1<RestoreResult, ({String backupId, String secret})> restoreFromDrive;

  /// Đối số: xóa cả bản trên Drive. Kết quả `false`: chưa xóa được, đã ghi cờ chờ xóa.
  late final Command1<bool, bool> disconnectDrive;

  /// Đối số: đăng nhập lại để xóa (`false`: người dùng tự xóa, bỏ cờ). Kết quả `true` khi xong.
  late final Command1<PendingDeleteOutcome, bool> resolvePendingDriveDelete;

  /// Trả lời hộp xác nhận xóa bản trên Drive (sau `needsConfirm`).
  late final Command1<PendingDeleteOutcome, bool> confirmPendingDriveDelete;

  bool get canBackupToFile => _backup.canBackupToFile;
  bool get canRestoreFromFile => _backup.canRestoreFromFile;
  GoogleAuthAccount? get driveAccount => _backup.driveAccount;
  bool get pendingDriveDelete => _backup.pendingDriveDelete;
  bool get pendingDriveDeleteNeedsReauth => _backup.pendingDriveDeleteNeedsReauth;
  bool get pendingDriveDeleteWrongAccount => _backup.pendingDriveDeleteWrongAccount;

  /// Đã đồng ý bật sao lưu Drive.
  bool get driveEnabled => _settings.value.driveConsent != null;
  DateTime? get lastFileBackupAt => _time(UiStateKeys.lastFileBackupAt);
  DateTime? get lastDriveBackupAt => _time(UiStateKeys.lastDriveBackupAt);

  DateTime? _time(String key) {
    final ms = int.tryParse(_settings.value.uiState[key] ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }

  /// Mã khôi phục 24 ký tự mới (màn chọn cách bảo vệ tạo một lần).
  String newRecoveryKey() => _backup.newRecoveryKey();

  @override
  void dispose() {
    _settings.cancel();
    _backup.removeListener(notifyListeners);
    for (final c in <Command<Object?>>[
      createFileBackup,
      pickBackupFile,
      restoreFromFile,
      signInDrive,
      grantDriveConsent,
      createDriveBackup,
      listDriveBackups,
      restoreFromDrive,
      disconnectDrive,
      resolvePendingDriveDelete,
      confirmPendingDriveDelete,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}
