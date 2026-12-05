/// Ghi "đã đọc" chất vượt giới hạn an toàn trong ngày (đặc tả alerts-improve-1, mục D). Dùng chung cho
/// `SettingsRepository` (mở Chi tiết chất) và repository ghi món, ghi bổ sung (bảng phản hồi có chất mới vượt).
library;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/ul_seen.dart';
import 'ui_state_keys.dart';

/// Thêm [ids] vào danh sách đã đọc của ngày [at]; bỏ qua khi [at] không phải hôm nay (chỉ thẻ, chuông của hôm nay
/// dùng danh sách này) hoặc [ids] rỗng.
Future<void> markUlSeenInJournal(JournalRepository j, DateTime at, Iterable<String> ids) async {
  final day = dayKey(at);
  if (ids.isEmpty || day != dayKey(clock.now())) return;
  final current = seenUlIdsFor(await j.getUiState(UiStateKeys.seenUlNutrients), day);
  final next = {...current, ...ids};
  if (next.length == current.length) return;
  await j.setUiState(UiStateKeys.seenUlNutrients, encodeSeenUl(day, next));
}

/// Bỏ [ids] khỏi danh sách đã đọc của ngày [at]; bỏ qua khi [at] không phải hôm nay hoặc không có chất nào trong đó.
Future<void> unmarkUlSeenInJournal(JournalRepository j, DateTime at, Iterable<String> ids) async {
  final day = dayKey(at);
  if (ids.isEmpty || day != dayKey(clock.now())) return;
  final current = seenUlIdsFor(await j.getUiState(UiStateKeys.seenUlNutrients), day);
  final next = current.difference(ids.toSet());
  if (next.length == current.length) return;
  await j.setUiState(UiStateKeys.seenUlNutrients, encodeSeenUl(day, next));
}

/// Như [markUlSeenInJournal] cho các cờ trong ngày ([UlFlagKind.daily]) của [flags]; lỗi ghi thì bỏ qua (thẻ vẫn hiện,
/// lần sau ghi lại).
Future<void> markNewUlFlagsSeen(JournalRepository j, DateTime at, List<UlFlag> flags) =>
    _updateSeen(flags, (ids) => markUlSeenInJournal(j, at, ids));

/// Chất mới vượt mà người dùng không được báo (ghi từ thông báo) là chưa đọc, kể cả khi hôm nay đã đọc một lần vượt
/// trước rồi xóa hoặc hoàn tác lần ghi; lỗi ghi thì bỏ qua.
Future<void> unmarkNewUlFlagsSeen(JournalRepository j, DateTime at, List<UlFlag> flags) =>
    _updateSeen(flags, (ids) => unmarkUlSeenInJournal(j, at, ids));

Future<void> _updateSeen(List<UlFlag> flags, Future<void> Function(List<String> ids) write) async {
  final ids = [
    for (final f in flags)
      if (f.kind == UlFlagKind.daily) f.nutrientId,
  ];
  if (ids.isEmpty) return;
  try {
    await write(ids);
  } on Exception {
    // Bỏ qua: chỉ là trạng thái giao diện.
  }
}
