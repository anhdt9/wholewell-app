import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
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
    final restore = FilledButton.tonal(
      onPressed: vm.canRestoreFromFile ? () => showRestoreSourcePicker(context, base: AppRoutes.status(status)) : null,
      child: Text(l10n.restoreTitle),
    );
    final retry = ListenableBuilder(
      listenable: vm.retry,
      builder: (_, _) =>
          FilledButton(onPressed: vm.retry.running ? null : vm.retry.execute, child: Text(l10n.retryAction)),
    );
    final (String text, List<Widget> actions) = switch (status) {
      DataStatus.waitingForUnlock => (l10n.dataStatusWaitingForUnlock, const <Widget>[]),
      DataStatus.keyStuck => (l10n.dataStatusKeyStuck, [retry, restore]),
      DataStatus.cannotOpen => (
        l10n.dataStatusCannotOpen,
        [restore, OutlinedButton(onPressed: () => _confirmStartOver(context), child: Text(l10n.dataStatusStartOver))],
      ),
      DataStatus.installBroken => (l10n.dataStatusInstallBroken, const <Widget>[]),
      DataStatus.needsUpdate => (l10n.dataStatusNeedsUpdate, const <Widget>[]),
      DataStatus.lowStorage => (l10n.dataStatusLowStorage, [retry]),
      DataStatus.unsupportedPlatform => (l10n.dataStatusUnsupported, const <Widget>[]),
      _ => ('', const <Widget>[]),
    };
    return Scaffold(
      body: SafeArea(
        // Cuộn khi màn thấp (chữ lớn, bàn phím của hộp thoại Bắt đầu lại; kiểm giao diện 03/12/2026).
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: status == DataStatus.loading
                ? const _DelayedSpinner()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(text, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
                      for (final a in actions) ...[const SizedBox(height: 12), a],
                    ],
                  ),
          ),
        ),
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

/// Vòng xoay chỉ hiện khi chờ lâu hơn 300 ms: mở app nhanh thì chỉ thấy màu nền (đặc tả audit-ux-2026-12, mục C).
class _DelayedSpinner extends StatefulWidget {
  const _DelayedSpinner();

  @override
  State<_DelayedSpinner> createState() => _DelayedSpinnerState();
}

class _DelayedSpinnerState extends State<_DelayedSpinner> {
  static const delay = Duration(milliseconds: 300);
  late final Timer _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(delay, () => setState(() => _visible = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? const CircularProgressIndicator() : const SizedBox(width: 36, height: 36);
}
