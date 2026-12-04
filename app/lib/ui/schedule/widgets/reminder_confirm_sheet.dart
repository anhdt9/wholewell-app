/// Bảng đáy Đến giờ uống khi chạm nút "Đã uống" trên thông báo nhắc giờ (một hoặc nhiều sản phẩm cùng giờ).
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/reminder_confirm_view_model.dart';
import 'scheduled_dose_flow.dart';

/// Đọc các lần chưa đánh dấu; có thì mở bảng đáy, xác nhận thì ghi từng lần đã chọn; không còn lần nào thì báo. Bên
/// gọi hủy [viewModel].
Future<void> showReminderConfirmSheet(BuildContext context, ReminderConfirmViewModel viewModel) async {
  final vm = viewModel;
  await vm.load.execute();
  if (!context.mounted) return;
  if (vm.items.isEmpty) {
    // Đã ghi ở chỗ khác, lịch đã đổi hay đọc lỗi: vẫn phải có phản hồi (rà soát UX 04/12/2026, mục 7).
    final l10n = AppLocalizations.of(context);
    AppFeedback.showSnack(context, vm.load.error ? l10n.readFailedSnack : l10n.reminderNothingToLog);
    return;
  }

  Widget listening(Widget Function(BuildContext context, AppLocalizations l10n) build) =>
      ListenableBuilder(listenable: vm, builder: (context, _) => build(context, AppLocalizations.of(context)));

  final confirmed = await showDsBottomSheet<bool>(
    context: context,
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    header: (_) => listening(
      (context, l10n) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
        child: Semantics(
          header: true,
          child: Text(
            l10n.reminderSheetTitle(formatMinutesHhMm(vm.timeOfDay)),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
      ),
    ),
    builder: (_) => listening(
      (context, l10n) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final it in vm.items)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              value: vm.isSelected(it.schedule),
              onChanged: (v) => vm.setSelected(it.schedule, v ?? false),
              title: Text(it.product?.name ?? l10n.doseProductFallback('${it.schedule.productId}')),
              subtitle: Text(
                '${fmt(it.schedule.servings * (it.product?.unitsPerServing ?? 1))} '
                '${it.product == null ? l10n.reminderUnitFallback : l10n.countUnit(it.product!.countUnit)}',
              ),
            ),
          ListTile(
            leading: const Icon(Symbols.schedule),
            title: Text(l10n.reminderTimeLabel),
            trailing: Text(
              formatMinutesHhMm(vm.pickedMinutes),
              style: tabularNumberStyle(Theme.of(context).textTheme.bodyLarge),
            ),
            onTap: () async {
              final m = vm.pickedMinutes;
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
              );
              if (t != null) vm.setPickedMinutes(t.hour * 60 + t.minute);
            },
          ),
        ],
      ),
    ),
    // Nút ghim đáy bảng; bảng thấp (xoay ngang, chữ lớn) thì danh sách cuộn.
    actions: (_) => listening((context, l10n) {
      final count = vm.selectedCount;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: count > 0 ? () => Navigator.pop(context, true) : null,
            child: Text(l10n.reminderLogSelected(count)),
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.reminderLater)),
        ],
      );
    }),
  );

  if (confirmed != true || !context.mounted) return;
  // Các lần đã chọn ghi trong một giao dịch, một phản hồi chung (đặc tả audit-ux-2026-12, mục A).
  await logScheduledDoses(
    context,
    actions: vm.actions,
    pack: vm.pack,
    items: [for (final it in vm.selectedItems) (schedule: it.schedule, day: it.day, product: it.product)],
    at: vm.logAt,
    onNewUlFlags: vm.showUlAlertNotice,
  );
}
