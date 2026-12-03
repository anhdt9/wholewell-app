import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import 'backup_radio_row.dart';
import '../../core/unsaved_changes.dart';

enum BackupSecretMode { recoveryKey, customPassword }

/// Phần chọn mã khôi phục 24 ký tự hoặc mật khẩu tự đặt, dùng chung cho sao lưu tệp và Drive.
///
/// [onSubmit] trả lời báo lỗi để hiện dưới nút, hoặc null khi xong (màn tự báo và đóng).
class BackupSecretSection extends StatefulWidget {
  const BackupSecretSection({
    super.key,
    required this.recoveryKey,
    this.noticeText,
    required this.primaryLabel,
    required this.busyLabel,
    required this.onSubmit,
  });

  /// Mã khôi phục do ViewModel tạo một lần cho màn.
  final String recoveryKey;

  /// null: lời nhắc mặc định về việc chỉ người dùng giữ khóa.
  final String? noticeText;
  final String primaryLabel;
  final String busyLabel;
  final Future<String?> Function(String secret) onSubmit;

  @override
  State<BackupSecretSection> createState() => _BackupSecretSectionState();
}

class _BackupSecretSectionState extends State<BackupSecretSection> {
  BackupSecretMode _mode = BackupSecretMode.recoveryKey;
  bool _confirmedSaved = false;
  final _passCtl = TextEditingController();
  final _confirmCtl = TextEditingController();
  bool _obscurePass = true;
  bool _busy = false;
  String? _errorText;

  @override
  void dispose() {
    _passCtl.dispose();
    _confirmCtl.dispose();
    super.dispose();
  }

  String? _passwordError(AppLocalizations l10n) {
    if (_mode != BackupSecretMode.customPassword) return null;
    final p = _passCtl.text;
    final c = _confirmCtl.text;
    if (p.isEmpty && c.isEmpty) return null;
    if (p.length < 8) return l10n.backupPasswordTooShort;
    if (c.isNotEmpty && p != c) return l10n.backupPasswordMismatch;
    return null;
  }

  bool get _canSubmit {
    if (_busy) return false;
    switch (_mode) {
      case BackupSecretMode.recoveryKey:
        return _confirmedSaved;
      case BackupSecretMode.customPassword:
        return _passCtl.text.length >= 8 && _passCtl.text == _confirmCtl.text;
    }
  }

  String get _activeSecret => _mode == BackupSecretMode.recoveryKey ? widget.recoveryKey : _passCtl.text;

  Future<void> _copyKey() async {
    final copied = AppLocalizations.of(context).backupKeyCopied;
    await Clipboard.setData(ClipboardData(text: widget.recoveryKey));
    if (!mounted) return;
    AppFeedback.showSnack(context, copied);
  }

  Future<void> _handleSubmit() async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final error = await widget.onSubmit(_activeSecret);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errorText = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final pwErr = _passwordError(l10n);

    // Đã gõ mật khẩu hay đã đánh dấu lưu mã khôi phục: Quay lại thì hỏi "Bỏ thay đổi?" (đặc tả audit-ux-2026-12, mục B).
    return UnsavedChangesScope(
      hasChanges: () => _confirmedSaved || _passCtl.text.isNotEmpty || _confirmCtl.text.isNotEmpty,
      busy: () => _busy,
      child: _buildSection(context, l10n, cs, t, pwErr),
    );
  }

  Widget _buildSection(BuildContext context, AppLocalizations l10n, ColorScheme cs, TextTheme t, String? pwErr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SurfaceCard(
          color: cs.surfaceContainerHighest,
          borderColor: cs.surfaceContainerHighest,
          child: Text(widget.noticeText ?? l10n.backupSecretNotice),
        ),
        const SizedBox(height: 16),
        Text(l10n.backupProtectionHeader, style: t.titleSmall),
        const SizedBox(height: 8),
        BackupRadioRow(
          label: l10n.backupModeRecoveryKey,
          selected: _mode == BackupSecretMode.recoveryKey,
          enabled: !_busy,
          onTap: () => setState(() {
            _mode = BackupSecretMode.recoveryKey;
            _errorText = null;
          }),
        ),
        BackupRadioRow(
          label: l10n.backupModePassword,
          selected: _mode == BackupSecretMode.customPassword,
          enabled: !_busy,
          onTap: () => setState(() {
            _mode = BackupSecretMode.customPassword;
            _errorText = null;
          }),
        ),
        const SizedBox(height: 16),
        if (_mode == BackupSecretMode.recoveryKey) ...[
          SurfaceCard(
            color: Colors.transparent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Vùng nhấn giữ để chọn mã cao ít nhất 48 dp (kiểm giao diện 03/12/2026).
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: SelectableText(
                    widget.recoveryKey,
                    style: t.titleMedium?.copyWith(fontFamily: 'monospace', letterSpacing: 1.1),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _busy ? null : _copyKey,
                    icon: const Icon(Symbols.content_copy, size: 18),
                    label: Text(l10n.backupCopy),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _confirmedSaved,
            onChanged: _busy ? null : (v) => setState(() => _confirmedSaved = v ?? false),
            title: Text(l10n.backupKeySavedConfirm),
          ),
        ] else ...[
          TextField(
            controller: _passCtl,
            enabled: !_busy,
            obscureText: _obscurePass,
            decoration: InputDecoration(
              labelText: l10n.backupPasswordLabel,
              suffixIcon: IconButton(
                tooltip: _obscurePass ? l10n.showAction : l10n.hideAction,
                onPressed: () => setState(() => _obscurePass = !_obscurePass),
                icon: Icon(_obscurePass ? Symbols.visibility : Symbols.visibility_off),
              ),
            ),
            onChanged: (_) => setState(() => _errorText = null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmCtl,
            enabled: !_busy,
            obscureText: _obscurePass,
            decoration: InputDecoration(labelText: l10n.backupPasswordConfirmLabel, errorText: pwErr),
            onChanged: (_) => setState(() => _errorText = null),
          ),
        ],
        if (_errorText != null) ...[const SizedBox(height: 12), Text(_errorText!, style: TextStyle(color: cs.error))],
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: _canSubmit ? _handleSubmit : null,
          child: _busy
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 12),
                    Text(widget.busyLabel),
                  ],
                )
              : Text(widget.primaryLabel),
        ),
      ],
    );
  }
}
