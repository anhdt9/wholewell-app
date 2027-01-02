/// Thêm giờ uống, Sửa giờ: hộp thoại toàn màn hình một giờ, tích nhiều sản phẩm, mỗi sản phẩm một lượng, lưu một lần
/// (đặc tả planner, đợt 1).
library;

import '../../../domain/number_input.dart';

import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart' show allWeekdays, doseUnits, isIndefiniteResume;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/amount_field.dart';
import '../../common/common_widgets.dart';
import '../../common/dose_result.dart';
import '../../common/form_dialog.dart';
import '../../common/schedule_pause_sheets.dart';
import '../../common/ul_warning_sheet.dart';
import '../../core/date_time_format.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../view_models/time_slot_view_model.dart';
import '../../core/repeat_section.dart';

class TimeSlotScreen extends StatefulWidget {
  const TimeSlotScreen({super.key, required this.viewModel});

  final TimeSlotViewModel viewModel;

  @override
  State<TimeSlotScreen> createState() => _TimeSlotScreenState();
}

class _TimeSlotScreenState extends State<TimeSlotScreen> {
  /// Ô lượng của từng dòng, tạo khi dòng được tích lần đầu; bỏ tích rồi tích lại giữ số đã gõ.
  final _amounts = <int, TextEditingController>{};
  final _initialAmounts = <int, String>{};
  final _rowKeys = <int, GlobalKey>{};
  bool _showErrors = false;
  bool _saving = false;

  /// Đang xử lý một lần bấm (kể cả lúc bảng cảnh báo mở): bấm thêm không làm gì.
  bool _submitting = false;

  TimeSlotViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    for (final c in _amounts.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _amount(int row) => _amounts[row] ??= () {
    final r = _vm.rows[row];
    final text = fmt(doseUnits(r.initialServings, r.product.unitsPerServing));
    _initialAmounts[row] = text;
    return TextEditingController(text: text);
  }();

  /// Chữ trong ô đổi: số khẩu phần theo đơn vị của sản phẩm; ô chưa đổi thì giữ đúng số đang lưu.
  void _onAmount(int row, String text) {
    final r = _vm.rows[row];
    if (text == _initialAmounts[row]) {
      _vm.setServings(row, r.initialServings);
      return;
    }
    final v = parseNumberInput(text);
    _vm.setServings(row, v == null || !v.isFinite || v <= 0 ? null : v / r.product.unitsPerServing);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _vm.timeOfDay ~/ 60, minute: _vm.timeOfDay % 60),
    );
    if (picked != null && mounted) _vm.setTimeOfDay(picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    if (_submitting || !_vm.canSave) return;
    final invalid = _vm.firstInvalidRow;
    if (invalid != null) {
      setState(() => _showErrors = true);
      final field = _rowKeys[invalid]?.currentContext;
      if (field != null) Scrollable.ensureVisible(field, alignment: 0.1, duration: Durations.medium2);
      return;
    }
    if (_vm.removesAll) return _remove();
    if (_vm.edits().isEmpty) {
      Navigator.of(context).pop(true);
      return;
    }
    _submitting = true;
    try {
      final l10n = AppLocalizations.of(context);
      final report = _vm.ulReport();
      if (report.isNotEmpty) {
        final keep = await showUlWarningSheet(
          context,
          flags: [for (final r in report) r.flag],
          flagDays: {for (final r in report) r.flag.nutrientId: r.weekdays},
          pack: _vm.pack,
          caution: _vm.caution,
          backLabel: l10n.scheduleEdit,
          confirmLabel: l10n.labelSaveAnyway,
          title: _vm.member == null ? null : l10n.householdUlTitle(_vm.member!.name),
        );
        if (!mounted || !keep) return;
      }
      await _run(_vm.save, l10n.slotSaved(formatMinutesHhMm(_vm.timeOfDay)), inviteReminders: true);
    } finally {
      _submitting = false;
    }
  }

  Future<void> _remove() async {
    if (_submitting) return;
    _submitting = true;
    try {
      final l10n = AppLocalizations.of(context);
      final time = formatMinutesHhMm(_vm.originalTime!);
      final ok = await showConfirmDialog(
        context,
        title: l10n.slotRemoveTitle(time),
        message: l10n.slotRemoveBody(_vm.existingCount),
        confirmLabel: l10n.slotRemoveAction,
        destructive: true,
      );
      if (!ok || !mounted) return;
      await _run(_vm.removeAll, l10n.slotRemoved(time));
    } finally {
      _submitting = false;
    }
  }

