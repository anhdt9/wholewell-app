/// Màn Thêm giờ, Sửa giờ của thời gian biểu uống nước (thiết kế water-schedule), route `/water-schedule/slot`: giờ uống,
/// lượng mỗi lần; trùng giờ thì báo; Sửa giờ có "Bỏ giờ này". Lưu xong trả `true`.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/date_time_format.dart';
import '../../core/listenable_memo.dart';
import '../view_models/water_slot_view_model.dart';

class WaterSlotScreen extends StatefulWidget {
  const WaterSlotScreen({super.key, required this.viewModel});

  final WaterSlotViewModel viewModel;

  @override
  State<WaterSlotScreen> createState() => _WaterSlotScreenState();
}

class _WaterSlotScreenState extends State<WaterSlotScreen> {
  WaterSlotViewModel get _vm => widget.viewModel;
  final _changes = ListenableMemo();
  late final TextEditingController _customCtl;

  @override
  void initState() {
    super.initState();
    final custom = _vm.customMl;
    _customCtl = TextEditingController(
      text: custom == null
          ? ''
          : (custom - custom.roundToDouble()).abs() < 0.05
          ? '${custom.round()}'
          : custom.toString().replaceAll('.', ','),
    );
  }

  @override
  void dispose() {
    _customCtl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final current = _vm.time ?? 12 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null && mounted) _vm.setTime(picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    final vm = _vm;
    if (!vm.canSave) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final time = vm.time!;
    final tomorrow = vm.startsTomorrow;
    await vm.save.execute();
    if (!mounted) return;
    final result = vm.save.result;
    vm.save.clearResult();
    switch (result) {
      case Ok(value: final created):
        navigator.pop(true);
        if (created && messenger != null) {
          AppFeedback.show(
            messenger,
            tomorrow ? l10n.waterCreatedTomorrow : l10n.waterCreatedFrom(formatMinutesHhMm(time)),
          );
        }
      case Err():
        await showSaveFailedDialog(context);
      case null:
        break;
    }
  }

  /// Bỏ giờ này (hỏi trước); giờ cuối cùng thì hỏi như Xóa thời gian biểu và có Hoàn tác.
  Future<void> _remove() async {
    final vm = _vm;
    final slot = vm.editing;
    if (slot == null || vm.remove.running) return;
    final l10n = AppLocalizations.of(context);
    final time = formatMinutesHhMm(slot.timeOfDay);
    final last = vm.isLastSlot;
    final ok = await showConfirmDialog(
      context,
      title: last ? l10n.waterDeleteTitle : l10n.waterSlotRemoveTitle(time),
      message: last ? l10n.waterDeleteBody : l10n.waterSlotRemoveBody,
      confirmLabel: last ? l10n.deleteAction : l10n.waterSlotRemoveAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    await vm.remove.execute();
    if (!mounted) return;
    final result = vm.remove.result;
    vm.remove.clearResult();
    switch (result) {
      case Ok(:final value):
        final deletion = value.deletion;
        final undo = deletion == null ? null : vm.undoDeleteOf(deletion);
        navigator.pop(true);
        if (messenger == null) return;
        if (undo == null) {
          AppFeedback.show(messenger, l10n.slotRemoved(time));
        } else {
          AppFeedback.show(
            messenger,
            l10n.waterDeletedSnack,
            action: SnackBarAction(
              label: l10n.undoAction,
              onPressed: () => unawaited(
                undo().then((r) {
                  if (r is Err) AppFeedback.show(messenger, l10n.saveFailedSnack);
                }),
              ),
            ),
          );
        }
      case Err():
        await showSaveFailedDialog(context);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save, _vm.remove]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final time = vm.time;
    final editing = vm.editing;
    return FormDialog(
      title: editing == null
          ? l10n.waterScheduleAddSlot
          : l10n.waterSlotEditTitle(formatMinutesHhMm(editing.timeOfDay)),
      confirmLabel: editing == null ? l10n.waterSlotAddAction : l10n.saveAction,
      confirmEnabled: vm.canSave,
      busy: vm.save.running || vm.remove.running,
      hasChanges: () => vm.hasUnsavedChanges,
      onConfirm: () => unawaited(_save()),
      body: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        children: [
          Gutter(
            child: GroupCard(
              children: [
                ValueTile(
                  icon: AppDuotone.time,
                  tone: ds.series4,
                  label: l10n.waterSlotTime,
                  value: time == null ? l10n.waterSlotPickTime : formatMinutesHhMm(time),
                  onTap: () => unawaited(_pickTime()),
                ),
              ],
            ),
          ),
          if (time != null && vm.duplicate)
            Gutter(
              top: AppSpacing.xs,
              child: Text(
                l10n.waterSlotDuplicate(formatMinutesHhMm(time)),
                style: t.bodySmall?.copyWith(color: ds.danger.text),
              ),
            )
          else if (time != null && vm.startsTomorrow)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: SectionNote(l10n.waterSlotPastNote(formatMinutesHhMm(time))),
            ),
          SectionHeader(l10n.waterCreateAmount),
          Gutter(
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final preset in waterPresetsMl)
                  PillChip(
                    label: '${preset.round()}',
                    semanticLabel: l10n.waterPresetMl(preset.round()),
                    selected: vm.presetMl == preset,
                    onSelected: (_) {
                      _customCtl.clear();
                      vm.selectPreset(preset);
                    },
                  ),
              ],
            ),
          ),
          Gutter(
            top: AppSpacing.md,
            child: TextField(
              controller: _customCtl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: l10n.waterOtherAmount,
                suffixText: 'ml',
                errorText: vm.customInvalid ? l10n.waterInvalid : null,
              ),
              onChanged: vm.setCustomText,
            ),
          ),
          if (editing != null) DestructiveCard(label: l10n.waterSlotRemove, onPressed: () => unawaited(_remove())),
        ],
      ),
    );
  }
}
