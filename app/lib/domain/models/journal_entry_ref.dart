/// Một mục nhật ký ngày (món, lần uống, nước, buổi tập) theo loại và mã, dùng cho xóa có Hoàn tác (đặc tả
/// audit-decisions-2026-12, mục T2).
library;

import 'package:app_core/app_core.dart';

enum JournalEntryKind { food, dose, water, workout }

typedef JournalEntryRef = ({JournalEntryKind kind, int id});

/// Mục đang chờ xóa: [undo] hiện lại, [commit] xóa thật (gọi lần hai không làm gì).
abstract interface class UndoableDelete {
  JournalEntryRef get ref;
  void undo();
  Future<Result<void>> commit();
}
