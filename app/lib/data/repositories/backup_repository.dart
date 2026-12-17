/// Sao lưu tệp mã hóa và Google Drive (PR 6.2).
///
/// Bản thật `JournalBackupRepository` (PR 6.9b). Kiểu kết quả là kiểu của app, để ViewModel và widget không phải import
/// `journal_db.dart`.
library;

import 'dart:async';
import 'dart:convert';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/models/backup_size_limit.dart';
import '../../domain/models/pending_delete_outcome.dart';
import '../services/backup_file_service.dart';
import '../services/drive/drive_backup_files.dart';
import '../services/drive/google_auth.dart';
import '../services/drive_service.dart';
import '../services/journal_db_service.dart';
import '../services/session_lifecycle.dart';
import 'journal_write.dart';
import 'ui_state_keys.dart';

export '../../domain/models/backup_size_limit.dart';
export '../services/backup_file_service.dart' show PickedBackupFile;
export '../services/drive/drive_backup_files.dart' show CloudBackupInfo;
export '../services/drive/google_auth.dart' show GoogleAuthAccount;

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

  /// Lần thử xóa gần nhất gặp tài khoản Google khác tài khoản đã yêu cầu xóa (kể cả thử lại im lặng).
  bool get pendingDriveDeleteWrongAccount;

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

  /// Xử lý cờ chờ xóa: đăng nhập lại để xóa ([interactiveSignIn]) hoặc bỏ cờ (người dùng tự xóa). Chỉ xóa trên đúng
  /// tài khoản đã yêu cầu; cờ chưa ghi tài khoản thì trả `needsConfirm` để hỏi người dùng.
  Future<Result<PendingDeleteOutcome>> resolvePendingDriveDelete({required bool interactiveSignIn});

  /// Trả lời hộp xác nhận xóa (sau `needsConfirm`).
  Future<Result<PendingDeleteOutcome>> confirmPendingDriveDelete({required bool confirm});
}

/// Bản thật (PR 6.9b): mã hóa qua [JournalDbService], khôi phục qua [SessionLifecycle] (đổi phiên rồi nạp lại), lưu
/// và chọn tệp qua `BackupFileService`, Google Drive qua [DriveService].
class JournalBackupRepository implements BackupRepository {
  JournalBackupRepository({
    required JournalDbService db,
    required BackupFileService files,
    required DriveService drive,
    required SessionLifecycle lifecycle,
    this.memoryKiB = BackupCodec.defaultMemoryKiB,
    this.iterations = BackupCodec.defaultIterations,
    this.parallelism = BackupCodec.defaultParallelism,
    this.maxBackupFileBytes = BackupCodec.maxBackupFileBytes,
  }) : _db = db,
       _files = files,
       _drive = drive,
       _lifecycle = lifecycle;

  final JournalDbService _db;
  final BackupFileService _files;
  final DriveService _drive;
  final SessionLifecycle _lifecycle;

  /// Tham số Argon2id khi mã hóa (test hạ xuống cho nhanh).
  final int memoryKiB;
  final int iterations;
  final int parallelism;

  /// Giới hạn tệp sao lưu (test hạ xuống để kiểm nhánh quá lớn).
  final int maxBackupFileBytes;

  @override
  void addListener(VoidCallback listener) => _drive.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _drive.removeListener(listener);

  @override
  bool get canBackupToFile => _db.hasStorage && _db.journal is DriftJournalRepository;

  @override
  bool get canRestoreFromFile => _db.hasStorage;

  @override
  GoogleAuthAccount? get driveAccount => _drive.account;

  @override
  bool get pendingDriveDelete => _drive.pendingDelete;

  @override
  bool get pendingDriveDeleteNeedsReauth => _drive.needsReauth;

  @override
  bool get pendingDriveDeleteWrongAccount => _drive.wrongAccount;

  @override
  String newRecoveryKey() => BackupCodec.generateRecoveryKey();

  /// Bản sao lưu đã mã hóa; vượt giới hạn khôi phục được thì [BackupSizeLimitExceeded] trước khi mở chỗ lưu hay tải lên
  /// (đặc tả audit-logic-2026-12, mục 4).
  Future<Uint8List> _export(String secret) async {
    try {
      return await _db.exportBackup(
        secret: secret,
        memoryKiB: memoryKiB,
        iterations: iterations,
        parallelism: parallelism,
        maxFileBytes: maxBackupFileBytes,
      );
    } on BackupTooLargeException {
      throw const BackupSizeLimitExceeded();
    }
  }

  @override
  Future<Result<String?>> createFileBackup(String secret) => _guard(() async {
    final bytes = await _export(secret);
    final n = clock.now();
    String p(int v) => v.toString().padLeft(2, '0');
    final saved = await _files.saveFile(
      suggestedName: 'wholewell-${n.year}${p(n.month)}${p(n.day)}-${p(n.hour)}${p(n.minute)}.wwbackup',
      mimeType: 'application/octet-stream',
      bytes: bytes,
    );
    if (saved != null) await _stamp(UiStateKeys.lastFileBackupAt, n);
    return saved;
  });

