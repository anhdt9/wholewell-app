/// Ghi qua kết nối CSDL hiện tại, trả `Result` (ADR 0006). Cache của repository tự làm mới theo bảng (ADR 0015).
library;

import 'package:app_core/app_core.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';

/// Chạy [write] trên nhật ký đang mở, trả giá trị của nó. Chưa mở dữ liệu hoặc ghi lỗi thì trả [StorageException].
Future<Result<T>> writeJournal<T>(JournalDbService db, Future<T> Function(JournalRepository journal) write) async {
  final j = db.journal;
  if (j == null) return const Result.error(StorageException('Chưa mở dữ liệu trên máy.'));
  try {
    return Result.ok(await write(j));
  } on StorageFullException catch (e) {
    return Result.error(StorageException('Bộ nhớ máy đầy.', full: true, cause: e));
  } on JournalStorageException catch (e) {
    return Result.error(StorageException('Không ghi được dữ liệu.', cause: e));
  }
}
