/// Hộp thoại Xóa toàn bộ dữ liệu và Rút đồng ý (Hồ sơ, Quyền riêng tư), cùng bước chạy lệnh xóa sau đó.
///
/// Xóa xong thì phiên về Chào mừng và `go_router` tự thay màn gốc, nên ở đây không tự đóng màn.
library;

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// Hỏi xóa toàn bộ dữ liệu (phải gõ chữ xác nhận; đang bật Drive thì hỏi thêm có xóa bản trên Drive không), rồi chạy
/// [wipe] với lựa chọn đó.
Future<void> confirmAndWipeAllData(
  BuildContext context, {
  required bool driveEnabled,
  required Command1<bool, bool> wipe,
}) async {
  final l10n = AppLocalizations.of(context);
  var typed = '';
  var deleteDrive = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final cs = Theme.of(ctx).colorScheme;
        final canConfirm = typed.trim() == l10n.wipeConfirmWord;
        return AlertDialog(
          title: Text(l10n.wipeTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.wipeBody),
                if (driveEnabled) ...[
                  const SizedBox(height: 8),
                  _DriveCheckbox(value: deleteDrive, onChanged: (v) => setDialogState(() => deleteDrive = v)),
                ],
                const SizedBox(height: 12),
                Text(l10n.wipeTypeToConfirm(l10n.wipeConfirmWord)),
                const SizedBox(height: 8),
                TextField(
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(hintText: l10n.wipeConfirmWord),
                  onChanged: (v) => setDialogState(() => typed = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: canConfirm ? () => Navigator.of(ctx).pop(true) : null,
              child: Text(l10n.wipeConfirmAction),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return;
  await runWipe(context, wipe: wipe, deleteDriveBackup: driveEnabled && deleteDrive);
}

/// Hỏi rút đồng ý (đang bật Drive thì đánh sẵn ô xóa bản trên Drive, theo mvp-overview.md), rồi chạy [wipe].
Future<void> confirmAndWithdrawConsent(
  BuildContext context, {
  required bool driveEnabled,
  required Command1<bool, bool> wipe,
}) async {
  final l10n = AppLocalizations.of(context);
  var deleteDrive = driveEnabled;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: Text(l10n.privacyWithdrawTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.privacyWithdrawBody),
              if (driveEnabled) ...[
                const SizedBox(height: 8),
                _DriveCheckbox(value: deleteDrive, onChanged: (v) => setDialogState(() => deleteDrive = v)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.privacyWithdraw),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return;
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
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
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
