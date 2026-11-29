/// Sheet Đến giờ uống khi chạm nút "Đã uống" trên thông báo nhắc giờ (một hoặc nhiều sản phẩm cùng giờ).
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/reminder_confirm_view_model.dart';
import 'scheduled_dose_flow.dart';

/// Đọc các lần chưa đánh dấu; có thì mở sheet, xác nhận thì ghi từng lần đã chọn. Bên gọi hủy [viewModel].
Future<void> showReminderConfirmSheet(BuildContext context, ReminderConfirmViewModel viewModel) async {
  final vm = viewModel;
  await vm.load.execute();
  if (vm.items.isEmpty || !context.mounted) return;

  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: vm,
      builder: (ctx, _) {
        final l10n = AppLocalizations.of(ctx);
        final count = vm.selectedCount;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.reminderSheetTitle(formatMinutesHhMm(vm.timeOfDay)),
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final it in vm.items)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vm.isSelected(it.schedule),
                    onChanged: (v) => vm.setSelected(it.schedule, v ?? false),
                    title: Text(it.product?.name ?? l10n.doseProductFallback('${it.schedule.productId}')),
                    subtitle: Text(
                      '${fmt(it.schedule.servings * (it.product?.unitsPerServing ?? 1))} '
                      '${it.product == null ? l10n.reminderUnitFallback : countUnitLabel(it.product!.countUnit)}',
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(l10n.reminderTimeLabel),
                    OutlinedButton(
                      onPressed: () async {
                        final m = vm.pickedMinutes;
                        final t = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                        );
                        if (t != null) vm.setPickedMinutes(t.hour * 60 + t.minute);
                      },
                      child: Text(formatMinutesHhMm(vm.pickedMinutes)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: count > 0 ? () => Navigator.pop(ctx, true) : null,
                    child: Text(l10n.reminderLogSelected(count)),
                  ),
                ),
                Center(
                  child: TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.reminderLater)),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  if (confirmed != true || !context.mounted) return;
  final at = vm.logAt;
  for (final it in vm.selectedItems) {
    if (!context.mounted) return;
    await logScheduledDose(
      context,
      actions: vm.actions,
      pack: vm.pack,
      schedule: it.schedule,
      scheduleDay: it.day,
      at: at,
      product: it.product,
      onNewUlFlags: vm.showUlAlertNotice,
    );
  }
}
