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
import '../../core/system_bar_padding.dart';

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
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg).withSystemBottom(context),
            children: [
              if (vm.pendingDriveDelete)
                Gutter(
                  bottom: AppSpacing.lg,
                  child: PendingDriveDeleteCard(
                    needsReauth: vm.pendingDriveDeleteNeedsReauth,
                    wrongAccount: vm.pendingDriveDeleteWrongAccount,
                    onRetry: _retryPendingDelete,
                    onConfirm: _confirmPendingDelete,
                    onDismiss: _dismissPendingDelete,
                  ),
                ),
              // Hai nơi giữ bản sao, mỗi nơi một thẻ (chủ dự án yêu cầu 04/12/2026: thấy rõ phần trên máy và đám mây).
              Gutter(
                child: _BackupPlaceCard(
                  icon: Symbols.smartphone,
                  title: l10n.backupFileHeader,
                  children: [
                    Text(l10n.backupFileIntro),
                    const SizedBox(height: AppSpacing.sm),
                    Text(statusText, style: tabularNumberStyle(secondary)),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      onPressed: canBackup ? () => open(AppRoutes.backupCreate) : null,
                      child: Text(l10n.backupCreateFile),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton(
                      onPressed: canRestore ? () => open(AppRoutes.restoreFile(AppRoutes.backup)) : null,
                      child: Text(l10n.backupRestoreFile),
                    ),
                  ],
                ),
              ),
              Gutter(
                top: AppSpacing.lg,
                child: _BackupPlaceCard(
                  icon: Symbols.cloud,
                  title: l10n.backupDriveHeader,
                  children: [
                    Text(driveStatus, style: tabularNumberStyle(null)),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.tonal(
                      onPressed: !canBackup
                          ? null
                          : () => open(vm.driveEnabled ? AppRoutes.backupDriveCreate : AppRoutes.backupDriveConsent),
                      child: Text(vm.driveEnabled ? l10n.backupToDrive : l10n.backupConnectDrive),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton(
                      onPressed: canRestore ? () => open(AppRoutes.restoreDrive(AppRoutes.backup)) : null,
                      child: Text(l10n.backupRestoreDrive),
                    ),
                    if (vm.driveEnabled) ...[
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                        onPressed: _busy ? null : _disconnectDrive,
                        child: Text(l10n.backupDisconnectAction),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Một nơi giữ bản sao (máy này, Google Drive): thẻ viền M3, biểu tượng và tên ở đầu, các việc xếp dọc bên dưới.
class _BackupPlaceCard extends StatelessWidget {
  const _BackupPlaceCard({required this.icon, required this.title, required this.children});

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: Icon(icon),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Semantics(header: true, child: Text(title, style: theme.textTheme.titleMedium)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ...children,
          ],
        ),
      ),
    );
  }
}
