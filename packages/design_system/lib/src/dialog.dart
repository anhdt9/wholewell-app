import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'tokens.dart';

/// Hộp thoại (thiết kế dai-tu-giao-dien, K5): nền nổi, bo 28, đệm 24; tiêu đề 17/24 đậm 600; thân 15/22 chữ phụ; nút chữ
/// căn phải, cách nhau 8, xuống hàng cũng cách 8. Thân là một câu ([message]) hoặc widget ([content]), chỉ truyền một
/// trong hai; tiêu đề và thân cuộn khi thiếu chỗ (bàn phím mở, chữ lớn), nút luôn ở dưới. Mở bằng [showDsDialog].
class DsDialog extends StatelessWidget {
  const DsDialog({super.key, this.title, this.message, this.content, required this.actions})
    : assert(message == null || content == null, 'message and content are mutually exclusive');

  final String? title;
  final String? message;
  final Widget? content;

  /// Nút chữ ([DsDialogAction]), nút xác nhận đứng cuối.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: title == null ? null : Text(title!),
    content: content ?? (message == null ? null : Text(message!)),
    actionsOverflowButtonSpacing: AppSpacing.sm,
    actions: actions,
  );
}

/// Nút chữ của [DsDialog]; việc phá hủy ([destructive]) màu nguy hiểm.
class DsDialogAction extends StatelessWidget {
  const DsDialogAction(this.label, {super.key, required this.onPressed, this.destructive = false});

  final String label;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) => TextButton(
    style: destructive ? DsButtonStyles.destructive(context) : null,
    onPressed: onPressed,
    child: Text(label),
  );
}

/// Mở [DsDialog] (hoặc widget có trạng thái dựng ra nó).
Future<T?> showDsDialog<T>({required BuildContext context, required WidgetBuilder builder}) =>
    showDialog<T>(context: context, builder: builder);
