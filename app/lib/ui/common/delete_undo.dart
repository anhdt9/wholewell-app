/// Báo kết quả một lần xóa mục nhật ký hoặc hộp trong kho (đặc tả ui-dong-bo: xóa ngay, có Hoàn tác): "Đã xóa …" kèm
/// Hoàn tác, tự đóng như mọi thông báo có nút ([AppFeedback]).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/journal_entry_ref.dart';
import '../../l10n/app_localizations.dart';
import '../labels.dart';
import 'common_widgets.dart';

/// Hiện kết quả [result] của lần xóa mục [name] trên [messenger] (lấy trước khi đóng màn, để hiện ở màn trước). Mục
/// không còn thì không báo gì.
void showDeleteResult(ScaffoldMessengerState messenger, AppLocalizations l10n, String name, Result<Undoable?> result) {
  if (!messenger.mounted) return;
  switch (result) {
    case Ok(value: final deleted?):
      AppFeedback.show(
        messenger,
        l10n.editDeleted(name),
        action: SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, deleted.undo)),
      );
    case Ok():
      break;
    case Err():
      AppFeedback.show(messenger, l10n.deleteFailedSnack);
  }
}

/// Việc của nút Hoàn tác: chạy [undo], lỗi thì báo "Chưa hoàn tác được." trên [messenger] (rà soát logic các luồng
/// 17/12/2026, mục 9: trước đây vài nút bỏ qua kết quả, người dùng tưởng đã hoàn tác).
VoidCallback undoReporting(ScaffoldMessengerState messenger, AppLocalizations l10n, UndoAction undo) {
  Future<void> run() async {
    final r = await undo();
    if (r is Err && messenger.mounted) AppFeedback.show(messenger, l10n.undoFailedSnack);
  }

  return () => unawaited(run());
}

/// Thông báo sau khi ghi nước, kèm nút Hoàn tác.
void showUndoWaterSnack(BuildContext context, {required double ml, required UndoAction onUndo}) {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  AppFeedback.show(
    messenger,
    l10n.waterLoggedSnack(fmtWaterMl(ml)),
    action: SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, onUndo)),
  );
}
