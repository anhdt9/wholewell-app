/// Kết nối CSDL nhật ký (refactor-plan 3.2, ADR 0015, PR 5a-2).
///
/// Giữ kết nối hiện tại (tạo lúc đồng ý lần đầu, thay lúc khôi phục, đóng lúc xóa toàn bộ) và phát **một stream
/// `changes` cố định** qua mọi kết nối, để repository không phải đăng ký lại khi kết nối đổi. Đây là chỗ lệch có lý
/// do so với guide (service giữ state): repository không được biết nhau nên cần một chủ chung ở tầng dưới.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

abstract interface class JournalDbService {
  /// Kết nối hiện tại; null khi chưa mở, đang mở lại hoặc đã xóa toàn bộ.
  JournalRepository? get journal;

  /// Có kho CSDL mã hóa trên máy (mở, tạo, sao lưu, khôi phục được).
  bool get hasStorage;

  /// Thay đổi qua mọi kết nối: `seq` tăng liên tục; kết nối đổi thì phát "mọi bảng" (`JournalTables.all`).
  Stream<JournalChange> get changes;

  /// `seq` của sự kiện gần nhất, đọc đồng bộ: khi hàm ghi trả về thì đã tăng.
  int get lastChangeSeq;

  /// Đóng kết nối cũ (nếu có) rồi mở lại.
  Future<OpenOutcome> open();

  /// Tạo CSDL ở bước Đồng ý. Ném `DbAlreadyExistsException` khi đã có dữ liệu.
  Future<OpenOutcome> createNew(ConsentInput input);

  Future<Uint8List> exportBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
    int maxFileBytes = BackupCodec.maxBackupFileBytes,
  });

  /// Khôi phục thành công thì thay kết nối bằng kết nối của bản khôi phục (null nếu không mở được).
  Future<RestoreOutcome> restoreFromBackup({required Uint8List backupBytes, required String secret});

  /// Xóa toàn bộ dữ liệu; kết nối thành null.
  Future<void> startOver();

  /// Phát "mọi bảng" cho kết nối hiện tại, không mở lại: dữ liệu tính theo giờ địa phương được tính lại (đổi múi giờ
  /// khi app đang chạy).
  void refreshAll();

  /// Dừng phát `changes`. Không đóng kết nối (như trước PR 5a-2: app không đóng kết nối khi thoát).
  Future<void> dispose();
}

/// Ghép `changes` của các kết nối thành một stream cố định (ADR 0015, mục "Một stream cố định").
///
/// Mỗi kết nối là một thế hệ có `base` = `lastChangeSeq` cũ + 1. Sự kiện của kết nối mang số `base + seq` (trừ phần
/// kết nối đã ghi trước khi gắn), nên `seq` tăng liên tục; không đánh số lúc nhận sự kiện. Thay kết nối theo thứ tự:
/// hủy đăng ký kết nối cũ, gắn kết nối mới, rồi phát "mọi bảng" mang số `base`. Sự kiện tới muộn của thế hệ cũ bị bỏ.
@visibleForTesting
class JournalChangeHub {
  final _out = StreamController<JournalChange>.broadcast();
  JournalRepository? _current;
  StreamSubscription<JournalChange>? _sub;
  int _base = 0;

  /// `lastChangeSeq` của kết nối lúc gắn: các lần ghi trước đó thuộc về sự kiện "mọi bảng".
  int _offset = 0;

  JournalRepository? get current => _current;

  Stream<JournalChange> get changes => _out.stream;

  int get lastChangeSeq => _base + ((_current?.lastChangeSeq ?? _offset) - _offset);

  /// Gắn [next] làm kết nối hiện tại (null: không có kết nối) và phát "mọi bảng".
  void attach(JournalRepository? next) {
    unawaited(_sub?.cancel());
    _sub = null;
    final base = lastChangeSeq + 1;
    _current = next;
    _base = base;
    _offset = next?.lastChangeSeq ?? 0;
    if (next != null) {
      final offset = _offset;
      _sub = next.changes.listen((e) {
        if (!identical(_current, next) || e.seq <= offset || _out.isClosed) return;
        _out.add(JournalChange(base + e.seq - offset, e.tables));
      });
    }
    if (!_out.isClosed) _out.add(JournalChange(base, JournalTables.all));
  }

