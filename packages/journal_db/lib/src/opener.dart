/// Mở, tạo, xóa CSDL (đặc tả encrypted-db, mục Luồng xử lý, Lỗi và biên).
///
/// Không bao giờ tự tạo khóa mới khi đã có tệp, không tự xóa dữ liệu khi chưa
/// chắc; lỗi do code (di chuyển, lỗi không lường trước) dẫn tới "Cần cập nhật",
/// không dẫn tới [Bắt đầu lại].
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:sqlite3/sqlite3.dart';

import 'backup_codec.dart';
import 'connection.dart';
import 'db_files.dart';
import 'drift_repository.dart';
import 'journal_database.dart';
import 'key_store.dart';
import 'models.dart';
import 'repository.dart';
import 'schema.dart';

/// Kết quả mở CSDL; mỗi loại ứng với một màn trong thiết kế (dòng "Toàn app").
sealed class OpenOutcome {
  const OpenOutcome();
}

final class Opened extends OpenOutcome {
  final DriftJournalRepository repository;
  const Opened(this.repository);
}

/// Chưa có dữ liệu: về Chào mừng.
final class Welcome extends OpenOutcome {
  const Welcome();
}

/// "Mở khóa máy để xem dữ liệu." Đọc lại khi app trở lại hoặc máy mở khóa.
final class WaitingForUnlock extends OpenOutcome {
  const WaitingForUnlock();
}

/// "Chưa đọc được khóa dữ liệu trên máy này." + [Thử lại] [Khôi phục từ bản sao lưu].
final class KeyStuck extends OpenOutcome {
  const KeyStuck();
}

/// "Không mở được dữ liệu đã lưu trên máy." + [Khôi phục từ bản sao lưu] [Bắt đầu lại].
final class CannotOpen extends OpenOutcome {
  const CannotOpen();
}

/// Bản SQLite không mã hóa hoặc cipher sai: "… Hãy cài lại WholeWell từ cửa hàng ứng dụng."
final class InstallBroken extends OpenOutcome {
  const InstallBroken();
}

/// "Cần cập nhật WholeWell. Dữ liệu của bạn vẫn còn nguyên trên máy. …"
final class NeedsUpdate extends OpenOutcome {
  const NeedsUpdate();
}

/// "Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ rồi mở lại."
final class LowStorage extends OpenOutcome {
  const LowStorage();
}

/// `createNew` khi đã có tệp CSDL (không ở màn Chào mừng): mở theo luồng thường.
class DbAlreadyExistsException implements Exception {
  const DbAlreadyExistsException();
  @override
  String toString() => 'DbAlreadyExistsException';
}

/// Kết quả khôi phục từ tệp sao lưu `.wwbackup`.
sealed class RestoreOutcome {
  const RestoreOutcome();
}

final class RestoreSucceeded extends RestoreOutcome {
  final OpenOutcome openOutcome;
  const RestoreSucceeded(this.openOutcome);
}

final class RestoreWrongSecret extends RestoreOutcome {
  const RestoreWrongSecret();
}

final class RestoreCorrupted extends RestoreOutcome {
  const RestoreCorrupted();
}

final class RestoreNeedsUpdate extends RestoreOutcome {
  const RestoreNeedsUpdate();
}

final class RestoreFailed extends RestoreOutcome {
  final OpenOutcome reason;

  /// Khôi phục lỗi sau khi đã đóng nhật ký đang mở: CSDL cũ đã được trả về và mở lại (null nếu không mở lại được).
  final Opened? reopened;
  const RestoreFailed(this.reason, {this.reopened});
}

/// Di chuyển lược đồ từ phiên bản n lên n + 1, chạy trong giao dịch.
typedef Migration = void Function(Database db);

/// Nội dung đồng ý và câu trả lời màn Điều kiện, ghi ở bước Đồng ý.
class ConsentInput {
  final String contentVersion;
  final int ageYears;

  /// Giới tính sinh học chọn ở bước Điều kiện; app luôn truyền, null chỉ để dựng dữ liệu kiểu cũ (chưa hỏi).
  final Sex? sex;

  /// Câu thuốc theo chỉ định, bệnh mạn tính: chỉ Có/Không.
  final bool caution;
  const ConsentInput({required this.contentVersion, required this.ageYears, this.sex, required this.caution});
}

bool _isDiskFull(Object e) {
  if (e is SqliteException) return e.resultCode == 13;
  if (e is FileSystemException) {
    final c = e.osError?.errorCode;
    return c == 28 /* ENOSPC */ || c == 112 /* ERROR_DISK_FULL */;
  }
  return false;
}

class DbOpener {
  final DbFiles files;
  final SecureKeyStore keys;
  final ExecutorFactory executorFactory;

  /// Phiên bản lược đồ bản app này biết, và các bước di chuyển (từ n lên n + 1).
  final int schemaVersion;
  final Map<int, Migration> migrations;

  /// Số lần đọc khóa khi máy đã mở khóa trước khi hiện [KeyStuck].
  final int unlockedReadAttempts;
  final Duration retryDelay;

