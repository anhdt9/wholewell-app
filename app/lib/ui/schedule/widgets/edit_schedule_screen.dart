/// Đặt lịch, Sửa lịch: hộp thoại toàn màn hình (K3); lịch vượt giới hạn thì bảng cảnh báo (K4) trước khi lưu.
library;

import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart' show dayKey, doseUnits;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/amount_field.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../common/ul_warning_sheet.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/edit_schedule_view_model.dart';

class EditScheduleScreen extends StatefulWidget {
  const EditScheduleScreen({super.key, required this.viewModel});

  final EditScheduleViewModel viewModel;

  @override
  State<EditScheduleScreen> createState() => _EditScheduleScreenState();
}

class _EditScheduleScreenState extends State<EditScheduleScreen> {
  /// Số khẩu phần điền sẵn: của lịch đang sửa, hoặc một khẩu phần.
  late final double _openServings = _vm.existing?.servings ?? 1.0;
  late final TextEditingController _amountCtrl = TextEditingController(
    text: fmt(doseUnits(_openServings, _vm.product.unitsPerServing)),
  );
  bool _amountInvalid = false;
  bool _saving = false;

  /// Đang xử lý một lần bấm (kể cả lúc bảng cảnh báo mở): bấm thêm không làm gì.
  bool _submitting = false;

  EditScheduleViewModel get _vm => widget.viewModel;

  /// Lượng lúc mở; đổi lượng hay tự chọn giờ thì hỏi "Bỏ thay đổi?" khi đóng (đặc tả audit-ux-2026-12, mục B).
  late final String _initialAmount;

