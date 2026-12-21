import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../view_models/backup_view_model.dart';
import 'backup_secret_dialog.dart';
import 'backup_texts.dart';

/// Hỏi trước khi thay dữ liệu hiện có bằng bản sao lưu.
Future<bool> confirmReplaceData(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: l10n.restoreReplaceTitle,
    message: l10n.restoreReplaceBody,
    confirmLabel: l10n.restoreAction,
    destructive: true,
  );
}

/// Khôi phục xong: báo rồi về màn gốc (router chọn màn theo phiên mới).
void finishRestore(BuildContext context) {
  AppFeedback.showSnack(context, AppLocalizations.of(context).restoreSucceeded);
  context.go(AppRoutes.home);
}

/// Khôi phục không được vì lỗi chung (không phải sai mã): báo bằng hộp thoại, giữ nguyên biểu mẫu.
Future<void> showRestoreFailedDialog(BuildContext context, String message) =>
    showSaveFailedDialog(context, title: AppLocalizations.of(context).restoreFailedTitle, message: message);

/// Ô mã khôi phục hoặc mật khẩu, có nút hiện/ẩn; đang hiện rõ thì chặn chụp màn hình như lúc tạo.
class RestoreSecretField extends StatefulWidget {
  const RestoreSecretField({
    super.key,
    required this.controller,
    required this.errorText,
    required this.onChanged,
    this.guard,
  });

  final TextEditingController controller;
  final String? errorText;
  final VoidCallback onChanged;

  /// null (test, nền tảng chưa hỗ trợ): không chặn chụp màn hình.
  final SecretScreenGuard? guard;

  @override
  State<RestoreSecretField> createState() => _RestoreSecretFieldState();
}

class _RestoreSecretFieldState extends State<RestoreSecretField> {
  bool _obscure = true;

  void _toggle() {
    setState(() => _obscure = !_obscure);
    unawaited(widget.guard?.setSecure(!_obscure));
  }

  @override
  void dispose() {
    if (!_obscure) unawaited(widget.guard?.setSecure(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      decoration: InputDecoration(
        labelText: l10n.restoreSecretLabel,
        errorText: widget.errorText,
        errorMaxLines: 3,
        suffixIcon: IconButton(
          tooltip: _obscure ? l10n.showAction : l10n.hideAction,
          onPressed: _toggle,
          icon: Icon(_obscure ? AppIcons.show : AppIcons.hide),
        ),
      ),
      onChanged: (_) => widget.onChanged(),
    );
  }
}

/// Khôi phục từ tệp (`.wwbackup`), hộp thoại toàn màn hình: route con `restore` của Chào mừng, màn lỗi khóa và
/// `/backup`.
class RestoreBackupScreen extends StatefulWidget {
  const RestoreBackupScreen({super.key, required this.viewModel, required this.hasExistingData, this.guard});

  final BackupViewModel viewModel;

  /// Mở từ tab Tôi (đã có dữ liệu): hỏi trước khi thay.
  final bool hasExistingData;

  /// Chặn chụp màn hình khi mã hay mật khẩu đang hiện rõ.
  final SecretScreenGuard? guard;

  @override
  State<RestoreBackupScreen> createState() => _RestoreBackupScreenState();
}

class _RestoreBackupScreenState extends State<RestoreBackupScreen> {
  PickedBackupFile? _picked;
  final _secretCtl = TextEditingController();
  bool _busy = false;
  String? _fileError;
  String? _secretError;

  @override
  void dispose() {
    _secretCtl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _fileError = null);
    final command = widget.viewModel.pickBackupFile;
    await command.execute();
    if (!mounted) return;
    switch (command.result) {
      case Ok<PickedBackupFile?>(value: final f?):
        setState(() => _picked = f);
      case Err<PickedBackupFile?>():
        // Bỏ tệp đã chọn trước: người dùng định đổi tệp, khôi phục bằng tệp cũ là thay nhầm dữ liệu.
        setState(() {
          _picked = null;
          _fileError = l10n.restoreFileReadFailed;
        });
      case Ok<PickedBackupFile?>() || null:
        break;
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final file = _picked;
    final secret = _secretCtl.text;
    final secretMissing = secret.isEmpty;
    setState(() {
      if (file == null) _fileError ??= l10n.restorePickFileRequired;
      _secretError = secretMissing ? l10n.restoreSecretRequired : null;
    });
    if (file == null || secretMissing) {
      revealFirstError(context);
      return;
    }
    if (widget.hasExistingData && !await confirmReplaceData(context)) return;
    if (!mounted) return;

    setState(() => _busy = true);
    final command = widget.viewModel.restoreFromFile;
    await command.execute((bytes: file.bytes, secret: secret));
    if (!mounted) return;
    switch (command.result) {
      case Ok<RestoreResult>(value: RestoreResult.succeeded):
        finishRestore(context);
      case Ok<RestoreResult>(value: RestoreResult.wrongSecretOrCorrupted):
        setState(() {
          _busy = false;
          _secretError = l10n.restoreWrongSecret;
        });
      case Ok<RestoreResult>(:final value):
        setState(() => _busy = false);
        await showRestoreFailedDialog(context, restoreResultMessage(l10n, value));
      case Err<RestoreResult>() || null:
        setState(() => _busy = false);
        await showRestoreFailedDialog(context, l10n.restoreFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final picked = _picked;
    final fileError = _fileError;
    return FormDialog(
      title: l10n.restoreAction,
      confirmLabel: l10n.restoreAction,
      onConfirm: _restore,
      busy: _busy,
      busyMessage: l10n.restoreDecrypting,
      hasChanges: () => _picked != null || _secretCtl.text.isNotEmpty,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gutter(child: Text(l10n.restoreFileIntro, style: Theme.of(context).textTheme.bodyLarge)),
            Gutter(
              top: AppSpacing.lg,
              child: FilledButton.tonalIcon(
                onPressed: _pickFile,
                icon: const Icon(AppIcons.file),
                label: Text(l10n.restorePickFile),
              ),
            ),
            if (picked != null) Gutter(top: AppSpacing.sm, child: Text(l10n.restoreFileName(picked.name))),
            if (fileError != null) Gutter(top: AppSpacing.sm, child: FieldErrorText(fileError)),
            Gutter(
              top: AppSpacing.lg,
              child: RestoreSecretField(
                controller: _secretCtl,
                guard: widget.guard,
                errorText: _secretError,
                onChanged: () => setState(() => _secretError = null),
              ),
            ),
            if (widget.hasExistingData)
              Gutter(
                top: AppSpacing.lg,
                child: SafetyNote(message: l10n.restoreReplaceNotice),
              ),
          ],
        ),
      ),
    );
  }
}