  /// Tệp ngoài CSDL cần xóa khi xóa toàn bộ (vd. cài đặt giao diện).
  final List<File> extraFilesToWipe;
  final DateTime Function() now;

  DbOpener({
    required this.files,
    required this.keys,
    this.executorFactory = backgroundExecutor,
    this.schemaVersion = currentSchemaVersion,
    Map<int, Migration>? migrations,
    this.unlockedReadAttempts = 3,
    this.retryDelay = const Duration(milliseconds: 500),
    this.extraFilesToWipe = const [],
    DateTime Function()? now,
  }) : migrations = migrations ?? defaultDbMigrations,
       now = now ?? (() => clock.now());

  /// Mở app (luồng 2). Chỉ gọi khi giao diện đã hiện; mã chạy nền không gọi.
  ///
  /// Còn CSDL cũ của lần khôi phục chưa xong ([DbFiles.previous]) mà bản khôi phục không mở được (hỏng, cần nâng lược
  /// đồ mà nâng lỗi): bỏ bản khôi phục, trả CSDL cũ về rồi mở lại. CSDL cũ chỉ bị xóa khi bản mới đã mở và đọc được.
  Future<OpenOutcome> open() async {
    final first = await _openGuarded();
    if (first is! CannotOpen && first is! NeedsUpdate && first is! InstallBroken) return first;
    if (!files.previous.existsSync()) return first;
    try {
      _discardRestored();
    } on FileSystemException catch (e) {
      return _isDiskFull(e) ? const LowStorage() : first;
    }
    return _openGuarded();
  }

  Future<OpenOutcome> _openGuarded() async {
    try {
      return await _open();
    } on Object {
      // Lỗi không lường trước là lỗi của app: giữ nguyên dữ liệu.
      return const NeedsUpdate();
    }
  }

  Future<OpenOutcome> _open() async {
    if (files.wipeMarker.existsSync()) {
      // Xóa khóa lỗi thì dấu còn lại, lần sau thử xóa khóa lần nữa; tệp đã xóa
      // nên dữ liệu đã mất, vẫn về Chào mừng.
      await _finishWipe();
      return const Welcome();
    }
    _deleteCreatingFiles();
    for (final f in files.preMigrationTempCopies()) {
      DbFiles.deleteIfExists(f);
    }
    // Bản khôi phục đã mã hóa xong bằng khóa hiện tại nhưng chưa kịp thay vào (khóa có thể đã đổi): thay nốt.
    final finished = _finishReadyRestore();
    if (finished != null) return finished;
    // Bị ngắt giữa lúc thay tệp khi khôi phục (CSDL cũ đã đổi tên, bản mới chưa vào): trả CSDL cũ về.
    final previousBack = _restorePreviousIfMissing();
    if (previousBack != null) return previousBack;
    // Bản khôi phục đã mã hóa xong nhưng chưa kịp đổi tên thành `restore-ready` (bị ngắt ngay sau khi đổi khóa): giữ
    // tới khi đọc được khóa để kiểm ([_promoteEncryptedRestore]); bản chữ rõ hay mã hóa dở thì xóa ngay, trừ khi còn dấu
    // đổi khóa (bản chữ rõ là bản duy nhất dùng được với khóa mới: [_resumeKeySwapRestore]).
    _deleteBackupRestoreTempFiles(
      keepEncryptedRestore: true,
      keepPendingKeySwap: files.restoreKeySwapMarker.existsSync(),
    );
    final restored = _restorePreMigrationCopy();
    if (restored != null) return restored;

    var key = await _readKey();
    if (key is OpenOutcome) return key;
    if (files.restoreKeySwapMarker.existsSync()) {
      key = await _resumeKeySwapRestore(key as KeyReadResult);
    }
    if (key is KeyPresent) {
      final promoted = _promoteEncryptedRestore(key.key);
      if (promoted != null) return promoted;
    } else {
      _deleteBackupRestoreTempFiles();
    }
    final hasFile = files.db.existsSync();
    switch (key as KeyReadResult) {
      case KeyPresent(key: final k):
        if (!hasFile) {
          // Khóa còn sót (vd. app chết giữa bước Đồng ý): không tạo CSDL mới.
          await keys.deleteDbKey();
          return const Welcome();
        }
        final opened = await _openExisting(k);
        // Mở được CSDL hiện tại: bản cũ giữ lại lúc khôi phục không cần nữa.
        if (opened is Opened) _deletePreviousFiles();
        return opened;
      case KeyAbsent():
        return hasFile ? const CannotOpen() : const Welcome();
      case KeyLost():
        if (hasFile) return const CannotOpen();
        await keys.deleteDbKey();
        return const Welcome();
      case KeyUnavailable():
        throw StateError('không tới được');
    }
  }

