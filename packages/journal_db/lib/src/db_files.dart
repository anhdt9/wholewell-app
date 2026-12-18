/// Các tệp của CSDL trong thư mục dữ liệu riêng của app.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

class DbFiles {
  /// Thư mục dữ liệu riêng của app (Android: filesDir; iOS: Application Support).
  final Directory dir;
  const DbFiles(this.dir);

  static const dbName = 'wholewell.db';

  File get db => File(p.join(dir.path, dbName));
  File get wal => File('${db.path}-wal');
  File get shm => File('${db.path}-shm');

  /// Tệp đang tạo ở bước Đồng ý; chỉ đổi tên thành [db] khi đã ghi xong đồng ý.
  File get creating => File(p.join(dir.path, '$dbName.creating'));

  /// Bản sao nguyên byte trước khi di chuyển từ phiên bản [fromVersion].
  File preMigrationCopy(int fromVersion) => File('${db.path}.pre-v$fromVersion');

  /// Bản sao đang ghi dở của [preMigrationCopy]; chỉ đổi tên thành bản sao khi đã sao đủ. Luồng phục hồi bỏ qua và xóa.
  File preMigrationCopyTmp(int fromVersion) => File('${db.path}.pre-v$fromVersion$_tmpSuffix');

  static const _tmpSuffix = '.tmp';

  /// CSDL cũ giữ lại trong lúc khôi phục, tới khi mở được bản mới (luôn còn ít nhất một CSDL).
  File get previous => File('${db.path}.old');
  File get previousWal => File('${previous.path}-wal');
  File get previousShm => File('${previous.path}-shm');

  /// Tệp tạm phục vụ sao lưu (sẽ xóa ngay sau khi mã hóa hoặc khi mở lại sau crash).
  File get backupTmp => File('${db.path}.backup-tmp');

  /// Tệp tạm phục vụ khôi phục (sẽ xóa ngay sau khi thay thế hoặc khi mở lại sau crash).
  File get restoreTmp => File('${db.path}.restore-tmp');

  /// Bản khôi phục đã mã hóa xong bằng khóa đang lưu trong kho khóa, chờ thay vào [db]. Chỉ đổi tên từ [restoreTmp] khi
  /// đã mã hóa và kiểm xong (bản tạm có thể còn chữ rõ); bị ngắt trước khi thay thì lần mở sau thay nốt.
  File get restoreReady => File('${db.path}.restore-ready');

  /// Dấu "khôi phục đang đổi khóa" (không chứa dữ liệu): ghi trước khi xóa khóa cũ ở nhánh khôi phục tạo khóa mới, xóa
  /// khi bản khôi phục đã mã hóa xong và thành [restoreReady]. Còn dấu thì [restoreTmp] (chữ rõ, đã kiểm) là bản duy nhất
  /// mở được bằng khóa mới: lần mở sau mã hóa nốt bằng khóa đang có rồi thay vào, không xóa.
  File get restoreKeySwapMarker => File('${db.path}.restore-keyswap');

  /// Dấu "đang xóa" (ngoài CSDL, không chứa dữ liệu sức khỏe).
  File get wipeMarker => File(p.join(dir.path, 'wholewell.wiping'));

  /// Nhật ký rollback của [restoreTmp]: còn tệp này nghĩa là lần mã hóa tại chỗ chưa xong (có thể còn trang chữ rõ).
  File get restoreTmpJournal => File('${restoreTmp.path}-journal');

  /// Bản sao chữ rõ của [restoreTmp], ghi trước khi đổi khóa ở nhánh khôi phục tạo khóa mới: bị ngắt giữa lúc mã hóa tại
  /// chỗ (đầu tệp đã mã hóa, [restoreTmp] không dùng được) thì lần mở sau làm lại từ bản này (kiểm toán 02/12/2026, C2).
  File get restorePlainCopy => File('${db.path}.restore-plain');

  List<File> backupRestoreTempFiles() => [
    backupTmp,
    File('${backupTmp.path}-wal'),
    File('${backupTmp.path}-shm'),
    File('${backupTmp.path}-journal'),
    restoreTmp,
    File('${restoreTmp.path}-wal'),
    File('${restoreTmp.path}-shm'),
    restoreTmpJournal,
    restorePlainCopy,
  ];

  List<File> preMigrationCopies() {
    if (!dir.existsSync()) return const [];
    const prefix = '$dbName.pre-v';
    return [
      for (final e in dir.listSync())
        if (e is File && p.basename(e.path).startsWith(prefix) && !e.path.endsWith(_tmpSuffix)) e,
    ];
  }

  /// Bản sao trước di chuyển còn ghi dở (app bị ngắt khi đang sao).
  List<File> preMigrationTempCopies() {
    if (!dir.existsSync()) return const [];
    const prefix = '$dbName.pre-v';
    return [
      for (final e in dir.listSync())
        if (e is File && p.basename(e.path).startsWith(prefix) && e.path.endsWith(_tmpSuffix)) e,
    ];
  }

  /// Mọi tệp thuộc CSDL (kể cả `-wal`, `-shm`, bản sao, tệp đang tạo, tệp tạm sao lưu/khôi phục).
  List<File> allDataFiles() => [
    db,
    wal,
    shm,
    creating,
    File('${creating.path}-wal'),
    File('${creating.path}-shm'),
    ...backupRestoreTempFiles(),
    restoreReady,
    restoreKeySwapMarker,
    ...preMigrationCopies(),
    ...preMigrationTempCopies(),
    previous,
    previousWal,
    previousShm,
  ];

  static void deleteIfExists(File f) {
    if (f.existsSync()) f.deleteSync();
  }
}
