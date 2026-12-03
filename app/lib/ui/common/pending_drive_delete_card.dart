import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Thẻ nhắc khi còn bản sao lưu trên Google Drive chưa xóa được (mất mạng hoặc hết phiên).
///
/// Widget thuần: màn đặt nó truyền trạng thái và thao tác từ ViewModel (Sao lưu, Chào mừng, Hôm nay, Quyền riêng tư).
/// Chỉ xóa trên đúng tài khoản đã yêu cầu; cờ chưa ghi tài khoản thì hỏi xác nhận kèm email (kiểm toán 02/12/2026).
class PendingDriveDeleteCard extends StatefulWidget {
  const PendingDriveDeleteCard({
    super.key,
    required this.needsReauth,
    this.wrongAccount = false,
    required this.onRetry,
    required this.onConfirm,
    required this.onDismiss,
  });

  final bool needsReauth;

  /// Lần thử xóa gần nhất (kể cả thử lại im lặng khi mở app) gặp tài khoản khác tài khoản đã yêu cầu xóa.
  final bool wrongAccount;

  /// Đăng nhập lại để xóa.
  final Future<PendingDeleteOutcome> Function() onRetry;

  /// Trả lời hộp xác nhận xóa (khi [onRetry] trả `needsConfirm`).
  final Future<PendingDeleteOutcome> Function(bool confirm) onConfirm;

  /// Người dùng tự xóa hoặc bỏ qua: bỏ cờ chờ xóa.
  final Future<void> Function() onDismiss;

  @override
  State<PendingDriveDeleteCard> createState() => _PendingDriveDeleteCardState();
}

class _PendingDriveDeleteCardState extends State<PendingDriveDeleteCard> {
  bool _busy = false;
  String? _error;
  bool _wrongAccount = false;

  Future<void> _retry() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    var out = await widget.onRetry();
    if (!mounted) return;
    if (out.status == PendingDeleteStatus.needsConfirm) {
      // Không quay vòng xoay trong lúc chờ người dùng trả lời.
      setState(() => _busy = false);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.pendingDeleteConfirmTitle),
          content: Text(l10n.pendingDeleteConfirmBody(out.email ?? '')),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelAction)),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.deleteAction)),
          ],
        ),
      );
      if (!mounted) return;
      setState(() => _busy = true);
      out = await widget.onConfirm(ok ?? false);
      if (!mounted) return;
    }
    setState(() {
      _busy = false;
      _wrongAccount = out.status == PendingDeleteStatus.wrongAccount;
      _error = switch (out.status) {
        PendingDeleteStatus.failed => l10n.pendingDeleteRetryFailed,
        PendingDeleteStatus.wrongAccount => l10n.pendingDeleteWrongAccount,
        _ => null,
      };
    });
  }

  Future<void> _dismiss() async {
    setState(() => _busy = true);
    await widget.onDismiss();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    // Chưa bấm thử lần nào: dùng trạng thái của lần thử lại im lặng.
    final wrongAccount = _wrongAccount || (_error == null && widget.wrongAccount);
    final error = _error ?? (widget.wrongAccount ? l10n.pendingDeleteWrongAccount : null);

    return SurfaceCard(
      color: cs.surfaceContainerHighest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.info, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.needsReauth ? l10n.pendingDeleteReauth : l10n.backupDrivePendingDelete,
                  style: t.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(l10n.pendingDeleteHint, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          if (error != null) ...[const SizedBox(height: 6), Text(error, style: TextStyle(color: cs.error))],
          const SizedBox(height: 10),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _retry,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(wrongAccount ? l10n.pendingDeleteSignInAgain : l10n.pendingDeleteSignIn),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _dismiss,
            child: Text(l10n.pendingDeleteDismiss),
          ),
        ],
      ),
    );
  }
}
