import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';

enum BackupSecretMode { recoveryKey, customPassword }

/// Bảo vệ mã khôi phục khi đang hiện (rà soát tổng hợp trước MVP 11/12/2026, mục 5.3): chặn chụp màn hình và ảnh xem
/// trước ở danh sách app gần đây, chép có đánh dấu nhạy cảm. Router lấy từ service của nền tảng; màn không gọi plugin.
class SecretScreenGuard {
  const SecretScreenGuard({required this.setSecure, required this.copy});

  final Future<void> Function(bool secure) setSecure;
  final Future<void> Function(String text) copy;
}

/// Hộp thoại toàn màn hình (K3) chọn mã khôi phục 24 ký tự hoặc mật khẩu tự đặt, dùng chung cho sao lưu tệp và Drive.
///
/// Nút trên thanh luôn bấm được: thiếu điều kiện thì báo ngay chỗ thiếu. [onSubmit] trả lời báo lỗi (hiện trong hộp
/// thoại "Chưa lưu được"), hoặc null khi xong hay đã tự báo.
class BackupSecretDialog extends StatefulWidget {
  const BackupSecretDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.busyMessage,
    required this.recoveryKey,
    this.noticeText,
    required this.onSubmit,
    this.guard,
  });

  final String title;
  final String confirmLabel;
  final String busyMessage;

  /// Mã khôi phục do ViewModel tạo một lần cho màn.
  final String recoveryKey;

  /// null: lời nhắc mặc định về việc chỉ người dùng giữ khóa.
  final String? noticeText;
  final Future<String?> Function(String secret) onSubmit;

  /// null (test, nền tảng chưa hỗ trợ): không chặn chụp màn hình, chép như chữ thường.
  final SecretScreenGuard? guard;

  @override
  State<BackupSecretDialog> createState() => _BackupSecretDialogState();
}

class _BackupSecretDialogState extends State<BackupSecretDialog> {
  static const _minPassword = 8;

  BackupSecretMode _mode = BackupSecretMode.recoveryKey;
  bool _confirmedSaved = false;
  final _passCtl = TextEditingController();
  final _confirmCtl = TextEditingController();
  bool _obscurePass = true;
  bool _busy = false;

  /// Đã bấm nút trên thanh: báo mọi chỗ còn thiếu, kể cả ô đang trống.
  bool _submitted = false;

