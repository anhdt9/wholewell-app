import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'widgets.dart';

/// Khung hộp thoại toàn màn hình của Material 3 cho biểu mẫu: ✕ bên trái, tiêu đề, nút chữ xác nhận bên phải. Nút xác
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

  /// Đệm cuối thanh khi nút cuối là nút chữ: chữ (nút tự đệm 12) thẳng lề 16.
  static const textActionPadding = EdgeInsetsDirectional.only(end: AppSpacing.xs);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        icon: const Icon(Symbols.close),
        onPressed: busy ? null : () => Navigator.maybePop(context),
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