  /// Ghi bằng [command]; xong thì đóng màn và báo [done], hoặc số thay đổi chỉ áp dụng từ ngày mai.
  Future<void> _run(Command0<int> command, String done, {bool inviteReminders = false}) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await command.execute();
      if (!mounted) return;
      final result = command.result;
      if (result is! Ok<int>) {
        setState(() => _saving = false);
        await showSaveFailedDialog(context);
        return;
      }
      // Người nhà không có nhắc giờ.
      final wantsReminder = inviteReminders && !_vm.isEdit && _vm.member == null;
      if (wantsReminder && _vm.inviteReminders) {
        await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
      }
      if (!mounted) return;
      AppFeedback.showSnack(
        context,
        result.value > 0
            ? l10n.slotSavedLater(result.value)
            : wantsReminder && !_vm.notificationsEnabled
            ? l10n.slotSavedRemindersOff(formatMinutesHhMm(_vm.timeOfDay))
            : done,
      );
      Navigator.of(context).pop(true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final settings = vm.dayTimes;
    final original = vm.originalTime;
    final mealTimes = [
      if (settings.hasBreakfast) (settings.breakfast, l10n.meMealBreakfast(formatMinutesHhMm(settings.breakfast))),
      if (settings.hasLunch) (settings.lunch, l10n.meMealLunch(formatMinutesHhMm(settings.lunch))),
      if (settings.hasDinner) (settings.dinner, l10n.meMealDinner(formatMinutesHhMm(settings.dinner))),
    ];

    final member = vm.member;
    return FormDialog(
      title: member != null
          ? (original == null ? l10n.householdAddTimeFor(member.name) : l10n.householdEditTimeFor(member.name))
          : original == null
          ? l10n.slotAddTitle
          : vm.originalWeekdays == allWeekdays
          ? l10n.slotEditTitle(formatMinutesHhMm(original))
          : l10n.slotEditTitleWeekly(formatMinutesHhMm(original), weekdaysSummary(l10n, vm.originalWeekdays)),
      onConfirm: _save,
      confirmEnabled: vm.loaded && vm.canSave,
      busy: _saving,
      hasChanges: () => vm.loaded && vm.hasChanges,
      body: vm.loadFailed
          ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
          : !vm.loaded
          ? const DelayedProgress()
          // Dựng đủ mọi dòng để cuộn tới được ô lỗi ngoài màn.
          : SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Gutter(
                    child: GroupCard(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ValueTile(
                              icon: AppDuotone.time,
                              tone: context.dsColors.series2,
                              label: l10n.scheduleTime,
                              value: formatMinutesHhMm(vm.timeOfDay),
                              onTap: _pickTime,
                            ),
                            // Giờ các bữa: chọn nhanh, thẳng đầu chữ của dòng giờ.
                            if (mealTimes.isNotEmpty)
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
                        RepeatSection(
                          weekly: vm.weekly,
                          weekdays: vm.weekdays,
                          weekdaysMissing: vm.weekdaysMissing,
                          onWeekly: vm.setWeekly,
                          onToggleWeekday: vm.toggleWeekday,
                        ),
                      ],
                    ),
                  ),
                  if (vm.mergesIntoSlot)
                    Gutter(
                      top: AppSpacing.sm,
                      child: _Note(
                        vm.effectiveWeekdays == allWeekdays
                            ? l10n.slotMerge(formatMinutesHhMm(vm.timeOfDay))
                            : l10n.slotMergeWeekly(
                                formatMinutesHhMm(vm.timeOfDay),
                                weekdaysSummary(l10n, vm.effectiveWeekdays),
                              ),
                      ),
                    ),
                  SectionHeader.aboveCard(l10n.slotProducts),
                  Gutter(child: GroupCard(children: [for (var i = 0; i < vm.rows.length; i++) _row(l10n, i)])),
                  if (vm.endDatedProducts case final names when names.isNotEmpty)
                    Gutter(top: AppSpacing.sm, child: _Note(l10n.slotEndDatedNote(names.join(', ')))),
                  // Nút Lưu đang khóa: nói vì sao.
                  if (!vm.isEdit && !vm.weekdaysMissing && !vm.canSave)
                    Gutter(top: AppSpacing.sm, child: _Note(l10n.slotPickProductHint)),
                  for (final (:notice, :suggestion) in vm.notices())
                    Gutter(
                      top: AppSpacing.md,
                      child: ScheduleRuleNote(
                        message: suggestion ? l10n.scheduleSuggestion(notice.messageVi) : notice.messageVi,
                        detail: scheduleNoticeDetailText(l10n, vm.noticeDetail(notice), notice.timesOfDay),
                      ),
                    ),
                  if (vm.isEdit) DestructiveCard(label: l10n.slotRemove, onPressed: _remove),
                ],
              ),
            ),
    );
  }

  Widget _row(AppLocalizations l10n, int i) {
    final vm = _vm;
    final product = vm.rows[i].product;
    final ticked = vm.isTicked(i);
    final duplicate = vm.duplicateAt(i);
    final resumeDay = vm.pausedResumeDay(i);
    return Column(
      key: _rowKeys[i] ??= GlobalKey(),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxRow(title: product.name, value: ticked, onChanged: (v) => vm.setTicked(i, v)),
        if (ticked)
          Padding(
            padding: _detailPadding,
            child: TextField(
              key: ValueKey('slot-amount-$i'),
              controller: _amount(i),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (text) => _onAmount(i, text),
              decoration: amountDecoration(
                l10n,
                label: l10n.scheduleAmountLabel,
                product: product,
                result: doseResultText(l10n, NutrientUnits.of(context), vm.pack, vm.ingredientsOf(i), vm.servingsOf(i)),
                errorText: _showErrors && vm.servingsOf(i) == null ? l10n.scheduleAmountError : null,
              ),
            ),
          ),
        if (duplicate != null)
          Padding(
            padding: _detailPadding,
            child: _Note(
              l10n.slotDuplicate(
                fmt(doseUnits(duplicate.servings, product.unitsPerServing)),
                l10n.countUnit(product.countUnit),
                formatMinutesHhMm(duplicate.timeOfDay),
              ),
            ),
          ),
        if (resumeDay != null)
          Padding(
            padding: _detailPadding,
            child: _Note(
              isIndefiniteResume(resumeDay)
                  ? l10n.slotPausedUnknown
                  : l10n.slotPausedProduct(resumeDayText(l10n, resumeDay)),
            ),
          ),
      ],
    );
  }
}

/// Ô lượng và ghi chú của một sản phẩm: thẳng đầu chữ của dòng ô chọn phía trên.
const _detailPadding = EdgeInsetsDirectional.fromSTEB(GroupCard.iconRowTextInset, 0, AppSpacing.md, AppSpacing.md);

/// Dòng ghi chú dưới một ô: gộp giờ, uống hai lần, sản phẩm đang tạm dừng.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: context.noteText);
  }
}