  /// [KeyReadResult] hoặc [OpenOutcome] khi khóa chưa đọc được.
  Future<Object> _readKey() async {
    var r = await keys.readDbKey();
    if (r is! KeyUnavailable) return r;
    if (!await keys.isDeviceUnlocked()) return const WaitingForUnlock();
    for (var i = 1; i < unlockedReadAttempts; i++) {
      await Future<void>.delayed(retryDelay);
      r = await keys.readDbKey();
      if (r is! KeyUnavailable) return r;
    }
    return await keys.isDeviceUnlocked() ? const KeyStuck() : const WaitingForUnlock();
  }

  Future<OpenOutcome> _openExisting(Uint8List key) async {
    // Dò tệp (mở, kiểm mã hóa, đọc phiên bản) và nâng lược đồ chạy trên isolate riêng, không chặn giao diện (rà soát
    // chất lượng 02/12/2026, P1-7). Chỉ gửi dữ liệu gửi được: thư mục, khóa, bảng bước di chuyển.
    final probed = await _probeAndMigrateInIsolate(files.dir.path, key, schemaVersion, migrations);
    if (probed != null) return probed;
    final jdb = JournalDatabase(executorFactory(files.db, key));
    try {
      await jdb.customSelect('SELECT 1').get();
    } on Object {
      await jdb.close();
      return const CannotOpen();
    }
    return Opened(DriftJournalRepository(jdb, now: now));
  }

  /// Dò tệp CSDL và nâng lược đồ khi cần (chạy trên isolate riêng). Null khi mở tiếp được.
  static OpenOutcome? _probeAndMigrate(
    DbFiles files,
    Uint8List key,
    int schemaVersion,
    Map<int, Migration> migrations,
  ) {
    int version;
    Database? db;
    try {
      db = sqlite3.open(files.db.path, mode: OpenMode.readWrite);
      applyKey(db, key);
      verifyEncryption(db);
      final rows = db.select('SELECT schema_version FROM meta WHERE id = 1');
      if (rows.isEmpty) return const CannotOpen();
      version = rows.first.values.first! as int;
      if (version > schemaVersion) return const NeedsUpdate();
      if (version < schemaVersion) {
        db.execute('PRAGMA journal_mode = WAL');
        db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
      }
    } on DbOpenException catch (e) {
      return e.stage == DbOpenStage.cipher ? const InstallBroken() : const CannotOpen();
    } on SqliteException {
      return const CannotOpen();
    } finally {
      db?.close();
    }
    if (version < schemaVersion) return _migrate(files, key, version, schemaVersion, migrations);
    return null;
  }

  /// Sao tệp nguyên byte (giữ mã hóa) rồi di chuyển trong một giao dịch. Sao vào tên tạm, ghi xuống đĩa, kiểm đủ kích
  /// thước rồi mới đổi tên thành bản sao: bị ngắt giữa lúc sao thì lần mở sau không lấy bản sao dở thay CSDL tốt.
  static OpenOutcome? _migrate(
    DbFiles files,
    Uint8List key,
    int from,
    int schemaVersion,
    Map<int, Migration> migrations,
  ) {
    final copy = files.preMigrationCopy(from);
    final tmp = files.preMigrationCopyTmp(from);
    try {
      DbFiles.deleteIfExists(tmp);
      files.db.copySync(tmp.path);
      final raf = tmp.openSync(mode: FileMode.append);
      try {
        raf.flushSync();
      } finally {
        raf.closeSync();
      }
      if (tmp.lengthSync() != files.db.lengthSync()) {
        throw FileSystemException('Bản sao trước di chuyển chưa đủ', tmp.path);
      }
      tmp.renameSync(copy.path);
    } on FileSystemException catch (e) {
      DbFiles.deleteIfExists(tmp);
      DbFiles.deleteIfExists(copy);
      return _isDiskFull(e) ? const LowStorage() : const NeedsUpdate();
    }
    final db = sqlite3.open(files.db.path, mode: OpenMode.readWrite);
    try {
      setUpConnection(db, key);
      db.execute('BEGIN IMMEDIATE');
      try {
        for (var v = from; v < schemaVersion; v++) {
          final m = migrations[v];
          if (m == null) throw StateError('Thiếu bước di chuyển từ v$v');
          m(db);
        }
        db.execute('UPDATE meta SET schema_version = ? WHERE id = 1', [schemaVersion]);
        db.execute('COMMIT');
      } on Object {
        try {
          db.execute('ROLLBACK');
        } on Object {
          // Giao dịch đã tự hoàn tác.
        }
        rethrow;
      }
      final ic = db.select('PRAGMA integrity_check').first.values.first;
      if (ic != 'ok') throw StateError('integrity_check');
      db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } on Object catch (e) {
      return _isDiskFull(e) ? const LowStorage() : const NeedsUpdate();
    } finally {
      db.close();
    }
    DbFiles.deleteIfExists(copy);
    return null;
  }

