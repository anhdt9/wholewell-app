import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/error_log_export_outcome.dart';
import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/pending_drive_delete_card.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../../routing/app_router.dart';
import '../view_models/privacy_view_model.dart';
import 'wipe_data_dialog.dart';
import '../../core/system_bar_padding.dart';

/// Màn Quyền riêng tư (`Tôi -> Quyền riêng tư`), route `/me/privacy`.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, required this.viewModel});

  final PrivacyViewModel viewModel;

  Future<void> _exportData(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final go = await showConfirmDialog(
      context,
      title: l10n.privacyExport,
      message: l10n.privacyExportBody,
      confirmLabel: l10n.privacyExportContinue,
    );
    if (!go || !context.mounted) return;
    await viewModel.exportData.execute();
    if (!context.mounted) return;
    final result = viewModel.exportData.result;
    viewModel.exportData.clearResult();
    switch (result) {
      case Ok(value: _?):
        AppFeedback.showSnack(context, l10n.privacyExported);
      // Hủy chọn chỗ lưu: không báo gì (rà soát UX 04/12/2026, mục 15).
      case Ok() || null:
        break;
      case Err():
        AppFeedback.showSnack(context, l10n.privacyExportFailed);
    }
  }

  /// Xuất nhật ký lỗi (đặc tả error-log-export): không hỏi lại vì tệp không có dữ liệu sức khỏe; chạm thêm lúc đang
  /// lưu thì bỏ qua.
  Future<void> _exportErrorLog(BuildContext context) async {
    if (viewModel.exportErrorLog.running) return;
    final l10n = AppLocalizations.of(context);
    await viewModel.exportErrorLog.execute();
    if (!context.mounted) return;
    final result = viewModel.exportErrorLog.result;
    viewModel.exportErrorLog.clearResult();
    switch (result) {
      case Ok(value: ErrorLogExportOutcome.empty):
        AppFeedback.showSnack(context, l10n.privacyErrorLogEmpty);
      case Ok(value: ErrorLogExportOutcome.saved):
        AppFeedback.showSnack(context, l10n.privacyErrorLogSaved);
      // Hủy chọn chỗ lưu: không báo gì.
      case Ok() || null:
        break;
      case Err():
        AppFeedback.showSnack(context, l10n.privacyErrorLogFailed);
    }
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
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: viewModel.changes, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final ds = context.dsColors;
    final busy = vm.busy;
    final consentAt = vm.healthConsentAt;
    final driveText = vm.driveEnabled
        ? l10n.privacyDriveOn(vm.driveEmail ?? l10n.privacyDriveConnected)
        : l10n.privacyDriveOff;

    final wiping = vm.wipeAll.running;
    return PopScope(
      // Đang xóa toàn bộ dữ liệu: không rời màn giữa chừng.
      canPop: !wiping,
      child: Scaffold(
        appBar: DsAppBar(title: Text(l10n.mePrivacy)),
        body: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
          children: [
            if (wiping) const LinearProgressIndicator(),
            SectionHeader.aboveCard(l10n.privacyConsentsHeader, top: AppSpacing.sm),
            Gutter(
              child: GroupCard(
                children: [
                  ListRow(
                    leading: IconBadge(AppDuotone.consent, tone: ds.brand),
                    title: l10n.privacyHealthConsent,
                    subtitle: consentAt == null ? l10n.privacyNoInfo : fmtBackupDateTime(consentAt),
                  ),
                  DestructiveTile(
                    icon: AppDuotone.withdrawConsent,
                    label: l10n.privacyWithdraw,
                    onPressed: busy
                        ? null
                        : () => confirmAndWithdrawConsent(context, driveEnabled: vm.driveEnabled, wipe: vm.wipeAll),
                  ),
                ],
              ),
            ),
            SectionHeader.aboveCard(l10n.privacyCloudHeader),
            Gutter(
              child: GroupCard(
                children: [
                  ListRow(
                    leading: IconBadge(AppDuotone.drive, tone: ds.brand),
                    title: driveText,
                    trailing: const Chevron(),
                    enabled: !busy,
                    onTap: () => context.pushOnce<void>(AppRoutes.backup),
                  ),
                ],
              ),
            ),
            if (vm.pendingDriveDelete)
              Gutter(
                top: AppSpacing.md,
                child: PendingDriveDeleteCard(
                  needsReauth: vm.pendingDriveDeleteNeedsReauth,
                  wrongAccount: vm.pendingDriveDeleteWrongAccount,
                  onRetry: _retryPendingDelete,
                  onConfirm: _confirmPendingDelete,
                  onDismiss: () => vm.resolvePendingDriveDelete.execute(false),
                ),
              ),
            SectionHeader.aboveCard(l10n.privacyDocsHeader),
            Gutter(
              child: GroupCard(
                children: [
                  ListRow(
                    leading: IconBadge(AppDuotone.document, tone: ds.brand),
                    title: l10n.onbPrivacyPolicy,
                    trailing: const Chevron(),
                    onTap: () => context.pushOnce<void>(AppRoutes.privacyPolicy),
                  ),
                ],
              ),
            ),
            SectionHeader.aboveCard(l10n.privacyDataHeader),
            // "Xuất báo cáo" mở màn mới (mũi tên); hai dòng dưới mở hộp thoại: không mũi tên (rà soát UX 04/12/2026, mục 28).
            Gutter(
              child: GroupCard(
                children: [
                  ListRow(
                    leading: IconBadge(AppDuotone.report, tone: ds.brand),
                    title: l10n.reportExport,
                    subtitle: l10n.reportExportSubtitle,
                    trailing: const Chevron(),
                    enabled: !busy,
                    onTap: () => context.pushOnce<void>(AppRoutes.reportExport),
                  ),
                  ListRow(
                    leading: IconBadge(AppDuotone.export, tone: ds.brand),
                    title: l10n.privacyExport,
                    subtitle: l10n.privacyExportSubtitle,
                    enabled: !busy,
                    onTap: () => _exportData(context),
                  ),
                  ListRow(
                    leading: IconBadge(AppDuotone.errorLog, tone: ds.brand),
                    title: l10n.privacyErrorLogExport,
                    subtitle: l10n.privacyErrorLogExportSubtitle,
                    onTap: () => _exportErrorLog(context),
                  ),
                  DestructiveTile(
                    label: l10n.wipeAllAction,
                    onPressed: busy
                        ? null
                        : () => confirmAndWipeAllData(context, driveEnabled: vm.driveEnabled, wipe: vm.wipeAll),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
