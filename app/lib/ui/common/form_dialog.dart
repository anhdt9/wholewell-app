/// Hộp thoại toàn màn hình cho biểu mẫu của app (K3) và các hộp thoại đi kèm (đặc tả ui-dong-bo).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/unsaved_changes.dart';
import 'common_widgets.dart';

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
    this.onBack,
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

  /// Quay lại của hệ thống (không phải ✕): trả true khi đã xử lý (vd. xóa chữ trong ô tìm), biểu mẫu không đóng. Có
  /// [onBack] thì ✕ đóng thẳng (vẫn hỏi "Bỏ thay đổi?"), không đi qua [onBack].
  final bool Function()? onBack;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = busyMessage;
    return UnsavedChangesScope(
      hasChanges: hasChanges,
      busy: () => busy,
      onClose: onClose,
      onBack: onBack,
      child: FullScreenDialogScaffold(
        title: title,
        confirmLabel: confirmLabel ?? l10n.saveAction,
        showConfirm: showConfirm,
        confirmEnabled: confirmEnabled,
        onConfirm: onConfirm,
        busy: busy,
        busyLabel: message ?? title,
        onClose: onBack == null
            ? null
            : () => unawaited(UnsavedChangesScope.close(context, hasChanges: hasChanges, onClose: onClose)),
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

/// Thân biểu mẫu cuộn được, dựng đủ mọi ô (khác `ListView` dựng dần) để [revealFirstError] tìm được ô lỗi ngoài màn.
class FormScrollBody extends StatelessWidget {
  const FormScrollBody({
    super.key,
    this.padding = const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
    required this.children,
  });

  final EdgeInsetsGeometry padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: padding,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

/// Cuộn tới chỗ lỗi đầu tiên bên dưới [context] sau lần dựng kế tiếp: ô nhập hay dòng giá trị có lỗi, hoặc câu
/// [FieldErrorText]. Gọi ngay sau `setState` bật lỗi khi bấm nút xác nhận.
void revealFirstError(BuildContext context) => WidgetsBinding.instance.addPostFrameCallback((_) {
  if (!context.mounted) return;
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    final error = switch (e.widget) {
      InputDecorator(:final decoration) => decoration.errorText != null,
      ValueTile(:final errorText) => errorText != null,
      FieldErrorText() => true,
      _ => false,
    };
    error ? found = e : e.visitChildren(visit);
  }

  context.visitChildElements(visit);
  final target = found;
  if (target != null) Scrollable.ensureVisible(target, alignment: 0.1, duration: Durations.medium2);
});

/// Lưu hỏng ở hộp thoại toàn màn hình: giữ nguyên biểu mẫu, báo bằng hộp thoại một nút "Đóng".
Future<void> showSaveFailedDialog(BuildContext context, {String? title, String? message}) => showDsDialog<void>(
  context: context,
  builder: (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return DsDialog(
      title: title ?? l10n.saveFailedDialogTitle,
      message: message,
      actions: [DsDialogAction(l10n.closeAction, onPressed: () => Navigator.of(ctx).pop())],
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
      confirm: l10n.datePickerConfirm,
      inputModeTooltip: l10n.datePickerInputMode,
      calendarModeTooltip: l10n.datePickerCalendarMode,
    ),
  );
}