  /// Còn bản `.pre-v{n}` (lần di chuyển trước lỗi hoặc bị ngắt, chưa có lần ghi
  /// nào sau đó): bỏ tệp hiện tại cùng `-wal`, `-shm`, khôi phục bản sao.
  OpenOutcome? _restorePreMigrationCopy() {
    final copies = files.preMigrationCopies()..sort((a, b) => _copyVersion(a).compareTo(_copyVersion(b)));
    if (copies.isEmpty) return null;
    try {
      for (final f in [files.db, files.wal, files.shm]) {
        DbFiles.deleteIfExists(f);
      }
      copies.first.renameSync(files.db.path);
      for (final c in copies.skip(1)) {
        DbFiles.deleteIfExists(c);
      }
    } on FileSystemException catch (e) {
      return _isDiskFull(e) ? const LowStorage() : const NeedsUpdate();
    }
    return null;
  }

  static int _copyVersion(File f) => int.tryParse(f.path.split('.pre-v').last) ?? 0;

  void _deleteCreatingFiles() {
    for (final f in [files.creating, File('${files.creating.path}-wal'), File('${files.creating.path}-shm')]) {
      DbFiles.deleteIfExists(f);
    }
  }

  /// [keepEncryptedRestore]: giữ [DbFiles.restoreTmp] khi nó đã mã hóa xong (không phải SQLite chữ rõ, không còn nhật ký
  /// rollback của lần mã hóa tại chỗ).
  ///
  /// [keepPendingKeySwap]: còn dấu đổi khóa và [DbFiles.restoreTmp] còn đầu tệp chữ rõ: giữ cả tệp lẫn nhật ký rollback
  /// (cần để hoàn tác lần mã hóa dở) tới khi đọc được khóa.
  void _deleteBackupRestoreTempFiles({bool keepEncryptedRestore = false, bool keepPendingKeySwap = false}) {
    final tmp = files.restoreTmp;
    final hasTmp = tmp.existsSync() && tmp.lengthSync() >= 16;
    final plain = hasTmp && looksLikePlainSqlite(tmp);
    final keepEncrypted = keepEncryptedRestore && hasTmp && !files.restoreTmpJournal.existsSync() && !plain;
    final keepPlain = keepPendingKeySwap && plain;
    final copy = files.restorePlainCopy;
    final keepCopy = keepPendingKeySwap && copy.existsSync() && copy.lengthSync() >= 16 && looksLikePlainSqlite(copy);
    for (final f in files.backupRestoreTempFiles()) {
      if ((keepEncrypted || keepPlain) && f.path == tmp.path) continue;
      if (keepPlain && f.path == files.restoreTmpJournal.path) continue;
      if (keepCopy && f.path == copy.path) continue;
      DbFiles.deleteIfExists(f);
    }
  }

  /// Còn dấu đổi khóa của lần khôi phục bị ngắt (tái kiểm 03/12/2026, C2): khóa cũ có thể đã bị xóa, CSDL cũ không mở
  /// được nữa, bản khôi phục chữ rõ đã kiểm là bản duy nhất dùng được. Làm nốt: thiếu khóa (ngắt giữa lúc xóa khóa cũ và
  /// tạo khóa mới) thì tạo; mã hóa bản tạm bằng khóa đang có; xóa dấu. Bước sau ([_promoteEncryptedRestore]) thay bản
  /// này vào. Bản tạm không làm tiếp được (hỏng, mã hóa dở mà mất đầu tệp chữ rõ) thì bỏ như trước. Trả khóa dùng tiếp.
  Future<KeyReadResult> _resumeKeySwapRestore(KeyReadResult key) async {
    var result = key;
    final tmp = files.restoreTmp;
    try {
      // Bị ngắt giữa lúc mã hóa tại chỗ: đầu tệp đã mã hóa, bản tạm không dùng được. Làm lại từ bản sao chữ rõ.
      final copy = files.restorePlainCopy;
      final tmpPlain = tmp.existsSync() && tmp.lengthSync() >= 16 && looksLikePlainSqlite(tmp);
      if (!tmpPlain && copy.existsSync() && copy.lengthSync() >= 16 && looksLikePlainSqlite(copy)) {
        for (final f in [tmp, files.restoreTmpJournal, File('${tmp.path}-wal'), File('${tmp.path}-shm')]) {
          DbFiles.deleteIfExists(f);
        }
        copy.copySync(tmp.path);
      }
      if (tmp.existsSync() && tmp.lengthSync() >= 16 && looksLikePlainSqlite(tmp)) {
        if (result is! KeyPresent) {
          try {
            await keys.deleteDbKey();
          } on Object {
            // Chưa có khóa.
          }
          result = KeyPresent(await keys.createDbKey());
        }
        await _resumePlainRestoreInIsolate(tmp.path, result.key);
      }
      DbFiles.deleteIfExists(files.restorePlainCopy);
    } on Object {
      _deleteBackupRestoreTempFiles();
    }
    DbFiles.deleteIfExists(files.restoreKeySwapMarker);
    return result;
  }

