/// Đặt lịch, Sửa lịch: hộp thoại toàn màn hình (K3); lịch vượt giới hạn thì bảng cảnh báo (K4) trước khi lưu.
library;

import '../../../domain/number_input.dart';

import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart' show dayKey, doseUnits, isIndefiniteResume;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/amount_field.dart';
import '../../common/common_widgets.dart';
import '../../common/dose_result.dart';
import '../../common/form_dialog.dart';
import '../../common/ul_warning_sheet.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../view_models/edit_schedule_view_model.dart';
import '../../core/repeat_section.dart';
import '../../common/schedule_pause_sheets.dart';

class EditScheduleScreen extends StatefulWidget {
  const EditScheduleScreen({super.key, required this.viewModel});

  final EditScheduleViewModel viewModel;

  @override
  State<EditScheduleScreen> createState() => _EditScheduleScreenState();
}

class _EditScheduleScreenState extends State<EditScheduleScreen> {
  /// Số khẩu phần điền sẵn: của lịch đang sửa, hoặc số viên mỗi lần của sản phẩm.
  late final double _openServings = _vm.existing?.servings ?? _vm.product.servingsPrefill;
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
    final v = parseNumberInput(_amountCtrl.text);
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
    if (_submitting || !_vm.canSave || _vm.loadFailed) return;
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

      // Chỉ mời bật nhắc giờ khi đặt lịch mới có nhắc, và chỉ một lần.
      final wantsReminder = !_vm.isEdit && (!_vm.anytime || _vm.remind);
      if (wantsReminder && _vm.inviteReminders) {
        await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      }
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      AppFeedback.showSnack(
        context,
        _vm.appliesFromTomorrow
            ? l10n.scheduleSavedFromTomorrow
            : wantsReminder && !_vm.notificationsEnabled
            ? l10n.scheduleSavedRemindersOff
            : l10n.scheduleSaved,
      );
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

