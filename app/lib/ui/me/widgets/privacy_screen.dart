import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../backup/widgets/pending_drive_delete_card.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../privacy_policy_screen.dart';
import '../view_models/privacy_view_model.dart';
import 'wipe_data_dialog.dart';

/// Màn Quyền riêng tư (`Tôi -> Quyền riêng tư`), route `/me/privacy`.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, required this.viewModel});

  final PrivacyViewModel viewModel;

  Future<void> _exportData(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.privacyExport),
        content: Text(l10n.privacyExportBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.privacyExportContinue)),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    await viewModel.exportData.execute();
    if (!context.mounted) return;
    final saved = switch (viewModel.exportData.result) {
      Ok(:final value) => value,
      _ => null,
    };
    viewModel.exportData.clearResult();
    AppFeedback.showSnack(context, saved == null ? l10n.privacyExportFailed : l10n.privacyExported);
  }

  Future<PendingDeleteOutcome> _retryPendingDelete() async {
    await viewModel.resolvePendingDriveDelete.execute(true);
    return switch (viewModel.resolvePendingDriveDelete.result) {
      Ok<PendingDeleteOutcome>(:final value) => value,
      _ => PendingDeleteOutcome.failed,
    };
  }

  Future<PendingDeleteOutcome> _confirmPendingDelete(bool confirm) async {
    await viewModel.confirmPendingDriveDelete.execute(confirm);
    return switch (viewModel.confirmPendingDriveDelete.result) {
      Ok<PendingDeleteOutcome>(:final value) => value,
      _ => PendingDeleteOutcome.failed,
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([viewModel, viewModel.exportData, viewModel.wipeAll]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final busy = vm.busy;
    final consentAt = vm.healthConsentAt;
    final driveText = vm.driveEnabled
        ? l10n.privacyDriveOn(vm.driveEmail ?? l10n.privacyDriveConnected)
        : l10n.privacyDriveOff;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.mePrivacy)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.privacyConsentsHeader, style: t.titleMedium),
          const SizedBox(height: 8),
          Text(l10n.privacyHealthConsent, style: t.bodyLarge),
          const SizedBox(height: 2),
          Text(
            consentAt == null ? l10n.privacyNoInfo : fmtBackupDateTime(consentAt),
            style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: cs.error),
            onPressed: busy
                ? null
                : () => confirmAndWithdrawConsent(context, driveEnabled: vm.driveEnabled, wipe: vm.wipeAll),
            child: Text(l10n.privacyWithdraw),
          ),
          const Divider(height: 32),
          Text(l10n.privacyCloudHeader, style: t.titleMedium),
          const SizedBox(height: 6),
          Text(driveText, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          if (vm.pendingDriveDelete) ...[
            const SizedBox(height: 12),
            PendingDriveDeleteCard(
              needsReauth: vm.pendingDriveDeleteNeedsReauth,
              wrongAccount: vm.pendingDriveDeleteWrongAccount,
              onRetry: _retryPendingDelete,
              onConfirm: _confirmPendingDelete,
              onDismiss: () => vm.resolvePendingDriveDelete.execute(false),
            ),
          ],
          const Divider(height: 32),
          Text(l10n.privacyDocsHeader, style: t.titleMedium),
          const SizedBox(height: 4),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 56,
            title: Text(l10n.onbPrivacyPolicy),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen())),
          ),
          const Divider(height: 24),
          Text(l10n.privacyDataHeader, style: t.titleMedium),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: busy ? null : () => _exportData(context),
            child: Text(l10n.privacyExport),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: cs.error),
            onPressed: busy
                ? null
                : () => confirmAndWipeAllData(context, driveEnabled: vm.driveEnabled, wipe: vm.wipeAll),
            child: Text(l10n.wipeAllAction),
          ),
        ],
      ),
    );
  }
}