  /// Phát "mọi bảng" cho kết nối hiện tại (gắn lại chính nó).
  void refresh() => attach(_current);

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
    await _out.close();
  }
}

/// Bản CSDL mã hóa qua `DbOpener`.
class DriftJournalDbService implements JournalDbService {
  DriftJournalDbService(this._opener);

  final DbOpener _opener;
  final _hub = JournalChangeHub();

  @override
  JournalRepository? get journal => _hub.current;

  @override
  bool get hasStorage => true;

  @override
  Stream<JournalChange> get changes => _hub.changes;

  @override
  int get lastChangeSeq => _hub.lastChangeSeq;

  OpenOutcome _attach(OpenOutcome r) {
    _hub.attach(r is Opened ? r.repository : null);
    return r;
  }

  @override
  Future<OpenOutcome> open() async {
    final old = _hub.current;
    if (old != null) {
      _hub.attach(null);
      await old.close();
    }
    return _attach(await _opener.open());
  }

  @override
  Future<OpenOutcome> createNew(ConsentInput input) async => _attach(await _opener.createNew(input));

  @override
  Future<Uint8List> exportBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
    int maxFileBytes = BackupCodec.maxBackupFileBytes,
  }) {
    final r = _hub.current;
    if (r is! DriftJournalRepository) {
      throw StateError('Chỉ sao lưu qua tệp khi CSDL mã hóa đang mở.');
    }
    return _opener.exportBackup(
      openRepository: r,
      secret: secret,
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      maxFileBytes: maxFileBytes,
    );
  }

  @override
  Future<RestoreOutcome> restoreFromBackup({required Uint8List backupBytes, required String secret}) async {
    final outcome = await _opener.restoreFromBackup(
      backupBytes: backupBytes,
      secret: secret,
      openRepository: _hub.current,
    );
    if (outcome is RestoreSucceeded) _attach(outcome.openOutcome);
    // Lỗi sau khi đã đóng kết nối cũ: opener đã mở lại CSDL cũ.
    if (outcome is RestoreFailed && outcome.reopened != null) _attach(outcome.reopened!);
    return outcome;
  }

  @override
  Future<void> startOver() async {
    final r = _hub.current;
    _hub.attach(null);
    await _opener.startOver(openRepository: r);
  }

  @override
  void refreshAll() => _hub.refresh();

  @override
  Future<void> dispose() => _hub.dispose();
}

/// Bản không có kho CSDL: dùng một nhật ký có sẵn (test giao diện với bản bộ nhớ) hoặc không có gì (nền tảng chưa
/// có kho khóa). Không mở, tạo, sao lưu, khôi phục được.
class MemoryJournalDbService implements JournalDbService {
  MemoryJournalDbService([JournalRepository? journal]) {
    if (journal != null) _hub.attach(journal);
  }

  final _hub = JournalChangeHub();

  @override
  JournalRepository? get journal => _hub.current;

  @override
  bool get hasStorage => false;

  @override
  Stream<JournalChange> get changes => _hub.changes;

  @override
  int get lastChangeSeq => _hub.lastChangeSeq;

  static Never _noStorage() => throw StateError('Chưa có kho lưu trữ CSDL trên thiết bị.');

  @override
  Future<OpenOutcome> open() async => _noStorage();

  @override
  Future<OpenOutcome> createNew(ConsentInput input) async => _noStorage();

  @override
  Future<Uint8List> exportBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
    int maxFileBytes = BackupCodec.maxBackupFileBytes,
  }) async => throw StateError('Chỉ sao lưu qua tệp khi CSDL mã hóa đang mở.');

  @override
  Future<RestoreOutcome> restoreFromBackup({required Uint8List backupBytes, required String secret}) async =>
      _noStorage();

  @override
  Future<void> startOver() async {
    final r = _hub.current;
    _hub.attach(null);
    await r?.close();
  }

  @override
  void refreshAll() => _hub.refresh();

  @override
  Future<void> dispose() => _hub.dispose();
}
