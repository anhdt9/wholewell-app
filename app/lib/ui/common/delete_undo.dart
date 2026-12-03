/// Xóa mục nhật ký có Hoàn tác (đặc tả audit-decisions-2026-12, T2): thông báo "Đã xóa …" kèm Hoàn tác 3 giây;
/// đóng mà không bấm Hoàn tác thì xóa thật.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../domain/models/journal_entry_ref.dart';
import 'common_widgets.dart';

/// Thời gian thông báo xóa hiện (chủ dự án quyết 03/12/2026). Trình đọc màn hình đang bật thì thông báo không tự đóng
/// (`persist`), để người dùng kịp bấm Hoàn tác.
const deleteUndoDuration = actionSnackDuration;

/// Hiện thông báo "Đã xóa [name]" với Hoàn tác trên [messenger] (lấy trước khi đóng màn, để hiện ở màn trước).
void showDeleteUndo(ScaffoldMessengerState messenger, AppLocalizations l10n, String name, UndoableDelete pending) {
  messenger.hideCurrentSnackBar();
  final controller = messenger.showSnackBar(
    SnackBar(
      duration: deleteUndoDuration,
      // Thông báo có nút mặc định không tự đóng; ở đây tự đóng sau 3 giây, trừ khi trình đọc màn hình đang bật.
      persist: actionSnackPersist(messenger.context),
      content: Text(l10n.editDeleted(name)),
      action: SnackBarAction(label: l10n.undoAction, onPressed: pending.undo),
    ),
  );
  unawaited(
    controller.closed.then((reason) async {
      if (reason == SnackBarClosedReason.action) return;
      final r = await pending.commit();
      if (r is Err && messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.deleteFailedSnack)));
      }
    }),
  );
}