  /// Còn [DbFiles.restoreTmp] đã mã hóa: mở được bằng khóa hiện tại, `integrity_check` đạt và có bảng `meta` thì đây là
  /// bản khôi phục hoàn chỉnh bị ngắt ngay trước khi đổi tên (khóa có thể đã là khóa mới): thay nốt như
  /// [DbFiles.restoreReady]. Không thì xóa. Null khi không có gì cần làm hoặc đã thay xong.
  OpenOutcome? _promoteEncryptedRestore(Uint8List key) {
    if (!files.restoreTmp.existsSync()) return null;
    var ok = false;
    Database? db;
    try {
      db = sqlite3.open(files.restoreTmp.path, mode: OpenMode.readWrite);
      applyKey(db, key);
      verifyEncryption(db);
      ok =
          db.select('PRAGMA integrity_check').first.values.first == 'ok' &&
          db.select('SELECT schema_version FROM meta WHERE id = 1').isNotEmpty;
    } on Object {
      ok = false;
    } finally {
      db?.close();
    }
    try {
      if (!ok) {
        _deleteBackupRestoreTempFiles();
        return null;
      }
      for (final f in [File('${files.restoreTmp.path}-wal'), File('${files.restoreTmp.path}-shm')]) {
        DbFiles.deleteIfExists(f);
      }
      files.restoreTmp.renameSync(files.restoreReady.path);
    } on FileSystemException catch (e) {
      return _isDiskFull(e) ? const LowStorage() : const CannotOpen();
    }
    return _finishReadyRestore();
  }

  void _deletePreviousFiles() {
    for (final f in [files.previous, files.previousWal, files.previousShm]) {
      DbFiles.deleteIfExists(f);
    }
  }

  /// Đưa CSDL cũ ([DbFiles.previous] cùng `-wal`, `-shm`) về tên chính; tệp chính hiện có (bản mới) bị bỏ.
  void _movePreviousBack() {
    for (final f in [files.db, files.wal, files.shm]) {
      DbFiles.deleteIfExists(f);
    }
    files.previous.renameSync(files.db.path);
    if (files.previousWal.existsSync()) files.previousWal.renameSync(files.wal.path);
    if (files.previousShm.existsSync()) files.previousShm.renameSync(files.shm.path);
  }

  /// Bỏ bản vừa khôi phục, trả CSDL cũ về. Bản sao trước nâng lược đồ (`.pre-vN`) lúc này là của bản khôi phục
  /// (lần nâng của nó lỗi); để lại thì lần mở sau lấy nó đè lên CSDL cũ vừa trả về.
  void _discardRestored() {
    for (final f in [...files.preMigrationCopies(), ...files.preMigrationTempCopies()]) {
      DbFiles.deleteIfExists(f);
    }
    _movePreviousBack();
  }

  /// Còn [DbFiles.restoreReady]: thay vào tên chính (CSDL hiện có thành [DbFiles.previous]). Null khi không có gì cần làm
  /// hoặc đã thay xong.
  OpenOutcome? _finishReadyRestore() {
    if (!files.restoreReady.existsSync()) return null;
    try {
      if (!files.db.existsSync() && files.previous.existsSync()) {
        // Bị ngắt giữa hai lần đổi tên của [_swapInRestored]: CSDL cũ đã thành bản `.old`.
        DbFiles.deleteIfExists(files.wal);
        DbFiles.deleteIfExists(files.shm);
        files.restoreReady.renameSync(files.db.path);
      } else {
        _swapInRestored();
      }
    } on FileSystemException catch (e) {
      return _isDiskFull(e) ? const LowStorage() : const CannotOpen();
    }
    return null;
  }

  /// Thiếu CSDL chính mà còn CSDL cũ của lần khôi phục bị ngắt: trả về tên chính. Null khi không có gì cần làm.
  OpenOutcome? _restorePreviousIfMissing() {
    if (files.db.existsSync() || !files.previous.existsSync()) return null;
    try {
      _movePreviousBack();
    } on FileSystemException catch (e) {
      return _isDiskFull(e) ? const LowStorage() : const CannotOpen();
    }
    return null;
  }

  /// Thay CSDL bằng bản khôi phục (đã mã hóa ở [DbFiles.restoreReady]) mà luôn còn ít nhất một CSDL: đổi tên CSDL cũ
  /// thành [DbFiles.previous] trước, rồi mới đổi tên bản mới vào.
  void _swapInRestored() {
    for (final f in files.preMigrationCopies()) {
      DbFiles.deleteIfExists(f);
    }
    _deletePreviousFiles();
    if (files.db.existsSync()) {
      files.db.renameSync(files.previous.path);
      if (files.wal.existsSync()) files.wal.renameSync(files.previousWal.path);
      if (files.shm.existsSync()) files.shm.renameSync(files.previousShm.path);
    } else {
      DbFiles.deleteIfExists(files.wal);
      DbFiles.deleteIfExists(files.shm);
    }
    files.restoreReady.renameSync(files.db.path);
  }

