/// Hỏi "Bỏ thay đổi?" trước khi đóng form đã sửa (đặc tả audit-ux-2026-12, mục B).
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/common_widgets.dart';

/// Hộp thoại "Bỏ thay đổi?": true khi người dùng chọn bỏ; "Ở lại", chạm ngoài hay Quay lại đều là false.
Future<bool> confirmDiscardChanges(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: l10n.discardChangesTitle,
    message: l10n.discardChangesBody,
    cancelLabel: l10n.discardChangesStay,
    confirmLabel: l10n.discardChangesConfirm,
    destructive: true,
  );
}

/// Bọc màn có form: Quay lại, vuốt từ mép hay nút ← mà form đã sửa ([hasChanges]) thì hỏi trước khi đóng; chưa sửa
/// thì đóng ngay. Đang lưu ([busy]) thì bỏ qua lần Quay lại (lưu xong màn tự đóng). Màn tự đóng sau khi lưu
/// (`Navigator.pop`, `context.pop`) không bị chặn. Có [onClose] thì đóng form bằng lời gọi đó (vd. về bước trước
/// trong cùng màn) thay cho đóng màn.
class UnsavedChangesScope extends StatelessWidget {
  const UnsavedChangesScope({
    super.key,
    required this.hasChanges,
    this.busy,
    this.onClose,
    this.onBack,
    required this.child,
  });

  final bool Function() hasChanges;
  final bool Function()? busy;
  final VoidCallback? onClose;

  /// Gọi trước mỗi lần Quay lại đi qua `PopScope`; trả true khi đã xử lý (vd. xóa chữ trong ô tìm) thì không đóng.
  final bool Function()? onBack;
  final Widget child;

  /// Đóng form: đã sửa thì hỏi "Bỏ thay đổi?" trước. Có [onClose] thì đóng bằng lời gọi đó thay cho đóng màn.
  static Future<void> close(
    BuildContext context, {
    required bool Function() hasChanges,
    VoidCallback? onClose,
    Object? result,
  }) async {
    final navigator = Navigator.of(context);
    if (hasChanges() && !await confirmDiscardChanges(context)) return;
    if (!navigator.mounted) return;
    if (onClose != null) {
      onClose();
    } else {
      navigator.pop(result);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop || (busy?.call() ?? false)) return;
      if (onBack?.call() ?? false) return;
      await close(context, hasChanges: hasChanges, onClose: onClose, result: result);
    },
    child: child,
  );
}
