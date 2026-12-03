/// Báo kết quả một lần xóa mục nhật ký (đặc tả ui-dong-bo: xóa ngay, có Hoàn tác): "Đã xóa …" kèm Hoàn tác; thông báo
/// ở lại tới khi bấm, đóng hoặc có thông báo khác.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/journal_entry_ref.dart';
import '../../l10n/app_localizations.dart';
import 'common_widgets.dart';

/// Hiện kết quả [result] của lần xóa mục [name] trên [messenger] (lấy trước khi đóng màn, để hiện ở màn trước). Mục
/// không còn thì không báo gì.
void showDeleteResult(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  String name,
  Result<UndoableDelete?> result,
) {
  if (!messenger.mounted) return;
  switch (result) {
    case Ok(value: final deleted?):
      AppFeedback.show(
        messenger,
        l10n.editDeleted(name),
        action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undo(messenger, l10n, deleted))),
      );
    case Ok():
      break;
    case Err():
      AppFeedback.show(messenger, l10n.deleteFailedSnack);
  }
}

Future<void> _undo(ScaffoldMessengerState messenger, AppLocalizations l10n, UndoableDelete deleted) async {
  final r = await deleted.undo();
  if (r is Err && messenger.mounted) AppFeedback.show(messenger, l10n.undoFailedSnack);
}