  /// Tạo bản sao lưu `.wwbackup` đã mã hóa Argon2id + ChaCha20-Poly1305.
  Future<Uint8List> exportBackup({
    required DriftJournalRepository openRepository,
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
    int maxFileBytes = BackupCodec.maxBackupFileBytes,
  }) async {
    final keyRes = await _readKey();
    if (keyRes is! KeyPresent) {
      throw const DbOpenException(DbOpenStage.key);
    }
    _deleteBackupRestoreTempFiles();
    Uint8List? plainBytes;
    try {
      await openRepository.copyTruncatedDbTo(files.backupTmp);
      // Giải mã tại chỗ, đọc và kiểm toàn vẹn trên isolate riêng (rà soát P1-7); byte trả về được chuyển sang (không
      // sao chép), nên xóa trắng ở `finally` là xóa bản duy nhất.
      final (bytes, dbVer) = await _decryptBackupCopyInIsolate(files.backupTmp.path, keyRes.key);
      plainBytes = bytes;
      _deleteBackupRestoreTempFiles();
      return await BackupCodec.encryptSnapshot(
        plainSqliteBytes: plainBytes,
        schemaVersion: dbVer,
        secret: secret,
        memoryKiB: memoryKiB,
        iterations: iterations,
        parallelism: parallelism,
        maxFileBytes: maxFileBytes,
      );
    } finally {
      if (plainBytes != null) {
        plainBytes.fillRange(0, plainBytes.length, 0);
      }
      _deleteBackupRestoreTempFiles();
    }
  }

  /// Khôi phục CSDL từ byte `.wwbackup` với 2 nhánh xử lý khóa Keystore an toàn:
  /// - [openRepository] != null (từ `Tôi`): dùng lại chính khóa hiện tại, không gọi `createDbKey()`.
  /// - [openRepository] == null (`Chào mừng` / `KeyLost` / `KeyStuck` / `CannotOpen`):
  ///   chỉ dọn `wipeMarker` + tạo khóa mới sau khi giải mã và `integrity_check` đạt.
  Future<RestoreOutcome> restoreFromBackup({
    required Uint8List backupBytes,
    required String secret,
    JournalRepository? openRepository,
  }) async {
    files.dir.createSync(recursive: true);
    _deleteBackupRestoreTempFiles();
    DbFiles.deleteIfExists(files.restoreReady);
    DbFiles.deleteIfExists(files.restoreKeySwapMarker);

    late final DecryptedBackupSnapshot dec;
    try {
      dec = await BackupCodec.decryptSnapshot(backupBytes: backupBytes, secret: secret);
    } on BackupWrongSecretException {
      return const RestoreWrongSecret();
    } on BackupCorruptedException {
      return const RestoreCorrupted();
    }

    if (dec.schemaVersion > schemaVersion) {
      dec.plainSqliteBytes.fillRange(0, dec.plainSqliteBytes.length, 0);
      return const RestoreNeedsUpdate();
    }

    // Mọi đường trả về từ đây đều xóa tệp tạm (kể cả bản SQLite chưa mã hóa) trong `finally`.
    try {
      try {
        final foundVer = await _writeAndVerifyPlainInIsolate(files.restoreTmp.path, dec.plainSqliteBytes);
        if (foundVer > schemaVersion) {
          return const RestoreNeedsUpdate();
        }
      } on DbOpenException {
        return const RestoreCorrupted();
      } on SqliteException {
        return const RestoreCorrupted();
      } on FileSystemException catch (e) {
        return RestoreFailed(_isDiskFull(e) ? const LowStorage() : const CannotOpen());
      } finally {
        dec.plainSqliteBytes.fillRange(0, dec.plainSqliteBytes.length, 0);
      }

      Uint8List targetKey;
      var closedOpenRepository = false;
      // Lỗi sau khi đã đóng nhật ký đang mở: trả CSDL cũ về và mở lại để app chạy tiếp với dữ liệu cũ.
      Future<RestoreFailed> failed(OpenOutcome reason) async {
        if (!closedOpenRepository) return RestoreFailed(reason);
        try {
          // Khóa không đổi ở nhánh này: bỏ bản khôi phục chưa thay vào để lần mở sau không thay nốt.
          DbFiles.deleteIfExists(files.restoreReady);
          if (files.previous.existsSync()) _discardRestored();
        } on FileSystemException {
          // Để lần mở sau thử lại (_restorePreviousIfMissing).
        }
        final again = await open();
        return RestoreFailed(reason, reopened: again is Opened ? again : null);
      }

      try {
        if (openRepository != null) {
          // Nhánh A: Máy đang mở khóa -> giữ nguyên khóa hiện tại để tránh KeyAlreadyExistsException.
          final cur = await _readKey();
          if (cur is OpenOutcome) return RestoreFailed(cur);
          if (cur is! KeyPresent) return const RestoreFailed(KeyStuck());
          targetKey = cur.key;
          await _encryptRestoreTmp(targetKey);
          await openRepository.close();
          closedOpenRepository = true;
        } else {
          // Nhánh B: Chào mừng / KeyLost / KeyStuck / CannotOpen -> chỉ xóa khóa/cờ cũ sau khi bản tạm đã hợp lệ.
          // Ghi dấu trước khi đổi khóa: bị ngắt từ đây tới khi bản tạm thành `restore-ready` thì lần mở sau làm nốt bằng
          // khóa đang có, không xóa bản tạm (CSDL cũ có thể đã không mở được bằng khóa mới). Bản sao chữ rõ ghi trước dấu:
          // bị ngắt giữa lúc mã hóa tại chỗ thì lần mở sau làm lại từ bản sao (C2).
          files.restorePlainCopy.writeAsBytesSync(files.restoreTmp.readAsBytesSync(), flush: true);
          files.restoreKeySwapMarker.writeAsBytesSync(const [], flush: true);
          try {
            await keys.deleteDbKey();
          } on Object {
            // Bỏ qua nếu chưa có khóa.
          }
          try {
            targetKey = await keys.createDbKey();
          } on KeyAlreadyExistsException {
            await keys.deleteDbKey();
            targetKey = await keys.createDbKey();
          }
          await _encryptRestoreTmp(targetKey);
          DbFiles.deleteIfExists(files.wipeMarker);
        }

        // Bản tạm đã mã hóa và kiểm xong: từ đây lần mở sau (kể cả khi bị ngắt) thay nốt bản này vào.
        files.restoreTmp.renameSync(files.restoreReady.path);
        DbFiles.deleteIfExists(files.restoreKeySwapMarker);
        _swapInRestored();
        _deleteBackupRestoreTempFiles();
        // Mở không tự quay về CSDL cũ ở đây: lỗi thì nhánh dưới trả CSDL cũ về và báo khôi phục thất bại.
        final opened = await _openGuarded();
        // Chỉ báo thành công khi mở được bản mới; không thì trả CSDL cũ về (không xóa dữ liệu nào).
        if (opened is Opened) return RestoreSucceeded(opened);
        if (files.previous.existsSync()) _discardRestored();
        if (closedOpenRepository) return await failed(opened);
        return RestoreFailed(opened);
      } on DbOpenException catch (e) {
        return await failed(e.stage == DbOpenStage.cipher ? const InstallBroken() : const CannotOpen());
      } on FileSystemException catch (e) {
        return await failed(_isDiskFull(e) ? const LowStorage() : const CannotOpen());
      } on KeyAlreadyExistsException {
        return await failed(const KeyStuck());
      } on StateError {
        return await failed(const KeyStuck());
      }
    } on DbOpenException catch (e) {
      return RestoreFailed(e.stage == DbOpenStage.cipher ? const InstallBroken() : const CannotOpen());
    } on FileSystemException catch (e) {
      return RestoreFailed(_isDiskFull(e) ? const LowStorage() : const CannotOpen());
    } on Object {
      return const RestoreFailed(KeyStuck());
    } finally {
      _deleteBackupRestoreTempFiles();
      DbFiles.deleteIfExists(files.restoreKeySwapMarker);
    }
  }

