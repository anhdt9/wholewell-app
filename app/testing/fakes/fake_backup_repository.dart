/// Bản giả của `BackupRepository` (refactor-plan 3.6): trạng thái Drive và kết quả từng thao tác do test đặt.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/domain/models/pending_delete_outcome.dart';

class FakeBackupRepository extends ChangeNotifier implements BackupRepository {
  @override
  bool canBackupToFile = true;

  @override
  bool canRestoreFromFile = true;

  GoogleAuthAccount? _driveAccount;
  bool _pendingDriveDelete = false;
  bool _pendingDriveDeleteNeedsReauth = false;
  bool _pendingDriveDeleteWrongAccount = false;

  @override
  GoogleAuthAccount? get driveAccount => _driveAccount;
  set driveAccount(GoogleAuthAccount? v) {
    _driveAccount = v;
    notifyListeners();
  }

  @override
  bool get pendingDriveDelete => _pendingDriveDelete;

  @override
  bool get pendingDriveDeleteNeedsReauth => _pendingDriveDeleteNeedsReauth;

  @override
  bool get pendingDriveDeleteWrongAccount => _pendingDriveDeleteWrongAccount;

  /// Đặt cờ chờ xóa như khi `DriveService` đổi; báo người nghe.
  void setPendingDelete({required bool active, bool needsReauth = false, bool wrongAccount = false}) {
    _pendingDriveDelete = active;
    _pendingDriveDeleteNeedsReauth = needsReauth;
    _pendingDriveDeleteWrongAccount = wrongAccount;
    notifyListeners();
  }

  /// Còn người nghe (ViewModel chưa hủy).
  bool get listening => hasListeners;

  String recoveryKey = 'ABCD-EFGH-IJKL-MNOP-QRST-UVWX';

  /// Kết quả của từng thao tác (mặc định: thành công).
  Result<String?> createFileResult = const Result.ok('wholewell.wwbackup');
  Result<PickedBackupFile?> pickResult = const Result.ok(null);
  Result<RestoreResult> restoreResult = const Result.ok(RestoreResult.succeeded);
  Result<DriveSignInResult> signInResult = const Result.ok(DriveSignInResult.signedIn);
  Result<void> grantConsentResult = const Result.ok(null);
  Result<void> createDriveResult = const Result.ok(null);
  Result<List<CloudBackupInfo>> listResult = const Result.ok([]);
  Result<bool> disconnectResult = const Result.ok(true);
  Result<PendingDeleteOutcome> resolveResult = const Result.ok(PendingDeleteOutcome.deleted);
  Result<PendingDeleteOutcome> confirmResult = const Result.ok(PendingDeleteOutcome.deleted);

  /// Lần gọi gần nhất (tên thao tác và đối số) để test kiểm.
  final calls = <String>[];

  @override
  String newRecoveryKey() => recoveryKey;

  @override
  Future<Result<String?>> createFileBackup(String secret) async {
    calls.add('createFileBackup:$secret');
    return createFileResult;
  }

  /// Kết quả của lần xuất JSON kế tiếp.
  Result<String?> exportResult = const Result.ok('wholewell-export.json');

  @override
  Future<Result<String?>> exportReadableJson() async {
    calls.add('exportReadableJson');
    return exportResult;
  }

  @override
  Future<Result<PickedBackupFile?>> pickBackupFile() async {
    calls.add('pickBackupFile');
    return pickResult;
  }

  @override
  Future<Result<RestoreResult>> restoreFromFile(Uint8List bytes, String secret) async {
    calls.add('restoreFromFile:${bytes.length}:$secret');
    return restoreResult;
  }

  /// Tài khoản có sau lần đăng nhập thành công kế tiếp (null: giữ tài khoản đang có).
  GoogleAuthAccount? accountAfterSignIn;

  @override
  Future<Result<DriveSignInResult>> signInDrive({bool switchAccount = false}) async {
    calls.add('signInDrive:$switchAccount');
    if (signInResult case Ok(value: DriveSignInResult.signedIn) when accountAfterSignIn != null) {
      driveAccount = accountAfterSignIn;
    }
    return signInResult;
  }

  @override
  Future<Result<void>> grantDriveConsent() async {
    calls.add('grantDriveConsent');
    return grantConsentResult;
  }

  @override
  Future<Result<void>> createDriveBackup(String secret) async {
    calls.add('createDriveBackup:$secret');
    return createDriveResult;
  }

  @override
  Future<Result<List<CloudBackupInfo>>> listDriveBackups() async {
    calls.add('listDriveBackups');
    return listResult;
  }

  @override
  Future<Result<RestoreResult>> restoreFromDrive(String backupId, String secret) async {
    calls.add('restoreFromDrive:$backupId:$secret');
    return restoreResult;
  }

  @override
  Future<Result<bool>> disconnectDrive({required bool deleteRemoteBackups}) async {
    calls.add('disconnectDrive:$deleteRemoteBackups');
    return disconnectResult;
  }

  @override
  Future<Result<PendingDeleteOutcome>> resolvePendingDriveDelete({required bool interactiveSignIn}) async {
    calls.add('resolvePendingDriveDelete:$interactiveSignIn');
    return resolveResult;
  }

  @override
  Future<Result<PendingDeleteOutcome>> confirmPendingDriveDelete({required bool confirm}) async {
    calls.add('confirmPendingDriveDelete:$confirm');
    return confirmResult;
  }
}
