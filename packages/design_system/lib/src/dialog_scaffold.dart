import 'package:material_ui/material_ui.dart';

import 'app_bar.dart';
import 'icons.dart';
import 'tokens.dart';
import 'widgets.dart';

/// Khung biểu mẫu toàn màn hình (K3): ✕ bên trái, tiêu đề, nút chữ xác nhận bên phải. Nút xác
/// nhận bấm được cả khi thiếu hay sai (biểu mẫu báo lỗi dưới ô), ẩn khi [showConfirm] false (vd. chưa có gì để lưu),
/// tắt khi [confirmEnabled] false (vd. chưa chọn gì); đang xử lý thì thành vòng quay và ✕ tắt. ✕ đi qua `Navigator.maybePop`, nên `PopScope` của biểu mẫu hỏi trước
/// khi bỏ thay đổi.
class FullScreenDialogScaffold extends StatelessWidget {
  const FullScreenDialogScaffold({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.showConfirm = true,
    this.confirmEnabled = true,
    required this.onConfirm,
    required this.body,
    this.busy = false,
    this.busyLabel,
    this.onClose,
  });

  final String title;
  final String confirmLabel;
  final bool showConfirm;
  final bool confirmEnabled;
  final VoidCallback onConfirm;
  final Widget body;
  final bool busy;

  /// Nhãn trợ năng của vòng quay khi [busy].
  final String? busyLabel;

  /// Việc của ✕ thay cho `Navigator.maybePop` (vd. biểu mẫu xử lý riêng nút Quay lại của hệ thống).
  final VoidCallback? onClose;

  /// Đệm cuối thanh khi nút cuối là nút chữ: chữ (nút tự đệm 12) thẳng lề 16.
  static const textActionPadding = EdgeInsetsDirectional.only(end: AppSpacing.xs);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: DsAppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        icon: const Icon(AppIcons.close),
        onPressed: busy ? null : (onClose ?? () => Navigator.maybePop(context)),
      ),
      title: Text(title),
      actionsPadding: textActionPadding,
      actions: [
        if (busy)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Center(child: ButtonSpinner(semanticsLabel: busyLabel)),
          )
        else if (showConfirm)
          TextButton(onPressed: confirmEnabled ? onConfirm : null, child: Text(confirmLabel)),
      ],
    ),
    body: SafeArea(top: false, child: body),
  );
}
