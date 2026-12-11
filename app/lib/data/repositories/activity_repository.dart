/// Hoạt động tự thêm (đặc tả custom-activity): danh sách (kể cả đã ẩn, để buổi tập cũ còn tên), thêm, sửa, ẩn và Hoàn
/// tác. Cache theo bảng (ADR 0015).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/models/journal_entry_ref.dart';
import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

abstract interface class ActivityRepository {
  /// Bảng mà [watchCustom] đọc.
  static const reads = {JournalTables.customActivities};

  /// Nghe mọi hoạt động tự thêm, kể cả đã ẩn (`CustomActivity.archived`), theo thứ tự thêm.
  CacheHandle<List<CustomActivity>> watchCustom(VoidCallback onChange);

  /// Thêm; trả mã.
  Future<Result<int>> add(CustomActivityInput input);

  /// Sửa [id]: buổi tập cũ tính theo số mới.
  Future<Result<void>> update(int id, CustomActivityInput input);

  /// Xóa: ẩn khỏi danh sách, buổi tập đã ghi giữ tên và số. Kết quả là mục để Hoàn tác.
  Future<Result<Undoable>> delete(int id);

  Future<void> dispose();
}

class CachedActivityRepository implements ActivityRepository {
  CachedActivityRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(
        db: db,
        reads: ActivityRepository.reads,
        load: (journal, _) => journal.customActivities(includeArchived: true),
        empty: const [],
      );

  final JournalDbService _db;
  final TableCache<void, List<CustomActivity>> _cache;

  /// Dữ liệu sai hay hoạt động không còn: trả lỗi thay vì ném, để màn báo "Chưa lưu được" như lỗi ghi khác; màn kiểm
  /// trước các lỗi người dùng gõ.
  Future<Result<T>> _write<T>(Future<T> Function(JournalRepository journal) write) async {
    try {
      return await writeJournal(_db, write);
    } on StateError catch (e) {
      return Result.error(ValidationException(e.message, cause: e));
    } on ArgumentError catch (e) {
      return Result.error(ValidationException('${e.message}', cause: e));
    }
  }

  @override
  CacheHandle<List<CustomActivity>> watchCustom(VoidCallback onChange) => _cache.listen(null, onChange);

  @override
  Future<Result<int>> add(CustomActivityInput input) => _write((j) => j.addCustomActivity(input));

  @override
  Future<Result<void>> update(int id, CustomActivityInput input) => _write((j) => j.updateCustomActivity(id, input));

  @override
  Future<Result<Undoable>> delete(int id) => _write((j) async {
    await j.setCustomActivityArchived(id, true);
    return _UndoDeleteActivity(_db, j, id);
  });

  @override
  Future<void> dispose() => _cache.dispose();
}

/// Hoàn tác xóa hoạt động, chỉ trên đúng kết nối đã xóa: khôi phục hay xóa toàn bộ dữ liệu thay kết nối thì thôi.
class _UndoDeleteActivity implements Undoable {
  _UndoDeleteActivity(this._db, this._journal, this._id);

  final JournalDbService _db;
  final JournalRepository _journal;
  final int _id;

  @override
  Future<Result<void>> undo() async {
    if (!identical(_db.journal, _journal)) return const Result.error(StorageException('Dữ liệu đã được thay.'));
    return writeJournal(_db, (j) => j.setCustomActivityArchived(_id, false));
  }
}
