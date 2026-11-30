import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Thẻ nhắc khi còn bản sao lưu trên Google Drive chưa xóa được (mất mạng hoặc hết phiên).
///
/// Widget thuần: màn đặt nó truyền trạng thái và thao tác từ ViewModel (Sao lưu, Chào mừng, Hôm nay, Quyền riêng tư).
class PendingDriveDeleteCard extends StatefulWidget {
  const PendingDriveDeleteCard({super.key, required this.needsReauth, required this.onRetry, required this.onDismiss});

  final bool needsReauth;

  /// Đăng nhập lại để xóa; trả `true` khi đã xóa.
  final Future<bool> Function() onRetry;

  /// Người dùng tự xóa hoặc bỏ qua: bỏ cờ chờ xóa.
  final Future<void> Function() onDismiss;

  @override
  State<PendingDriveDeleteCard> createState() => _PendingDriveDeleteCardState();
}

class _PendingDriveDeleteCardState extends State<PendingDriveDeleteCard> {
  bool _busy = false;
  String? _error;

  Future<void> _retry() async {
    final failed = AppLocalizations.of(context).pendingDeleteRetryFailed;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.onRetry();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) _error = failed;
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
          if (_error != null) ...[const SizedBox(height: 6), Text(_error!, style: TextStyle(color: cs.error))],
          const SizedBox(height: 10),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _retry,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.pendingDeleteSignIn),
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
