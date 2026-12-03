import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../view_models/backup_view_model.dart';
import 'backup_texts.dart';

/// Hỏi trước khi thay dữ liệu hiện có bằng bản sao lưu.
Future<bool> confirmReplaceData(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.restoreReplaceTitle),
      content: Text(l10n.restoreReplaceBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.restoreAction)),
      ],
    ),
  );
  return ok ?? false;
}

/// Khôi phục xong: báo rồi về màn gốc (router chọn màn theo phiên mới).
void finishRestore(BuildContext context) {
  AppFeedback.showSnack(context, AppLocalizations.of(context).restoreSucceeded);
  context.go(AppRoutes.home);
}

/// Lưu ý "Khôi phục sẽ thay dữ liệu hiện tại".
class ReplaceDataNotice extends StatelessWidget {
  const ReplaceDataNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SurfaceCard(
      color: cs.surfaceContainerHighest,
      borderColor: cs.surfaceContainerHighest,
      child: Row(
        children: [
          const Icon(Symbols.info, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(AppLocalizations.of(context).restoreReplaceNotice)),
        ],
      ),
    );
  }
}

/// Màn Khôi phục từ tệp (`.wwbackup`): route con `restore` của Chào mừng, màn lỗi khóa và `/backup`.
class RestoreBackupScreen extends StatefulWidget {
  const RestoreBackupScreen({super.key, required this.viewModel, required this.hasExistingData});

  final BackupViewModel viewModel;

  /// Mở từ tab Tôi (đã có dữ liệu): hỏi trước khi thay.
  final bool hasExistingData;

  @override
  State<RestoreBackupScreen> createState() => _RestoreBackupScreenState();
}

class _RestoreBackupScreenState extends State<RestoreBackupScreen> {
  PickedBackupFile? _picked;
  final _secretCtl = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _errorText;

  @override
  void dispose() {
    _secretCtl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _errorText = null);
    final command = widget.viewModel.pickBackupFile;
    await command.execute();
    if (!mounted) return;
    switch (command.result) {
      case Ok<PickedBackupFile?>(value: final f?):
        setState(() => _picked = f);
      case Err<PickedBackupFile?>():
        setState(() => _errorText = l10n.restoreFileReadFailed);
      case Ok<PickedBackupFile?>() || null:
        break;
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    final file = _picked;
    if (file == null || _secretCtl.text.trim().isEmpty) return;
    if (widget.hasExistingData && !await confirmReplaceData(context)) return;
    if (!mounted) return;

    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final command = widget.viewModel.restoreFromFile;
    await command.execute((bytes: file.bytes, secret: _secretCtl.text.trim()));
    if (!mounted) return;
    switch (command.result) {
      case Ok<RestoreResult>(value: RestoreResult.succeeded):
        finishRestore(context);
      case Ok<RestoreResult>(:final value):
        setState(() {
          _busy = false;
          _errorText = restoreResultMessage(l10n, value);
        });
      case Err<RestoreResult>() || null:
        setState(() {
          _busy = false;
          _errorText = l10n.restoreFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final canRestore = !_busy && _picked != null && _secretCtl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.restoreTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.restoreFileIntro),
          const SizedBox(height: 16),
          if (_picked != null) ...[
            Text(l10n.restoreFileName(_picked!.name), style: t.bodyMedium),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _pickFile,
            icon: const Icon(Symbols.folder_open),
            label: Text(l10n.restorePickFile),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _secretCtl,
            enabled: !_busy,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: l10n.restoreSecretLabel,
              suffixIcon: IconButton(
                tooltip: _obscure ? l10n.showAction : l10n.hideAction,
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure ? Symbols.visibility : Symbols.visibility_off),
              ),
            ),
            onChanged: (_) => setState(() => _errorText = null),
          ),
          if (widget.hasExistingData) ...[const SizedBox(height: 16), const ReplaceDataNotice()],
          if (_errorText != null) ...[const SizedBox(height: 12), Text(_errorText!, style: TextStyle(color: cs.error))],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: canRestore ? _restore : null,
            child: _busy
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 12),
                      Text(l10n.restoreDecrypting),
                    ],
                  )
                : Text(l10n.restoreAction),
          ),
        ],
      ),
    );
  }
}
