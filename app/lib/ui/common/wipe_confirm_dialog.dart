/// Hộp thoại xóa dữ liệu bằng cách gõ chữ xác nhận (Tôi, Quyền riêng tư, nâng cấp đồng ý, Trạng thái dữ liệu): một bản
/// duy nhất, nút xóa chỉ bật khi gõ đúng.
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/fold_text.dart';
import '../../l10n/app_localizations.dart';
import '../design_system/tokens.dart';

/// Trả true khi người dùng gõ đúng chữ xác nhận và bấm [confirmLabel]. [options] thêm lựa chọn giữa nội dung và ô gõ;
/// [showInstruction] false khi [body] đã nói chữ cần gõ.
Future<bool> showWipeConfirmDialog(
  BuildContext context, {
  String? title,
  String? body,
  String? confirmLabel,
  bool showInstruction = true,
  Widget Function(BuildContext context, StateSetter setState)? options,
}) async {
  final ok = await showDsDialog<bool>(
    context: context,
    builder: (_) => _WipeConfirmDialog(
      title: title,
      body: body,
      confirmLabel: confirmLabel,
      showInstruction: showInstruction,
      options: options,
    ),
  );
  return ok == true;
}

/// Tự giữ ô gõ (hủy khi hộp thoại rời cây, sau hoạt ảnh đóng).
class _WipeConfirmDialog extends StatefulWidget {
  const _WipeConfirmDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.showInstruction,
    required this.options,
  });

  final String? title;
  final String? body;
  final String? confirmLabel;
  final bool showInstruction;
  final Widget Function(BuildContext context, StateSetter setState)? options;

  @override
  State<_WipeConfirmDialog> createState() => _WipeConfirmDialogState();
}

class _WipeConfirmDialogState extends State<_WipeConfirmDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = widget.options;
    // Tiêu đề và nội dung cuộn trong phần còn lại khi bàn phím mở, chữ 200%; hai nút luôn ở dưới (kiểm giao diện
    // 03/12/2026, luồng 3).
    return DsDialog(
      title: widget.title ?? l10n.wipeTitle,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.body ?? l10n.wipeBody),
          if (options != null) ...[const SizedBox(height: AppSpacing.sm), options(context, setState)],
          if (widget.showInstruction) ...[
            const SizedBox(height: AppSpacing.md),
            Text(l10n.wipeTypeToConfirm(l10n.wipeConfirmWord)),
          ],
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _text,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(hintText: l10n.wipeConfirmWord),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        DsDialogAction(l10n.cancelAction, onPressed: () => Navigator.of(context).pop(false)),
        DsDialogAction(
          widget.confirmLabel ?? l10n.wipeConfirmAction,
          destructive: true,
          onPressed: foldVietnamese(_text.text.trim()) == foldVietnamese(l10n.wipeConfirmWord)
              ? () => Navigator.of(context).pop(true)
              : null,
        ),
      ],
    );
  }
}