  /// Mã hóa tại chỗ [DbFiles.restoreTmp] bằng [key] trên isolate riêng (rà soát P1-7).
  Future<void> _encryptRestoreTmp(Uint8List key) => _encryptInPlaceInIsolate(files.restoreTmp.path, key);

  /// Bước "Đồng ý và tiếp tục" (luồng 1). Gọi từ màn Chào mừng: chưa có tệp CSDL.
  ///
  /// Tạo ở tệp tạm, chỉ đổi tên thành `wholewell.db` khi đã ghi xong đồng ý; app
  /// chết giữa chừng thì lần mở sau thấy khóa còn sót, xóa khóa và về Chào mừng.
  Future<OpenOutcome> createNew(ConsentInput consent) async {
    files.dir.createSync(recursive: true);
    // Xóa nốt lần xóa trước (nếu còn dở) trước khi xét tệp CSDL.
    if (files.wipeMarker.existsSync() && !await _finishWipe()) return const KeyStuck();
    if (files.db.existsSync()) throw const DbAlreadyExistsException();
    _deleteCreatingFiles();
    Uint8List key;
    try {
      try {
        key = await keys.createDbKey();
      } on KeyAlreadyExistsException {
        // Khóa còn sót khi chưa có tệp nào: không còn dữ liệu nào dùng khóa này.
        await keys.deleteDbKey();
        key = await keys.createDbKey();
      }
    } on Object {
      // Kho khóa lỗi: chưa ghi gì xuống đĩa; "Chưa đọc được khóa…" + [Thử lại].
      return const KeyStuck();
    }
    final t = now();
    final today = dayKey(t);
    final ms = t.toUtc().millisecondsSinceEpoch;
    final db = sqlite3.open(files.creating.path);
    OpenOutcome? failed;
    try {
      setUpConnection(db, key);
      db.execute('BEGIN');
      for (final s in schemaCurrent) {
        db.execute(s);
      }
      db.execute(
        "INSERT INTO meta (id, schema_version, created_at, onboarding_step) VALUES (1, ?, ?, 'body_profile')",
        [currentSchemaVersion, ms],
      );
      db.execute('INSERT INTO settings (id) VALUES (1)');
      db.execute('COMMIT');
      // Chưa có dữ liệu người dùng: kiểm tệp thật sự được mã hóa trước khi ghi.
      verifyFileEncrypted(db, files.creating);
      db.execute('BEGIN');
      db.execute("INSERT INTO consents (kind, content_version, granted_at) VALUES ('health_data', ?, ?)", [
        consent.contentVersion,
        ms,
      ]);
      db.execute(
        'INSERT INTO profile (id, age_years, age_entered_on, sex, caution, caution_answered_on, updated_at) '
        'VALUES (1, ?, ?, ?, ?, ?, ?)',
        [consent.ageYears, today, consent.sex?.name, consent.caution ? 1 : 0, today, ms],
      );
      db.execute('COMMIT');
      db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } on DbOpenException catch (e) {
      failed = switch (e.stage) {
        DbOpenStage.cipher || DbOpenStage.notEncrypted => const InstallBroken(),
        _ => const CannotOpen(),
      };
    } on Object catch (e) {
      failed = _isDiskFull(e) ? const LowStorage() : const NeedsUpdate();
    } finally {
      db.close();
    }
    if (failed != null) {
      _deleteCreatingFiles();
      try {
        await keys.deleteDbKey();
      } on Object {
        // Khóa còn sót không có tệp: lần mở sau xóa lại.
      }
      return failed;
    }
    files.creating.renameSync(files.db.path);
    return open();
  }

