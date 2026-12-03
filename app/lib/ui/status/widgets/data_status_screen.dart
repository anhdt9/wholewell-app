import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../backup/widgets/restore_source_picker.dart';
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
    final ok = await showDialog<bool>(context: context, builder: (_) => const _StartOverDialog());
    if (ok == true) await viewModel.startOver.execute();
  }
}

/// Hộp thoại xác nhận xóa dữ liệu cũ; tự giữ ô nhập (hủy khi hộp thoại rời cây, sau hoạt ảnh đóng).
class _StartOverDialog extends StatefulWidget {
  const _StartOverDialog();

  @override
  State<_StartOverDialog> createState() => _StartOverDialogState();
}

class _StartOverDialogState extends State<_StartOverDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Cuộn khi bàn phím mở ở chữ lớn; Hủy luôn ở dưới (kiểm giao diện 03/12/2026, luồng 3).
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.dataStatusStartOverTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.dataStatusStartOverBody),
          const SizedBox(height: 8),
          TextField(controller: _text, autofocus: true, onChanged: (_) => setState(() {})),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancelAction)),
        TextButton(
          onPressed: _text.text.trim() == l10n.wipeConfirmWord ? () => Navigator.pop(context, true) : null,
          child: Text(l10n.dataStatusStartOver),
        ),
      ],
    );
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
