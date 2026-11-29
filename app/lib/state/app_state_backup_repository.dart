/// Lớp chuyển tiếp (refactor-plan mục 6, PR 6.2): `BackupRepository` chuyển lời gọi sang `AppState`. Xóa ở PR 6.9,
/// khi phiên CSDL, tài khoản Drive và cờ chờ xóa chuyển hẳn sang repository và service.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../data/repositories/backup_repository.dart';
import 'app_state.dart';

class AppStateBackupRepository implements BackupRepository {
  AppStateBackupRepository(this._app);

  final AppState _app;

  @override
  void addListener(VoidCallback listener) => _app.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _app.removeListener(listener);

  @override
  bool get canBackupToFile => _app.canBackupToFile;

  @override
  bool get canRestoreFromFile => _app.canRestoreFromFile;

  @override
  GoogleAuthAccount? get driveAccount => _app.driveAccount;

  @override
  bool get pendingDriveDelete => _app.drivePendingDeleteActive;

  @override
  bool get pendingDriveDeleteNeedsReauth => _app.drivePendingDeleteNeedsReauth;

  @override
  String newRecoveryKey() => BackupCodec.generateRecoveryKey();

  @override
  Future<Result<String?>> createFileBackup(String secret) =>
      _guard(() => _app.createEncryptedBackupFile(secret: secret));

  @override
  Future<Result<String?>> exportReadableJson() => _guard(_app.exportReadableJsonFile);

  @override
  Future<Result<PickedBackupFile?>> pickBackupFile() => _guard(_app.backupFileProvider.pickFile);

  @override
  Future<Result<RestoreResult>> restoreFromFile(Uint8List bytes, String secret) =>
      _guard(() async => _restoreResult(await _app.restoreEncryptedBackupFile(backupBytes: bytes, secret: secret)));

  @override
  Future<Result<DriveSignInResult>> signInDrive({bool switchAccount = false}) => _guard(() async {
    final res = switchAccount ? await _app.switchGoogleDriveAccount() : await _app.signInGoogleDrive();
    return switch (res) {
      GoogleAuthSignedIn() => DriveSignInResult.signedIn,
      GoogleAuthCancelled() => DriveSignInResult.cancelled,
      GoogleAuthFailed(:final isNetworkError) =>
        isNetworkError ? DriveSignInResult.networkError : DriveSignInResult.failed,
    };
  });

  @override
  Future<Result<void>> grantDriveConsent() => _guard(() async {
    if (!await _app.grantDriveConsent(mvpConsentVersion)) {
      throw const StorageException('Không lưu được đồng ý bật Drive.');
    }
  });

  @override
  Future<Result<void>> createDriveBackup(String secret) => _guard(() => _app.createDriveBackup(secret: secret));

  @override
  Future<Result<List<CloudBackupInfo>>> listDriveBackups() => _guard(_app.listDriveBackups);

  @override
  Future<Result<RestoreResult>> restoreFromDrive(String backupId, String secret) =>
      _guard(() async => _restoreResult(await _app.restoreFromGoogleDrive(backupId: backupId, secret: secret)));

  @override
  Future<Result<bool>> disconnectDrive({required bool deleteRemoteBackups}) =>
      _guard(() => _app.disconnectGoogleDrive(deleteRemoteBackups: deleteRemoteBackups));

  @override
  Future<Result<bool>> resolvePendingDriveDelete({required bool interactiveSignIn}) =>
      _guard(() => _app.resolvePendingDriveDelete(interactiveSignIn: interactiveSignIn));

  static RestoreResult _restoreResult(RestoreOutcome o) => switch (o) {
    RestoreSucceeded() => RestoreResult.succeeded,
    RestoreWrongSecret() || RestoreCorrupted() => RestoreResult.wrongSecretOrCorrupted,
    RestoreNeedsUpdate() => RestoreResult.needsUpdate,
    RestoreFailed() => RestoreResult.failed,
  };

  /// Mọi lỗi (kể cả `Error`, như màn cũ bắt `Object`) thành `Result.error`; lỗi chưa phân loại giữ lỗi gốc ở `cause`.
  static Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Result.ok(await action());
    } on Exception catch (e) {
      return Result.error(e);
    } on Object catch (e) {
      return Result.error(UnknownException('$e', cause: e));
    }
  }
}
