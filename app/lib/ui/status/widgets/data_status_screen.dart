import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/restore_source_picker.dart';
import '../../common/wipe_confirm_dialog.dart';
import '../view_models/data_status_view_model.dart';

/// Màn chặn khi CSDL chưa mở được (thiết kế tổng thể, mục Trạng thái, dòng "Toàn app").
class DataStatusScreen extends StatelessWidget {
  const DataStatusScreen({super.key, required this.viewModel});

  final DataStatusViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final status = vm.status;
    final restoreRoute = vm.canRestoreFromFile
        ? () => showRestoreSourcePicker(context, base: AppRoutes.status(status))
        : null;
    Widget retry() => ListenableBuilder(
      listenable: vm.retry,
      builder: (_, _) =>
          FilledButton(onPressed: vm.retry.running ? null : vm.retry.execute, child: Text(l10n.retryAction)),
    );
    final (String text, List<Widget> actions) = switch (status) {
      DataStatus.waitingForUnlock => (l10n.dataStatusWaitingForUnlock, const <Widget>[]),
      DataStatus.keyStuck => (
        l10n.dataStatusKeyStuck,
        [retry(), FilledButton.tonal(onPressed: restoreRoute, child: Text(l10n.restoreDataAction))],
      ),
      DataStatus.cannotOpen => (
        l10n.dataStatusCannotOpen,
        [
          FilledButton(onPressed: restoreRoute, child: Text(l10n.restoreDataAction)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => _confirmStartOver(context),
            child: Text(l10n.dataStatusStartOver),
          ),
        ],
      ),
      DataStatus.installBroken => (l10n.dataStatusInstallBroken, const <Widget>[]),
      DataStatus.needsUpdate => (l10n.dataStatusNeedsUpdate, const <Widget>[]),
      DataStatus.lowStorage => (l10n.dataStatusLowStorage, [retry()]),
      DataStatus.unsupportedPlatform => (l10n.dataStatusUnsupported, const <Widget>[]),
      _ => ('', const <Widget>[]),
    };
    return Scaffold(
      body: SafeArea(
        child: status == DataStatus.loading
            // 300 ms đầu chỉ có màu nền: mở app nhanh thì không thấy vòng xoay (đặc tả audit-ux-2026-12, mục C).
            ? const Center(child: DelayedProgress(delay: Duration(milliseconds: 300)))
            // Cuộn khi màn thấp (chữ lớn, bàn phím của hộp thoại Bắt đầu lại; kiểm giao diện 03/12/2026).
            : ErrorState(message: text, actions: actions),
      ),
    );
  }

  /// "Bắt đầu lại" hỏi lại và phải gõ XÓA vì dữ liệu cũ bị xóa.
  Future<void> _confirmStartOver(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showWipeConfirmDialog(
      context,
      title: l10n.dataStatusStartOverTitle,
      body: l10n.dataStatusStartOverBody,
      confirmLabel: l10n.dataStatusStartOver,
      showInstruction: false,
    );
    if (ok) await viewModel.startOver.execute();
  }
}