  /// Lời nhắc dưới ô Thời gian biểu: cái đang chạy sẽ tắt, chưa cái nào chạy, hay chưa có thời gian biểu nào.
  String? _setHint(AppLocalizations l10n, EditScheduleViewModel vm) {
    if (vm.noSets) return l10n.setPickNoSetsHint;
    if (vm.replacedSet case final replaced?) return l10n.setNewReplaces(replaced.name);
    if (vm.runningSet == null) return l10n.setPickNoneRunningHint;
    return null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final settings = vm.dayTimes;
    // Ô lượng đang trống hay sai: chưa có lượng để xét, không tính thay bằng 1.
    final servings = _parsedServings;
    final notices = servings == null
        ? const <({GroupedScheduleNotice notice, bool suggestion})>[]
        : vm.notices(servings);
    final mealTimes = [
      if (settings.hasBreakfast) (settings.breakfast, l10n.meMealBreakfast(formatMinutesHhMm(settings.breakfast))),
      if (settings.hasLunch) (settings.lunch, l10n.meMealLunch(formatMinutesHhMm(settings.lunch))),
      if (settings.hasDinner) (settings.dinner, l10n.meMealDinner(formatMinutesHhMm(settings.dinner))),
    ];

    final tone = context.dsColors.series2;
    return FormDialog(
      title: vm.isEdit ? l10n.scheduleEditTitle : l10n.scheduleAddTitle,
      onConfirm: _save,
      confirmEnabled: vm.canSave && !vm.loadFailed,
      busy: _saving,
      hasChanges: () => vm.timeChosen || vm.touched || _amountCtrl.text != _initialAmount,
      body: vm.loadFailed
          ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
          : ListView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
              children: [
                ObjectHeader(vm.product.name),
                const SizedBox(height: AppSpacing.xs),
                // Lịch mới luôn đính vào một thời gian biểu và hiện rõ ở ô này (chủ dự án 07/12/2026): mặc định cái đang chạy; chọn
                // cái khác hay "Thời gian biểu mới" thì cái đó chạy và cái đang chạy tắt (đặc tả timetables, quyết định 8).
                if (vm.showsSetChoice) ...[
                  Gutter(
                    top: AppSpacing.md,
                    child: DsDropdown<int?>(
                      key: ValueKey('set-${vm.selectedSetId}'),
                      label: l10n.setPickLabel,
                      value: vm.selectedSetId,
                      onSelected: vm.chooseSet,
                      entries: [
                        (value: null, label: l10n.setPickNew),
                        for (final s in vm.choiceSets) (value: s.id, label: s.name),
                      ],
                    ),
                  ),
                  if (_setHint(l10n, vm) case final hint?)
                    Gutter(
                      top: AppSpacing.xs,
                      child: Text(hint, style: Theme.of(context).textTheme.bodySmall),
                    ),
                ],
                Gutter(
                  top: AppSpacing.md,
                  child: GroupCard(
                    children: [
                      RepeatSection(
                        weekly: vm.weekly,
                        weekdays: vm.weekdays,
                        weekdaysMissing: vm.weekdaysMissing,
                        onWeekly: vm.setWeekly,
                        onToggleWeekday: vm.toggleWeekday,
                      ),
                      if (!vm.isEdit)
                        ValueTile(
                          icon: AppDuotone.calendar,
                          tone: tone,
                          label: l10n.scheduleStart,
                          value: vm.startDay == dayKey(clock.now())
                              ? l10n.scheduleStartToday
                              : dayWithWeekdayInline(l10n, vm.startDay, clock.now()),
                          onTap: _pickStart,
                        ),
                      ValueTile(
                        icon: AppDuotone.endDate,
                        tone: tone,
                        label: l10n.scheduleEnd,
                        value: vm.endDay == null
                            ? l10n.scheduleEndNone
                            : dayWithWeekdayInline(l10n, vm.endDay!, clock.now()),
                        onTap: _pickEnd,
                        errorText: vm.endBeforeStart
                            ? l10n.scheduleEndBeforeStart
                            : vm.noRunInRange
                            ? noRunInRangeText(l10n, vm.weekdays)
                            : null,
                      ),
                      if (vm.endDay != null) ClearEndDateRow(onPressed: () => vm.setEndDay(null)),
                    ],
                  ),
                ),
                Gutter(
                  top: AppSpacing.md,
                  child: GroupCard(
                    children: [
                      CheckboxRow(title: l10n.scheduleAnytime, value: vm.anytime, onChanged: vm.setAnytime),
                      if (vm.anytime)
                        SwitchRow(
                          leading: IconBadge(AppDuotone.reminder, tone: tone),
                          title: l10n.scheduleRemind,
                          value: vm.remind,
                          onChanged: vm.setRemind,
                        ),
                      if (!vm.anytime || vm.remind)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ValueTile(
                              icon: AppDuotone.time,
                              tone: tone,
                              label: vm.anytime ? l10n.scheduleRemindTime : l10n.scheduleTime,
                              value: formatMinutesHhMm(vm.timeOfDay),
                              onTap: _pickTime,
                            ),
                            // Giờ các bữa: chọn nhanh, thẳng đầu chữ của dòng giờ.
                            if (mealTimes.isNotEmpty && !vm.anytime)
                              Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  GroupCard.iconRowTextInset,
                                  0,
                                  AppSpacing.md,
                                  AppSpacing.md,
                                ),
                                child: Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.sm,
                                  children: [
                                    for (final (minutes, label) in mealTimes)
                                      PillChip(
                                        label: label,
                                        selected: vm.timeOfDay == minutes,
                                        onSelected: (selected) {
                                          if (selected) vm.setTimeOfDay(minutes);
                                        },
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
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
                      result: doseResultText(l10n, NutrientUnits.of(context), vm.pack, vm.ingredients, servings),
                      errorText: _amountInvalid ? l10n.scheduleAmountError : null,
                    ),
                  ),
                ),
                for (final note in [
                  if (vm.duplicate case final d?)
                    l10n.slotDuplicate(
                      fmt(doseUnits(d.servings, vm.product.unitsPerServing)),
                      l10n.countUnit(vm.product.countUnit),
                      formatMinutesHhMm(d.timeOfDay),
                    ),
                  if (vm.pausedResumeDay case final day?)
                    isIndefiniteResume(day) ? l10n.slotPausedUnknown : l10n.slotPausedProduct(resumeDayText(l10n, day)),
                ])
                  Gutter(
                    top: AppSpacing.sm,
                    child: Text(
                      note,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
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
                if (vm.isEdit) DestructiveCard(label: l10n.scheduleDelete, onPressed: _delete),
              ],
            ),
    );
  }
}