  @override
  Future<Result<String?>> exportReadableJson() => _guard(() async {
    final j = _db.journal;
    if (j == null) return null;
    final n = clock.now();
    String p(int v) => v.toString().padLeft(2, '0');
    // Ghi dần từng khúc ra tệp (rà tải 2 năm, 03/12/2026): gom cả bản xuất trong bộ nhớ làm treo giao diện vài giây và
    // hết bộ nhớ khi nhật ký nhiều năm.
    return _files.saveStream(
      suggestedName: 'wholewell-export-${n.year}${p(n.month)}${p(n.day)}.json',
      mimeType: 'application/json',
      // Mã hóa cả khúc một lần: `utf8.encoder` trên luồng cắt thành mảnh 1 KiB.
      content: j.readableJsonChunks().map(utf8.encode),
    );
  });

  @override
  Future<Result<PickedBackupFile?>> pickBackupFile() => _guard(_files.pickFile);

  @override
  Future<Result<RestoreResult>> restoreFromFile(Uint8List bytes, String secret) =>
      _guard(() async => _restoreResult(await _restore(bytes, secret)));

  /// Mật khẩu dùng đúng như đã gõ, vì lúc tạo bản sao lưu cũng không cắt khoảng trắng. Không mở được mà đầu hay cuối có
  /// khoảng trắng (bàn phím tự thêm, dán kèm) thì thử lại bản đã cắt (rà soát luồng màn hình 17/12/2026, mục 2.1).
  Future<RestoreOutcome> _restore(Uint8List bytes, String secret) async {
    final outcome = await _lifecycle.restore(bytes, secret);
    final trimmed = secret.trim();
    if (outcome is! RestoreWrongSecret || trimmed == secret || trimmed.isEmpty) return outcome;
    return _lifecycle.restore(bytes, trimmed);
  }

  @override
  Future<Result<DriveSignInResult>> signInDrive({bool switchAccount = false}) => _guard(() async {
    final res = switchAccount ? await _drive.switchAccount() : await _drive.signIn();
    return switch (res) {
      GoogleAuthSignedIn() => DriveSignInResult.signedIn,
      GoogleAuthCancelled() => DriveSignInResult.cancelled,
      GoogleAuthFailed(:final isNetworkError) =>
        isNetworkError ? DriveSignInResult.networkError : DriveSignInResult.failed,
    };
  });

  @override
  Future<Result<void>> grantDriveConsent() => writeJournal(_db, (j) => j.grantDriveConsent(mvpConsentVersion));

  @override
  Future<Result<void>> createDriveBackup(String secret) => _guard(() async {
    if (!await _drive.hasSession() && await _drive.signIn() is! GoogleAuthSignedIn) {
      throw StateError('Chưa đăng nhập Google Drive.');
    }
    final info = await _drive.upload(await _export(secret));
    await _stamp(UiStateKeys.lastDriveBackupAt, info.modifiedAt);
  });

  @override
  Future<Result<List<CloudBackupInfo>>> listDriveBackups() => _guard(_drive.list);

  @override
  Future<Result<RestoreResult>> restoreFromDrive(String backupId, String secret) => _guard(() async {
    final Uint8List bytes;
    try {
      bytes = await _drive.download(backupId);
    } on BackupCorruptedException {
      // Tệp trên Drive vượt giới hạn: dừng tải ngay, báo như tệp hỏng (rà soát chất lượng 08/12/2026, mục 6).
      return RestoreResult.wrongSecretOrCorrupted;
    }
    final outcome = await _restore(bytes, secret);
    if (outcome is RestoreSucceeded) unawaited(_drive.checkState());
    return _restoreResult(outcome);
  });

  @override
  Future<Result<bool>> disconnectDrive({required bool deleteRemoteBackups}) => _guard(() async {
    var remoteCleared = true;
    if (deleteRemoteBackups) {
      remoteCleared = await _drive.deleteAllRemote();
    } else {
      await _drive.disconnect();
    }
    final j = _db.journal;
    if (j != null) {
      try {
        await j.withdrawDriveConsent();
        await j.deleteUiState(UiStateKeys.lastDriveBackupAt);
      } on JournalStorageException {
        // Như trước: không chặn ngắt kết nối khi ghi đồng ý lỗi.
      }
    }
    return remoteCleared;
  });

  @override
  Future<Result<PendingDeleteOutcome>> resolvePendingDriveDelete({required bool interactiveSignIn}) =>
      _guard(() => _drive.resolvePendingDelete(interactiveSignIn: interactiveSignIn));

  @override
  Future<Result<PendingDeleteOutcome>> confirmPendingDriveDelete({required bool confirm}) =>
      _guard(() => _drive.confirmPendingDelete(confirm: confirm));

  /// Ghi lúc sao lưu gần nhất; lỗi thì bỏ qua (chỉ để hiện trên tab Tôi).
  Future<void> _stamp(String key, DateTime at) async {
    try {
      await _db.journal?.setUiState(key, at.toUtc().millisecondsSinceEpoch.toString());
    } on JournalStorageException {
      // Bỏ qua.
    }
  }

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
