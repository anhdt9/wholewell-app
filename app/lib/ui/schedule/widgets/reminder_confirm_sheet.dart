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
        // Danh sách cuộn trong chiều cao còn lại; giờ và hai nút luôn ở dưới, kể cả 6 sản phẩm, chữ 200%, xoay ngang
        // (kiểm giao diện 03/12/2026, luồng 1). Phần dưới tự cuộn khi chính nó cao hơn bảng.
        final footer = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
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
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: count > 0 ? () => Navigator.pop(ctx, true) : null,
              child: Text(l10n.reminderLogSelected(count), textAlign: TextAlign.center),
            ),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.reminderLater),
              ),
            ),
          ],
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: LayoutBuilder(
              builder: (ctx, constraints) {
                final list = Column(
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
                          '${it.product == null ? l10n.reminderUnitFallback : l10n.countUnit(it.product!.countUnit)}',
                        ),
                      ),
                  ],
                );
                // Bảng thấp (xoay ngang, chữ lớn): cuộn cả bảng, nút ghi ở cuối vẫn tới được.
                if (constraints.maxHeight < 320) {
                  return SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [list, footer],
                    ),
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(child: SingleChildScrollView(child: list)),
                    footer,
                  ],
                );
              },
            ),
          ),
        );
      },
    ),
  );

  if (confirmed != true || !context.mounted) return;
  if (!context.mounted) return;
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
