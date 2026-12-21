/// Màn Thêm lịch tập, Sửa lịch tập (thiết kế planner, "Đợt 4. Lịch tập"), hộp thoại toàn màn hình: tên, hoạt động và
/// số phút, lặp lại, ngày bắt đầu (khi thêm), kết thúc, giờ, nhắc giờ; xóa khi sửa.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/activity_icon.dart';
import '../../core/date_time_format.dart';
import '../../core/listenable_memo.dart';
import '../../core/repeat_section.dart';
import '../view_models/workout_plan_form_view_model.dart';
import '../../core/push_once.dart';

class WorkoutPlanFormScreen extends StatefulWidget {
  const WorkoutPlanFormScreen({super.key, required this.viewModel});

  final WorkoutPlanFormViewModel viewModel;

  @override
  State<WorkoutPlanFormScreen> createState() => _WorkoutPlanFormScreenState();
}

class _WorkoutPlanFormScreenState extends State<WorkoutPlanFormScreen> {
  WorkoutPlanFormViewModel get _vm => widget.viewModel;

  late final _name = TextEditingController(text: _vm.name);
  final _minutes = <TextEditingController>[];
  final _minuteFocus = <FocusNode>[];
  final _changes = ListenableMemo();

  /// Lỗi chỉ hiện sau khi bấm Lưu.
  bool _tried = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final i in _vm.items) {
      _minutes.add(TextEditingController(text: i.minutesText));
      _minuteFocus.add(FocusNode());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final c in _minutes) {
      c.dispose();
    }
    for (final f in _minuteFocus) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _pickActivity() async {
    if (!_vm.canAddItem) return;
    final code = await context.pushOnce<String>(AppRoutes.workoutPlanPickActivity);
    if (code == null || !mounted) return;
    _vm.addItem(code);
    final focus = FocusNode();
    setState(() {
      _minutes.add(TextEditingController(text: _vm.items.last.minutesText));
      _minuteFocus.add(focus);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      focus.requestFocus();
      // Số gợi ý được bôi sẵn để gõ đè.
      final text = _minutes.last;
      text.selection = TextSelection(baseOffset: 0, extentOffset: text.text.length);
    });
  }

  void _removeItem(int index) {
    _vm.removeItem(index);
    setState(() {
      _minutes.removeAt(index).dispose();
      _minuteFocus.removeAt(index).dispose();
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _vm.timeOfDay ~/ 60, minute: _vm.timeOfDay % 60),
    );
    if (picked != null && mounted) _vm.setTimeOfDay(picked.hour * 60 + picked.minute);
  }

  Future<void> _pickStart() async {
    final today = DateTime.parse(dayKey(clock.now()));
    final picked = await pickDate(
      context,
      initial: DateTime.parse(_vm.startDay),
      first: today,
      last: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) _vm.setStartDay(dayKey(picked));
  }

  Future<void> _pickEnd() async {
    final today = DateTime.parse(dayKey(clock.now()));
    final from = DateTime.parse(_vm.firstEndDay);
    final first = from.isBefore(today) ? today : from;
    // Ngày đang chọn có thể sớm hơn ngày bắt đầu vừa đổi: bộ chọn ngày không nhận ngày mở ngoài khoảng.
    final current = _vm.endDay == null ? first : DateTime.parse(_vm.endDay!);
    final picked = await pickDate(
      context,
      initial: current.isBefore(first) ? first : current,
      first: first,
      last: DateTime(today.year + 3, today.month, today.day),
    );
    if (picked != null && mounted) _vm.setEndDay(dayKey(picked));
  }

  Future<void> _save() async {
    if (_submitting || _vm.save.running) return;
    setState(() => _tried = true);
    if (!_vm.canSave) {
      revealFirstError(context);
      return;
    }
    _submitting = true;
    try {
      await _vm.save.execute();
      if (!mounted) return;
      final result = _vm.save.result;
      _vm.save.clearResult();
      if (result is! Ok<WorkoutPlanChange?>) {
        await showSaveFailedDialog(context);
        return;
      }
      if (_vm.remind && _vm.inviteReminders) {
        await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      }
      if (!mounted) return;
      final change = result.value;
      if (change != null && change.effectiveFrom.compareTo(dayKey(clock.now())) > 0) {
        AppFeedback.showSnack(context, AppLocalizations.of(context).scheduleSavedFromTomorrow);
      }
      Navigator.of(context).pop(true);
    } finally {
      _submitting = false;
    }
  }

  Future<void> _delete() async {
    if (_submitting || _vm.editing == null) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.planDeleteTitle,
      message: l10n.planDeleteBody,
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    _submitting = true;
    try {
      await _vm.delete.execute();
      if (!mounted) return;
      final result = _vm.delete.result;
      _vm.delete.clearResult();
      switch (result) {
        case Ok(:final value):
          Navigator.of(context).pop(true);
          if (messenger != null) {
            AppFeedback.show(
              messenger,
              l10n.planDeleted,
              action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undoDelete(messenger, value))),
            );
          }
        case Err():
          await showSaveFailedDialog(context);
        case null:
          break;
      }
    } finally {
      _submitting = false;
    }
  }

  Future<void> _undoDelete(ScaffoldMessengerState messenger, WorkoutPlanDeletion deletion) async {
    final l10n = AppLocalizations.of(messenger.context);
    await _vm.undoDelete.execute(deletion);
    final failed = _vm.undoDelete.error;
    _vm.undoDelete.clearResult();
    if (failed) AppFeedback.show(messenger, l10n.saveFailedSnack);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm, _vm.save, _vm.delete]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      return FormDialog(
        title: _vm.isEdit ? l10n.planEditTitle : l10n.planAddTitle,
        onConfirm: () => unawaited(_save()),
        busy: _vm.save.running || _vm.delete.running,
        hasChanges: () => _vm.touched,
        body: _body(context, l10n),
      );
    },
  );

  Widget _body(BuildContext context, AppLocalizations l10n) {
    final vm = _vm;
    final tone = context.dsColors.series5;
    final now = clock.now();
    return FormScrollBody(
      children: [
        Gutter(
          child: TextField(
            controller: _name,
            maxLength: workoutPlanNameMax,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: l10n.planNameLabel, counterText: ''),
            onChanged: vm.setName,
          ),
        ),
        SectionHeader.aboveCard(l10n.planActivitiesHeader),
        Gutter(
          child: GroupCard(
            children: [
              for (var i = 0; i < vm.items.length; i++) _itemRow(context, l10n, i),
              if (vm.canAddItem)
                ListRow(
                  leading: IconBadge(AppDuotone.add, tone: tone),
                  title: l10n.planAddActivity,
                  trailing: const Chevron(),
                  onTap: () => unawaited(_pickActivity()),
                ),
            ],
          ),
        ),
        if (_tried && vm.noItems) Gutter(top: AppSpacing.xs, child: FieldErrorText(l10n.planNeedActivity)),
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(
            children: [
              RepeatSection(
                weekly: vm.weekly,
                weekdays: vm.weekdays,
                weekdaysMissing: _tried && vm.weekdaysMissing,
                onWeekly: vm.setWeekly,
                onToggleWeekday: vm.toggleWeekday,
              ),
              if (!vm.isEdit)
                ValueTile(
                  icon: AppDuotone.calendar,
                  tone: tone,
                  label: l10n.scheduleStart,
                  value: vm.startDay == dayKey(now)
                      ? l10n.scheduleStartToday
                      : dayWithWeekdayInline(l10n, vm.startDay, now),
                  onTap: () => unawaited(_pickStart()),
                ),
              ValueTile(
                icon: AppDuotone.endDate,
                tone: tone,
                label: l10n.scheduleEnd,
                value: vm.endDay == null ? l10n.scheduleEndNone : dayWithWeekdayInline(l10n, vm.endDay!, now),
                onTap: () => unawaited(_pickEnd()),
                errorText: vm.endBeforeStart
                    ? l10n.scheduleEndBeforeStart
                    : vm.noRunInRange
                    ? noRunInRangeText(l10n, vm.weekdays)
                    : null,
              ),
              if (vm.endDay != null) ClearEndDateRow(onPressed: () => vm.setEndDay(null)),
              ValueTile(
                icon: AppDuotone.time,
                tone: tone,
                label: l10n.planTime,
                value: formatMinutesHhMm(vm.timeOfDay),
                onTap: () => unawaited(_pickTime()),
              ),
              SwitchRow(
                leading: IconBadge(AppDuotone.reminder, tone: tone),
                title: l10n.planRemind,
                value: vm.remind,
                onChanged: vm.setRemind,
              ),
            ],
          ),
        ),
        if (vm.isEdit) DestructiveCard(label: l10n.planDelete, onPressed: () => unawaited(_delete())),
      ],
    );
  }

  Widget _itemRow(BuildContext context, AppLocalizations l10n, int index) {
    final item = _vm.items[index];
    final name = activityLabel(_vm.activityName(item.activityCode));
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, 0, AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(activityIcon(item.activityCode), tone: context.dsColors.series5),
          const SizedBox(width: AppSize.rowGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(name, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _minutes[index],
                  focusNode: _minuteFocus[index],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.planMinutesLabel,
                    suffixText: l10n.workoutMinutesSuffix,
                    errorText: _tried && _vm.minutesInvalid(index) ? l10n.planMinutesError : null,
                  ),
                  onChanged: (v) => _vm.setMinutes(index, v),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.planRemoveActivity(name),
            icon: const Icon(AppIcons.close),
            onPressed: () => _removeItem(index),
          ),
        ],
      ),
    );
  }
}
