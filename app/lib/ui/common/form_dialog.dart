/// Hộp thoại toàn màn hình cho biểu mẫu của app (K3) và các hộp thoại đi kèm (đặc tả ui-dong-bo).
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/unsaved_changes.dart';
import '../design_system/tokens.dart';

/// Biểu mẫu toàn màn hình: ✕ và nút chữ xác nhận (mặc định "Lưu"; [showConfirm] false thì ẩn, [confirmEnabled] false
/// thì tắt) trên thanh. ✕ hay Quay lại khi đã sửa ([hasChanges]) thì hỏi "Bỏ thay đổi?". Đang xử lý ([busy]) thì ✕ tắt,
/// nút xác nhận thành vòng quay; có [busyMessage] thì che thân bằng vòng quay và câu đang làm.
class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.title,
    this.confirmLabel,
    this.showConfirm = true,
    this.confirmEnabled = true,
    required this.onConfirm,
    required this.hasChanges,
    this.busy = false,
    this.busyMessage,
    this.onClose,
    required this.body,
  });

  final String title;
  final String? confirmLabel;
  final bool showConfirm;
  final bool confirmEnabled;
  final VoidCallback onConfirm;
  final bool Function() hasChanges;
  final bool busy;
  final String? busyMessage;

  /// Đóng biểu mẫu bằng lời gọi này thay cho đóng màn (biểu mẫu mở trong cùng màn với bước trước).
  final VoidCallback? onClose;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = busyMessage;
    return UnsavedChangesScope(
      hasChanges: hasChanges,
      busy: () => busy,
      onClose: onClose,
      child: FullScreenDialogScaffold(
        title: title,
        confirmLabel: confirmLabel ?? l10n.saveAction,
        showConfirm: showConfirm,
        confirmEnabled: confirmEnabled,
        onConfirm: onConfirm,
        busy: busy,
        busyLabel: message ?? title,
        body: Stack(
          children: [
            ExcludeFocus(
              excluding: busy,
              child: AbsorbPointer(absorbing: busy, child: body),
            ),
            if (busy && message != null) Positioned.fill(child: _BusyCover(message)),
          ],
        ),
      ),
    );
  }
}

class _BusyCover extends StatelessWidget {
  const _BusyCover(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.lg),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

/// Kiểm biểu mẫu khi bấm nút xác nhận. Sai thì cuộn tới ô lỗi đầu tiên: nút nằm trên thanh nên ô lỗi có thể ngoài
/// màn. Thân biểu mẫu phải dựng đủ mọi ô (không dùng danh sách dựng dần) để ô ngoài màn cũng được kiểm.
bool validateAndReveal(GlobalKey<FormState> form) {
  final invalid = form.currentState!.validateGranularly();
  if (invalid.isEmpty) return true;
  Scrollable.ensureVisible(invalid.first.context, alignment: 0.1, duration: Durations.medium2);
  return false;
}

/// Lưu hỏng ở hộp thoại toàn màn hình: giữ nguyên biểu mẫu, báo bằng hộp thoại một nút "Đóng".
Future<void> showSaveFailedDialog(BuildContext context, {String? title, String? message}) => showDialog<void>(
  context: context,
  builder: (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return AlertDialog(
      scrollable: true,
      title: Text(title ?? l10n.saveFailedDialogTitle),
      content: message == null ? null : Text(message),
      actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l10n.closeAction))],
    );
  },
);

/// Chọn ngày toàn màn hình (K8) với chữ của app. Trả null khi đóng.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) {
  final l10n = AppLocalizations.of(context);
  return showFullScreenDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: last,
    strings: DatePickerStrings(
      title: l10n.datePickerTitle,
      confirm: l10n.saveAction,
      inputModeTooltip: l10n.datePickerInputMode,
      calendarModeTooltip: l10n.datePickerCalendarMode,
    ),
  );
}