  @override
  void initState() {
    super.initState();
    _initialAmount = _amountCtrl.text;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  /// Số khẩu phần ứng với lượng trong ô (theo đơn vị của sản phẩm); ô chưa đổi thì giữ đúng số đang lưu.
  double? get _parsedServings {
    if (_amountCtrl.text == _initialAmount) return _openServings;
    final v = double.tryParse(_amountCtrl.text.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v <= 0) return null;
    return v / _vm.product.unitsPerServing;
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
    final from = DateTime.parse(_vm.isEdit ? dayKey(clock.now()) : _vm.startDay);
    final picked = await pickDate(
      context,
      initial: _vm.endDay == null ? from : DateTime.parse(_vm.endDay!),
      first: from.isBefore(today) ? today : from,
      last: DateTime(today.year + 3, today.month, today.day),
    );
    if (picked != null && mounted) _vm.setEndDay(dayKey(picked));
  }

  Future<void> _save() async {
    if (_submitting || !_vm.canSave) return;
    final servings = _parsedServings;
    if (servings == null) {
      setState(() => _amountInvalid = true);
      return;
    }
    _submitting = true;
    try {
      final report = _vm.ulReport(servings);
      if (report.isNotEmpty) {
        final l10n = AppLocalizations.of(context);
        final keep = await showUlWarningSheet(
          context,
          flags: [for (final r in report) r.flag],
          flagDays: {for (final r in report) r.flag.nutrientId: r.weekdays},
          pack: _vm.pack,
          caution: _vm.caution,
          backLabel: l10n.scheduleEdit,
          confirmLabel: l10n.labelSaveAnyway,
        );
        if (!mounted || !keep) return;
      }

      setState(() => _saving = true);
      await _vm.save.execute(servings);
      if (!mounted) return;
      if (_vm.save.error) {
        setState(() => _saving = false);
        await showSaveFailedDialog(context);
        return;
      }

      if (!_vm.notificationsEnabled) {
        await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      }
      if (!mounted) return;
      if (_vm.appliesFromTomorrow) {
        AppFeedback.showSnack(context, AppLocalizations.of(context).scheduleSavedFromTomorrow);
      }
      Navigator.of(context).pop(true);
    } finally {
      _submitting = false;
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (_submitting) return;
    final ex = _vm.existing;
    if (ex == null) return;
    _submitting = true;
    try {
      final l10n = AppLocalizations.of(context);
      final ok = await showConfirmDialog(
        context,
        title: l10n.scheduleEndTitle(formatMinutesHhMm(ex.timeOfDay)),
        message: l10n.scheduleEndBody,
        confirmLabel: l10n.scheduleEndAction,
        destructive: true,
      );
      if (!ok || !mounted) return;
      setState(() => _saving = true);
      await _vm.end.execute();
      if (!mounted) return;
      if (_vm.end.error) {
        setState(() => _saving = false);
        await showSaveFailedDialog(context);
        return;
      }
      if (_vm.appliesFromTomorrow) AppFeedback.showSnack(context, l10n.scheduleEndsFromTomorrow);
      Navigator.of(context).pop(true);
    } finally {
      _submitting = false;
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final settings = vm.dayTimes;
    final notices = vm.notices(_parsedServings ?? 1.0);
    final mealTimes = [
      if (settings.hasBreakfast) (settings.breakfast, l10n.meMealBreakfast(formatMinutesHhMm(settings.breakfast))),
      if (settings.hasLunch) (settings.lunch, l10n.meMealLunch(formatMinutesHhMm(settings.lunch))),
      if (settings.hasDinner) (settings.dinner, l10n.meMealDinner(formatMinutesHhMm(settings.dinner))),
    ];

    return FormDialog(
      title: vm.isEdit ? l10n.scheduleEditTitle : l10n.scheduleAddTitle,
      onConfirm: _save,
      confirmEnabled: vm.canSave,
      busy: _saving,
      hasChanges: () => vm.timeChosen || vm.touched || _amountCtrl.text != _initialAmount,
      body: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
        children: [
          Gutter(child: Text(vm.product.name, style: Theme.of(context).textTheme.headlineSmall)),
          // Chỉ một thời gian biểu chạy: lịch mới vào cái đang chạy. Có thời gian biểu mà không cái nào chạy thì hỏi đặt
          // vào cái nào hoặc tạo mới (đặc tả timetables).
          if (vm.needsSetChoice) ...[
            Gutter(
              top: AppSpacing.md,
              child: DropdownMenu<int?>(
                expandedInsets: EdgeInsets.zero,
                label: Text(l10n.setPickLabel),
                initialSelection: vm.chosenSetId,
                onSelected: vm.chooseSet,
                dropdownMenuEntries: [
                  DropdownMenuEntry<int?>(value: null, label: l10n.setPickNew),
                  for (final s in vm.choiceSets) DropdownMenuEntry<int?>(value: s.id, label: s.name),
                ],
              ),
            ),
            Gutter(
              top: AppSpacing.xs,
              child: Text(l10n.setPickNoneRunningHint, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
          Gutter(
            top: AppSpacing.md,
            child: Text(l10n.scheduleRepeat, style: Theme.of(context).textTheme.titleSmall),
          ),
          Gutter(
            top: AppSpacing.xs,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(l10n.scheduleRepeatDaily)),
                ButtonSegment(value: true, label: Text(l10n.scheduleRepeatWeekly)),
              ],
              selected: {vm.weekly},
              onSelectionChanged: (s) => vm.setWeekly(s.first),
            ),
          ),
          if (vm.weekly) ...[
            Gutter(
              top: AppSpacing.sm,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      label: Text(weekdayShortLabel(l10n, i)),
                      selected: (vm.weekdays >> i) & 1 == 1,
                      onSelected: (_) => vm.toggleWeekday(i),
                    ),
                ],
              ),
            ),
            if (vm.weekdaysMissing)
              Gutter(
                top: AppSpacing.xs,
                child: Text(
                  l10n.scheduleWeekdaysNone,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
          if (!vm.isEdit)
            ValueTile(
              icon: Symbols.event,
              label: l10n.scheduleStart,
              value: vm.startDay == dayKey(clock.now())
                  ? l10n.scheduleStartToday
                  : dayWithWeekdayInline(l10n, vm.startDay, clock.now()),
              onTap: _pickStart,
            ),
          ValueTile(
            icon: Symbols.event_busy,
            label: l10n.scheduleEnd,
            value: vm.endDay == null ? l10n.scheduleEndNone : dayWithWeekdayInline(l10n, vm.endDay!, clock.now()),
            onTap: _pickEnd,
            errorText: vm.endBeforeStart ? l10n.scheduleEndBeforeStart : null,
          ),
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.scheduleAnytime),
            value: vm.anytime,
            onChanged: (v) => vm.setAnytime(v ?? false),
          ),
          if (vm.anytime) SwitchListTile(title: Text(l10n.scheduleRemind), value: vm.remind, onChanged: vm.setRemind),
          if (!vm.anytime || vm.remind) ...[
            ValueTile(
              icon: Symbols.schedule,
              label: vm.anytime ? l10n.scheduleRemindTime : l10n.scheduleTime,
              value: formatMinutesHhMm(vm.timeOfDay),
              onTap: _pickTime,
            ),
            if (mealTimes.isNotEmpty && !vm.anytime)
              Gutter(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final (minutes, label) in mealTimes)
                      FilterChip(
                        label: Text(label),
                        selected: vm.timeOfDay == minutes,
                        onSelected: (selected) {
                          if (selected) vm.setTimeOfDay(minutes);
                        },
                      ),
                  ],
                ),
              ),
          ],
          Gutter(
            top: AppSpacing.lg,
            child: TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _amountInvalid = false),
              decoration: amountDecoration(
                l10n,
                label: l10n.scheduleAmountLabel,
                product: vm.product,
                servings: _parsedServings,
                errorText: _amountInvalid ? l10n.scheduleAmountError : null,
              ),
            ),
          ),
          for (final (:notice, :suggestion) in notices)
            Gutter(
              top: AppSpacing.md,
              child: ScheduleRuleNote(
                message: suggestion ? l10n.scheduleSuggestion(notice.messageVi) : notice.messageVi,
                detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(notice), notice.timesOfDay),
              ),
            ),
          if (vm.isEdit)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: DestructiveTile(label: l10n.scheduleDelete, onPressed: _delete),
            ),
        ],
      ),
    );
  }
}