  /// Rút đồng ý, xóa toàn bộ (luồng 4). Xóa khóa trước để dữ liệu không đọc được
  /// ngay, rồi mới xóa tệp; có dấu "đang xóa" để làm tiếp nếu app chết giữa chừng.
  Future<void> wipeAll({JournalRepository? openRepository}) async {
    files.dir.createSync(recursive: true);
    files.wipeMarker.writeAsStringSync('1', flush: true);
    if (openRepository != null) {
      try {
        await openRepository.close();
      } on Object {
        // Đóng lỗi vẫn xóa tiếp.
      }
    }
    await _finishWipe();
  }

  /// [Bắt đầu lại] sau khi gõ XÓA (màn "Không mở được"). Đóng nhật ký đang mở
  /// (nếu có) trước khi xóa tệp.
  Future<void> startOver({JournalRepository? openRepository}) => wipeAll(openRepository: openRepository);

  /// Xóa khóa rồi xóa tệp. Xóa khóa lỗi vẫn xóa tiếp các tệp (không còn tệp thì
  /// dữ liệu cũng không còn) và giữ dấu "đang xóa" để lần sau thử xóa khóa lại.
  /// Trả về true khi đã xóa xong cả khóa lẫn tệp và đã bỏ dấu.
  Future<bool> _finishWipe() async {
    var done = true;
    try {
      await keys.deleteDbKey();
    } on Object {
      done = false;
    }
    for (final f in [...files.allDataFiles(), ...extraFilesToWipe]) {
      try {
        DbFiles.deleteIfExists(f);
      } on FileSystemException {
        done = false;
      }
    }
    if (done) DbFiles.deleteIfExists(files.wipeMarker);
    return done;
  }
}

/// Chạy trên isolate riêng: giải mã tại chỗ bản sao ở [path], đọc byte và phiên bản lược đồ (kiểm toàn vẹn).
(Uint8List, int) _decryptBackupCopy(String path, Uint8List key) {
  final f = File(path);
  decryptFileInPlace(f, key);
  final bytes = f.readAsBytesSync();
  return (bytes, verifyPlainBackupFile(f));
}

/// Chạy trên isolate riêng: ghi bản SQLite chữ rõ [plain] ra [path], kiểm toàn vẹn, trả phiên bản lược đồ. Bản sao của
/// [plain] ở isolate này được xóa trắng sau khi ghi.
int _writeAndVerifyPlain(String path, Uint8List plain) {
  final f = File(path);
  try {
    f.writeAsBytesSync(plain, flush: true);
  } finally {
    plain.fillRange(0, plain.length, 0);
  }
  return verifyPlainBackupFile(f);
}

// Các hàm gọi `runDbWork` (Isolate.run) là hàm cấp cao nhất, chỉ nhận tham số gửi được: closure tạo trong hàm của [DbOpener] có thể
// mang theo ngữ cảnh của hàm (kể cả `this` với kho khóa của nền tảng, không gửi sang isolate được).

Future<OpenOutcome?> _probeAndMigrateInIsolate(
  String dir,
  Uint8List key,
  int schemaVersion,
  Map<int, Migration> steps,
) => runDbWork(() => DbOpener._probeAndMigrate(DbFiles(Directory(dir)), key, schemaVersion, steps));

Future<(Uint8List, int)> _decryptBackupCopyInIsolate(String path, Uint8List key) =>
    runDbWork(() => _decryptBackupCopy(path, key));

Future<int> _writeAndVerifyPlainInIsolate(String path, Uint8List plain) =>
    runDbWork(() => _writeAndVerifyPlain(path, plain));

Future<void> _encryptInPlaceInIsolate(String path, Uint8List key) =>
    runDbWork(() => encryptPlainFileInPlace(File(path), key));

Future<void> _resumePlainRestoreInIsolate(String path, Uint8List key) =>
    runDbWork(() => resumePlainRestore(File(path), key));