  /// Các chỗ có thể còn thiếu, để cuộn tới.
  final _savedKey = GlobalKey();
  final _passKey = GlobalKey();
  final _confirmKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    unawaited(widget.guard?.setSecure(true));
  }

  @override
  void dispose() {
    unawaited(widget.guard?.setSecure(false));
    _passCtl.dispose();
    _confirmCtl.dispose();
    super.dispose();
  }

  String? _passwordError(AppLocalizations l10n) {
    if (!_submitted || _passwordValid) return null;
    // Đủ 8 ký tự mà toàn khoảng trắng: báo đúng lý do (rà soát code và luồng 18/12/2026, mục 3).
    return _passCtl.text.length < _minPassword ? l10n.backupPasswordTooShort : l10n.backupPasswordBlank;
  }

  String? _confirmError(AppLocalizations l10n) {
    final c = _confirmCtl.text;
    // Đang gõ dở thì chưa báo: chỉ báo khi đã gõ đủ số ký tự mà vẫn khác, hoặc đã bấm nút.
    final typedAll = c.isNotEmpty && c.length >= _passCtl.text.length;
    return (typedAll || _submitted) && c != _passCtl.text ? l10n.backupPasswordMismatch : null;
  }

  /// Đủ 8 ký tự và có ít nhất một ký tự không phải khoảng trắng; mật khẩu giữ nguyên văn, kể cả khoảng trắng hai đầu.
  bool get _passwordValid => _passCtl.text.length >= _minPassword && _passCtl.text.trim().isNotEmpty;

  bool get _ready => switch (_mode) {
    BackupSecretMode.recoveryKey => _confirmedSaved,
    BackupSecretMode.customPassword => _passwordValid && _passCtl.text == _confirmCtl.text,
  };

  Future<void> _submit() async {
    if (_busy) return;
    if (!_ready) {
      setState(() => _submitted = true);
      final missing = switch (_mode) {
        BackupSecretMode.recoveryKey => _savedKey,
        BackupSecretMode.customPassword => !_passwordValid ? _passKey : _confirmKey,
      };
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final field = missing.currentContext;
        if (field != null) Scrollable.ensureVisible(field, alignment: 0.1, duration: Durations.medium2);
      });
      return;
    }
    final secret = _mode == BackupSecretMode.recoveryKey ? widget.recoveryKey : _passCtl.text;
    setState(() => _busy = true);
    final error = await widget.onSubmit(secret);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) await showSaveFailedDialog(context, message: error);
  }

  Future<void> _copyKey() async {
    final copied = AppLocalizations.of(context).backupKeyCopied;
    final guard = widget.guard;
    if (guard != null) {
      await guard.copy(widget.recoveryKey);
    } else {
      await Clipboard.setData(ClipboardData(text: widget.recoveryKey));
    }
    if (!mounted) return;
    AppFeedback.showSnack(context, copied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormDialog(
      title: widget.title,
      confirmLabel: widget.confirmLabel,
      onConfirm: _submit,
      busy: _busy,
      busyMessage: widget.busyMessage,
      // Đã gõ mật khẩu hay đã đánh dấu lưu mã khôi phục: đóng thì hỏi "Bỏ thay đổi?" (đặc tả audit-ux-2026-12, mục B).
      hasChanges: () => _confirmedSaved || _passCtl.text.isNotEmpty || _confirmCtl.text.isNotEmpty,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gutter(child: NoticeCard(message: widget.noticeText ?? l10n.backupSecretNotice)),
            SectionHeader.aboveCard(l10n.backupProtectionHeader),
            Gutter(
              child: RadioGroup<BackupSecretMode>(
                groupValue: _mode,
                onChanged: (v) => setState(() {
                  _mode = v ?? _mode;
                  _submitted = false;
                }),
                child: GroupCard(
                  children: [
                    RadioRow(value: BackupSecretMode.recoveryKey, title: l10n.backupModeRecoveryKey),
                    RadioRow(value: BackupSecretMode.customPassword, title: l10n.backupModePassword),
                  ],
                ),
              ),
            ),
            ...switch (_mode) {
              BackupSecretMode.recoveryKey => _recoveryKeyFields(context, l10n),
              BackupSecretMode.customPassword => _passwordFields(l10n),
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _recoveryKeyFields(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final missing = _submitted && !_confirmedSaved;
    return [
      Gutter(
        top: AppSpacing.md,
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Vùng nhấn giữ để chọn mã cao ít nhất 48 dp (kiểm giao diện 03/12/2026).
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
                child: SelectableText(
                  widget.recoveryKey,
                  style: theme.textTheme.titleMedium?.copyWith(fontFamily: 'monospace'),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: _copyKey,
                  icon: const Icon(AppIcons.copy),
                  label: Text(l10n.backupCopy),
                ),
              ),
            ],
          ),
        ),
      ),
      Gutter(
        top: AppSpacing.md,
        child: GroupCard(
          children: [
            CheckboxRow(
              key: _savedKey,
              isError: missing,
              value: _confirmedSaved,
              onChanged: (v) => setState(() => _confirmedSaved = v),
              title: l10n.backupKeySavedConfirm,
              subtitle: missing ? l10n.backupKeyConfirmRequired : null,
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _passwordFields(AppLocalizations l10n) {
    final passwordError = _passwordError(l10n);
    return [
      Gutter(
        key: _passKey,
        top: AppSpacing.lg,
        child: TextField(
          controller: _passCtl,
          obscureText: _obscurePass,
          decoration: InputDecoration(
            labelText: l10n.backupPasswordLabel,
            helperText: l10n.backupPasswordTooShort,
            errorText: passwordError,
            suffixIcon: IconButton(
              tooltip: _obscurePass ? l10n.showAction : l10n.hideAction,
              onPressed: () => setState(() => _obscurePass = !_obscurePass),
              icon: Icon(_obscurePass ? AppIcons.show : AppIcons.hide),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      Gutter(
        key: _confirmKey,
        top: AppSpacing.lg,
        child: TextField(
          controller: _confirmCtl,
          obscureText: _obscurePass,
          decoration: InputDecoration(labelText: l10n.backupPasswordConfirmLabel, errorText: _confirmError(l10n)),
          onChanged: (_) => setState(() {}),
        ),
      ),
    ];
  }
}
