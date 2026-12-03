import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../view_models/backup_view_model.dart';
import 'backup_texts.dart';
import '../../common/pending_drive_delete_card.dart';
import '../../core/push_once.dart';

/// Màn Sao lưu và khôi phục (`Tôi -> Sao lưu và khôi phục`, route `/backup`).
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key, required this.viewModel});

  final BackupViewModel viewModel;

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _busy = false;

  Future<void> _disconnectDrive() async {
    final l10n = AppLocalizations.of(context);
    var deleteRemote = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(l10n.backupDisconnectTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.backupDisconnectBody),
              const SizedBox(height: AppSpacing.sm),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: deleteRemote,
                onChanged: (v) => setDialogState(() => deleteRemote = v ?? false),
                title: Text(l10n.backupDisconnectDeleteRemote),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.backupDisconnectAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final command = widget.viewModel.disconnectDrive;
      await command.execute(deleteRemote);
      if (!mounted) return;
      final cleared = okValue(command) ?? false;
      AppFeedback.showSnack(
        context,
        !deleteRemote || cleared ? l10n.backupDisconnected : l10n.backupDrivePendingDelete,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<PendingDeleteOutcome> _retryPendingDelete() async {
    final command = widget.viewModel.resolvePendingDriveDelete;
    await command.execute(true);
    return okValue(command) ?? PendingDeleteOutcome.failed;
  }

  Future<PendingDeleteOutcome> _confirmPendingDelete(bool confirm) async {
    final command = widget.viewModel.confirmPendingDriveDelete;
    await command.execute(confirm);
    return okValue(command) ?? PendingDeleteOutcome.failed;
  }

  Future<void> _dismissPendingDelete() => widget.viewModel.resolvePendingDriveDelete.execute(false);

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.meBackup)),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final last = vm.lastFileBackupAt;
          final statusText = last == null ? l10n.meBackupNever : l10n.meBackupLast(fmtBackupDateTime(last));
          final lastDrive = vm.lastDriveBackupAt;
          final driveEmail = vm.driveAccount?.email;
          final driveStatus = vm.driveEnabled
              ? [
                  if (driveEmail != null) l10n.backupDriveAccount(driveEmail),
                  lastDrive == null ? l10n.backupDriveNever : l10n.meBackupLast(fmtBackupDateTime(lastDrive)),
                ].join(' · ')
              : l10n.backupDriveIntro;
          final canBackup = vm.canBackupToFile && !_busy;
          final canRestore = vm.canRestoreFromFile && !_busy;
          void open(String location) => context.pushOnce<void>(location);

          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: [
              if (vm.pendingDriveDelete)
                Gutter(
                  top: AppSpacing.lg,
                  child: PendingDriveDeleteCard(
                    needsReauth: vm.pendingDriveDeleteNeedsReauth,
                    wrongAccount: vm.pendingDriveDeleteWrongAccount,
                    onRetry: _retryPendingDelete,
                    onConfirm: _confirmPendingDelete,
                    onDismiss: _dismissPendingDelete,
                  ),
                ),
              SectionHeader(l10n.backupFileHeader),
              Gutter(child: Text(l10n.backupFileIntro)),
              Gutter(
                top: AppSpacing.sm,
                child: Text(statusText, style: tabularNumberStyle(secondary)),
              ),
              Gutter(
                top: AppSpacing.lg,
                child: FilledButton(
                  onPressed: canBackup ? () => open(AppRoutes.backupCreate) : null,
                  child: Text(l10n.backupCreateFile),
                ),
              ),
              StandaloneTextButton(
                label: l10n.backupRestoreFile,
                onPressed: canRestore ? () => open(AppRoutes.restoreFile(AppRoutes.backup)) : null,
              ),
              SectionHeader(l10n.backupDriveHeader),
              Gutter(child: Text(driveStatus, style: tabularNumberStyle(null))),
              Gutter(
                top: AppSpacing.lg,
                child: FilledButton.tonal(
                  onPressed: !canBackup
                      ? null
                      : () => open(vm.driveEnabled ? AppRoutes.backupDriveCreate : AppRoutes.backupDriveConsent),
                  child: Text(vm.driveEnabled ? l10n.backupToDrive : l10n.backupConnectDrive),
                ),
              ),
              StandaloneTextButton(
                label: l10n.backupRestoreDrive,
                onPressed: canRestore ? () => open(AppRoutes.restoreDrive(AppRoutes.backup)) : null,
              ),
              if (vm.driveEnabled)
                DestructiveButton(label: l10n.backupDisconnectAction, onPressed: _busy ? null : _disconnectDrive),
            ],
          );
        },
      ),
    );
  }
}
