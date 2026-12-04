/// Hộp thoại Xóa toàn bộ dữ liệu và Rút đồng ý (Hồ sơ, Quyền riêng tư), cùng bước chạy lệnh xóa sau đó.
///
/// Xóa xong thì phiên về Chào mừng và `go_router` tự thay màn gốc, nên ở đây không tự đóng màn.
library;

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/wipe_confirm_dialog.dart';

/// Hỏi xóa toàn bộ dữ liệu (phải gõ chữ xác nhận; đang bật Drive thì hỏi thêm có xóa bản trên Drive không), rồi chạy
/// [wipe] với lựa chọn đó.
Future<void> confirmAndWipeAllData(
  BuildContext context, {
  required bool driveEnabled,
  required Command1<bool, bool> wipe,
}) async {
  var deleteDrive = false;
  final ok = await showWipeConfirmDialog(
    context,
    options: driveEnabled
        ? (_, setState) => _DriveCheckbox(value: deleteDrive, onChanged: (v) => setState(() => deleteDrive = v))
        : null,
  );
  if (!ok || !context.mounted) return;
  await runWipe(context, wipe: wipe, deleteDriveBackup: driveEnabled && deleteDrive);
}

/// Hỏi rút đồng ý: cũng xóa sạch dữ liệu nên xác nhận như Xóa toàn bộ, phải gõ chữ xác nhận (rà soát UX 04/12/2026,
/// mục 18); đang bật Drive thì đánh sẵn ô xóa bản trên Drive (theo mvp-overview.md), rồi chạy [wipe].
Future<void> confirmAndWithdrawConsent(
  BuildContext context, {
  required bool driveEnabled,
  required Command1<bool, bool> wipe,
}) async {
  final l10n = AppLocalizations.of(context);
  var deleteDrive = driveEnabled;
  final ok = await showWipeConfirmDialog(
    context,
    title: l10n.privacyWithdrawTitle,
    body: l10n.privacyWithdrawBody,
    confirmLabel: l10n.privacyWithdraw,
    options: driveEnabled
        ? (_, setState) => _DriveCheckbox(value: deleteDrive, onChanged: (v) => setState(() => deleteDrive = v))
        : null,
  );
  if (!ok || !context.mounted) return;
  await runWipe(context, wipe: wipe, deleteDriveBackup: driveEnabled && deleteDrive);
}

/// Chạy [wipe]; lỗi thì báo và ở lại; chọn xóa bản trên Drive mà chưa xóa được thì báo app sẽ thử lại.
Future<void> runWipe(
  BuildContext context, {
  required Command1<bool, bool> wipe,
  required bool deleteDriveBackup,
}) async {
  final l10n = AppLocalizations.of(context);
  // Lấy trước khi xóa: xóa xong màn này rời cây, thanh báo vẫn hiện ở màn Chào mừng.
  final messenger = ScaffoldMessenger.maybeOf(context);
  await wipe.execute(deleteDriveBackup);
  final res = wipe.result;
  wipe.clearResult();
  final text = switch (res) {
    Err() => l10n.wipeFailedSnack,
    Ok(value: false) when deleteDriveBackup => l10n.backupDrivePendingDelete,
    _ => null,
  };
  if (text == null || messenger == null) return;
  AppFeedback.show(messenger, text);
}

class _DriveCheckbox extends StatelessWidget {
  const _DriveCheckbox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          title: Text(l10n.backupDisconnectDeleteRemote),
        ),
        Text(l10n.wipeExportedFilesNote, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
