/// Một mục nhật ký ngày (món, lần uống, nước, buổi tập) theo loại và mã, dùng cho xóa có Hoàn tác (đặc tả ui-dong-bo:
/// xóa ngay, Hoàn tác làm lại đúng mục đã xóa).
library;

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart' show JournalEntryKind;

typedef JournalEntryRef = ({JournalEntryKind kind, int id});

/// Một lần xóa còn Hoàn tác được.
abstract interface class Undoable {
  /// Làm lại như trước khi xóa. Lỗi khi không ghi được hoặc dữ liệu đã được thay (khôi phục, xóa toàn bộ).
  Future<Result<void>> undo();
}

/// Một mục nhật ký vừa xóa, còn Hoàn tác được.
abstract interface class UndoableDelete implements Undoable;

/// Hoàn tác một lần ghi, sửa hay đánh dấu vừa lưu; chạy được cả khi màn và ViewModel đã đóng. Kết quả lỗi thì nơi hiện nút
/// Hoàn tác báo cho người dùng.
typedef UndoAction = Future<Result<Object?>> Function();
