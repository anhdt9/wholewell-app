/// Màn Thời gian biểu uống nước (đặc tả water-schedule, thiết kế water-schedule), route `/water-schedule`: dòng đầu với
/// công tắc và ⋮, hai mục "Hôm nay" (đánh dấu từng giờ) và "Các giờ" (sửa giờ); chưa có thì mời Tạo nhanh.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:go_router/go_router.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entry_time.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/dose_time_slot.dart';
import '../../core/listenable_memo.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/water_schedule_view_model.dart';

class WaterScheduleScreen extends StatefulWidget {
  const WaterScheduleScreen({super.key, required this.viewModel});

  final WaterScheduleViewModel viewModel;

  @override
  State<WaterScheduleScreen> createState() => _WaterScheduleScreenState();
}

class _WaterScheduleScreenState extends State<WaterScheduleScreen> {
  WaterScheduleViewModel get _vm => widget.viewModel;

  /// Mục đang chọn: "Hôm nay" (false) hay "Các giờ" (true).
  bool _slotsTab = false;

  /// Giờ đang ghi và nút vừa chạm: chỉ nút đó có vòng quay, các nút khác không mờ (chủ dự án báo nháy 10/12/2026).
  int? _busySlot;
  Object? _busyAction;

  Timer? _tick;
  final _changes = ListenableMemo();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_armTick);
    _armTick();
    // Quay lại từ cài đặt máy (cho phép báo thức đúng giờ) thì đọc lại quyền; máy ngủ lâu thì đọc lại giờ.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _vm.tick();
        unawaited(_vm.refreshPermissions());
      },
    );
  }

  @override
  void didUpdateWidget(WaterScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) {
      oldWidget.viewModel.removeListener(_armTick);
      _vm.addListener(_armTick);
      _armTick();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tick?.cancel();
    _vm.removeListener(_armTick);
    super.dispose();
  }

  /// Hẹn đọc lại giờ máy ở mốc đổi pha kế tiếp (1 giờ trước, đúng giờ, 2 giờ sau, nửa đêm) để nút tự đổi.
  void _armTick() {
    _tick?.cancel();
    final wait = _vm.nextPhaseChange.difference(clock.now());
    _tick = Timer(wait.isNegative ? Duration.zero : wait + const Duration(milliseconds: 50), () {
      if (mounted) _vm.tick();
    });
  }

  bool get _busy => _busySlot != null;

  Future<void> _guard(int slotId, Object action, Future<void> Function() body) async {
    if (_busy) return;
    setState(() {
      _busySlot = slotId;
      _busyAction = action;
    });
    try {
      await body();
    } finally {
      if (mounted) {
        setState(() {
          _busySlot = null;
          _busyAction = null;
        });
      }
    }
  }

  // ------------------------------------------------------------------ đánh dấu

  /// Ghi lượng của giờ lúc [at]; báo lượng vừa thêm và tổng của hôm nay, kèm Hoàn tác.
  Future<void> _take(WaterSlot slot, DateTime at) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final before = _vm.waterTotalMl;
    await _vm.take.execute((slot: slot, at: at));
    final result = _vm.take.result;
    _vm.take.clearResult();
    if (messenger == null) return;
    switch (result) {
      case Ok(:final value):
        if (value == null) return;
        unawaited(HapticFeedback.selectionClick());
        AppFeedback.show(
          messenger,
          l10n.waterQuickAddedSnack(fmtWaterMl(value.ml), fmtWaterMl(before + value.ml)),
          action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undoTake(messenger, value))),
        );
      case Err():
        AppFeedback.show(messenger, l10n.saveFailedSnack);
      case null:
        break;
    }
  }

  Future<void> _undoTake(ScaffoldMessengerState messenger, WaterRecord record) async {
    final l10n = AppLocalizations.of(messenger.context);
    if (await _vm.undoTake(record) is Err) AppFeedback.show(messenger, l10n.saveFailedSnack);
  }

  /// "Đánh dấu" (quá 2 giờ): hỏi giờ đã uống, sẵn giờ hẹn; không nhận giờ chưa tới.
  Future<void> _markOverdue(WaterSlot slot) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: slot.timeOfDay ~/ 60, minute: slot.timeOfDay % 60),
    );
    if (picked == null || !mounted) return;
    final now = clock.now();
    final at = DateTime(now.year, now.month, now.day, picked.hour, picked.minute);
    if (isFutureEntryTime(at, now: now)) {
      AppFeedback.showSnack(context, AppLocalizations.of(context).entryTimeNotYet);
      return;
    }
    await _take(slot, at);
  }

  Future<void> _mark(Command1<void, int> command, int slotId) async {
    final l10n = AppLocalizations.of(context);
    await command.execute(slotId);
    if (!mounted) return;
    final failed = command.error;
    command.clearResult();
    if (failed) AppFeedback.showSnack(context, l10n.saveFailedSnack);
  }

  // ------------------------------------------------------------------ thời gian biểu

  /// Bật hay tắt; bật mà nhắc giờ chưa bật thì mời bật như khi đặt lịch uống bổ sung.
  Future<void> _toggle(bool on) async {
    final vm = _vm;
    if (vm.setEnabled.running) return;
    final l10n = AppLocalizations.of(context);
    final first = vm.firstRemainingToday;
    await vm.setEnabled.execute(on);
    if (!mounted) return;
    final failed = vm.setEnabled.error;
    vm.setEnabled.clearResult();
    if (failed) {
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
      return;
    }
    AppFeedback.showSnack(
      context,
      !on
          ? l10n.waterScheduleOffSnack
          : first == null
          ? l10n.waterScheduleOnTomorrow
          : l10n.waterScheduleOnFrom(formatMinutesHhMm(first)),
    );
    if (on) await _inviteReminders();
  }

  Future<void> _inviteReminders() async {
    if (!_vm.inviteReminders || !mounted) return;
    await GoRouter.maybeOf(context)?.push<bool>(AppRoutes.remindersFirstSetup);
  }

  /// Tạo nhanh hay tạo lại nhanh; màn tạo báo kết quả, màn này mời bật nhắc giờ nếu cần.
  Future<void> _quickCreate({bool replace = false}) async {
    final done = await context.pushOnce<bool>(
      replace ? AppRoutes.waterScheduleRecreate : AppRoutes.waterScheduleCreate,
    );
    if (!(done ?? false) || !mounted) return;
    setState(() => _slotsTab = false);
    await _inviteReminders();
  }

  Future<void> _addSlot() async {
    final firstSlot = _vm.schedule == null;
    final done = await context.pushOnce<bool>(AppRoutes.waterSlot);
    if ((done ?? false) && firstSlot) await _inviteReminders();
  }

  Future<void> _editSlot(WaterSlot slot) => context.pushOnce<bool>(AppRoutes.waterSlot, extra: slot);

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.waterDeleteTitle,
      message: l10n.waterDeleteBody,
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _vm.delete.execute();
    final result = _vm.delete.result;
    _vm.delete.clearResult();
    if (messenger == null) return;
    switch (result) {
      case Ok(:final value?):
        AppFeedback.show(
          messenger,
          l10n.waterDeletedSnack,
          action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undoDelete(messenger, value))),
        );
      case Err():
        AppFeedback.show(messenger, l10n.saveFailedSnack);
      case Ok() || null:
        break;
    }
  }

  Future<void> _undoDelete(ScaffoldMessengerState messenger, WaterScheduleDeletion deletion) async {
    final l10n = AppLocalizations.of(messenger.context);
    await _vm.undoDelete.execute(deletion);
    final failed = _vm.undoDelete.error;
    _vm.undoDelete.clearResult();
    if (failed) AppFeedback.show(messenger, l10n.saveFailedSnack);
  }

  // ------------------------------------------------------------------ dựng màn

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.setEnabled]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final schedule = vm.schedule;
    final Widget body;
    if (vm.failed) {
      body = ErrorState(message: l10n.waterScheduleLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    } else if (!vm.loaded) {
      body = const DelayedProgress();
    } else if (schedule == null) {
      body = EmptyState(
        icon: AppDuotone.water,
        tone: context.dsColors.series4,
        message: l10n.waterScheduleEmpty,
        actionLabel: l10n.waterScheduleQuickCreate,
        onAction: () => unawaited(_quickCreate()),
        secondaryLabel: l10n.waterScheduleAddEach,
        onSecondary: () => unawaited(_addSlot()),
      );
    } else {
      body = _list(context, l10n, schedule);
    }
    return AmbientScaffold(
      fadeOnScroll: true,
      glowVisible: vm.loaded && !vm.failed,
      glowColor: context.dsColors.series4.color,
      glowOpacity: 0.8,
      appBar: DsAppBar(title: Text(l10n.waterScheduleTitle), transparentWhenAtTop: true),
      body: body,
    );
  }

  Widget _list(BuildContext context, AppLocalizations l10n, WaterSchedule schedule) {
    final vm = _vm;
    final enabled = vm.enabled;
    final reference = vm.referenceLiters;
    final today = enabled && !_slotsTab;
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
      children: [
        if (vm.caution)
          Gutter(
            bottom: AppSpacing.md,
            child: SafetyNote(message: l10n.cautionBanner),
          ),
        Gutter(child: GroupCard(children: [_head(context, l10n, schedule, enabled)])),
        if (enabled && !vm.remindersOn)
          Gutter(
            top: AppSpacing.md,
            child: NoticeCard(
              tone: NoticeTone.warning,
              message: l10n.waterScheduleRemindersOff,
              actions: [
                OutlinedButton(
                  onPressed: () => context.pushOnce<void>(AppRoutes.reminders),
                  child: Text(l10n.remindersEnable),
                ),
              ],
            ),
          ),
        if (vm.notificationsBlocked)
          Gutter(
            top: AppSpacing.md,
            child: NoticeCard(
              tone: NoticeTone.warning,
              message: l10n.remindersNoPermission,
              actions: [
                OutlinedButton(
                  onPressed: () => unawaited(vm.openSystemSettings()),
                  child: Text(l10n.openSettingsAction),
                ),
              ],
            ),
          ),
        if (vm.needsExactAlarms)
          Gutter(
            top: AppSpacing.md,
            child: NoticeCard(
              tone: NoticeTone.warning,
              message: l10n.remindersInexact,
              actions: [
                OutlinedButton(
                  onPressed: () => unawaited(vm.openExactAlarmSettings()),
                  child: Text(l10n.remindersAllowExact),
                ),
              ],
            ),
          ),
        if (enabled)
          Gutter(
            top: AppSpacing.md,
            bottom: AppSpacing.md,
            child: PillSegmented<bool>(
              segments: [
                PillSegment(value: false, label: l10n.waterScheduleTabToday),
                PillSegment(value: true, label: l10n.waterScheduleTabSlots),
              ],
              selected: _slotsTab,
              onChanged: (v) => setState(() => _slotsTab = v),
            ),
          )
        else
          const SizedBox(height: AppSpacing.md),
        if (today) ..._todaySection(context, l10n, schedule) else ..._slotsSection(context, l10n, schedule),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: SectionNote(reference == null ? l10n.waterScheduleOwnAmounts : l10n.waterScheduleNote(fmt(reference))),
        ),
      ],
    );
  }

  /// Dòng đầu như dòng thời gian biểu ở tab Bổ sung: tổng số giờ và lượng, công tắc, ⋮.
  Widget _head(BuildContext context, AppLocalizations l10n, WaterSchedule schedule, bool enabled) => ListRow(
    leading: IconBadge(AppDuotone.water, tone: enabled ? context.dsColors.series4 : null),
    title: l10n.waterScheduleSummary(schedule.slots.length, fmtWaterMl(schedule.totalMl)),
    subtitle: !enabled
        ? l10n.waterScheduleOffHint
        : _vm.remindersOn && !_vm.notificationsBlocked
        ? l10n.waterScheduleOnHint
        : l10n.waterScheduleNoNotices,
    trailingOverhang: AppSize.iconButtonInset,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: l10n.waterScheduleToggleSemantics,
          child: DsSwitch(value: enabled, onChanged: (v) => unawaited(_toggle(v))),
        ),
        RowMenuButton(
          tooltip: l10n.waterScheduleMenuTooltip,
          items: [
            RowMenuItem(label: l10n.waterScheduleRecreate, onPressed: () => unawaited(_quickCreate(replace: true))),
            RowMenuItem(label: l10n.waterScheduleDelete, destructive: true, onPressed: () => unawaited(_delete())),
          ],
        ),
      ],
    ),
  );

  /// Mục "Hôm nay": dòng thời gian của các giờ hôm nay, nút theo pha (bảng Đánh dấu của đặc tả).
  List<Widget> _todaySection(BuildContext context, AppLocalizations l10n, WaterSchedule schedule) {
    final states = _vm.todaySlots;
    // Đã uống thật hôm nay, tách khỏi tổng của thời gian biểu ở dòng đầu.
    final drunk = SectionHeader.aboveCard(l10n.waterDrunkToday(fmtWaterMl(_vm.waterTotalMl)), top: 0);
    final others = _vm.unscheduledWaters;
    final otherSection = [
      if (others.isNotEmpty) ...[
        SectionHeader.aboveCard(l10n.waterUnscheduledHeader),
        Gutter(
          child: GroupCard(
            dividerInset: GroupCard.textRowTextInset,
            children: [
              for (final w in others)
                ListRow(
                  title: l10n.todayWaterTotal(fmtWaterMl(w.ml)),
                  subtitle: l10n.doseTakenAt(formatMinutesHhMm(w.at.hour * 60 + w.at.minute)),
                  trailing: const Chevron(),
                  onTap: () => context.pushOnce<void>(AppRoutes.logWater, extra: w),
                ),
            ],
          ),
        ),
      ],
    ];
    if (states.isEmpty) {
      return [drunk, SectionNote(l10n.waterScheduleNoneToday(schedule.slots.length)), ...otherSection];
    }
    return [
      drunk,
      Gutter(
        child: GroupCard(
          children: [
            Column(
              children: [
                for (var i = 0; i < states.length; i++)
                  DoseTimeSlot(
                    key: ValueKey(states[i].slot.id),
                    time: states[i].slot.timeOfDay,
                    status: _status(states[i].phase),
                    lineAbove: i > 0,
                    lineBelow: i < states.length - 1,
                    children: [_slotRow(context, l10n, states[i])],
                  ),
              ],
            ),
          ],
        ),
      ),
      ...otherSection,
    ];
  }

  static DoseSlotStatus _status(ScheduleWindowPhase phase) => switch (phase) {
    ScheduleWindowPhase.taken => DoseSlotStatus.taken,
    ScheduleWindowPhase.skipped => DoseSlotStatus.settled,
    ScheduleWindowPhase.inWindow || ScheduleWindowPhase.overdue => DoseSlotStatus.due,
    ScheduleWindowPhase.early => DoseSlotStatus.upcoming,
  };

  Widget _slotRow(BuildContext context, AppLocalizations l10n, WaterSlotState state) {
    final slot = state.slot;
    final title = l10n.todayWaterTotal(fmtWaterMl(slot.ml));
    if (state.phase == ScheduleWindowPhase.taken) {
      final record = _vm.recordOf(state.mark?.waterEntryId);
      return ListRow(
        title: title,
        subtitle: record == null
            ? l10n.doseTaken
            : l10n.doseTakenAt(formatMinutesHhMm(record.at.hour * 60 + record.at.minute)),
        trailing: record == null ? null : const Chevron(),
        onTap: record == null ? null : () => context.pushOnce<void>(AppRoutes.logWater, extra: record),
      );
    }
    Widget button(String label, Object action, VoidCallback onPressed, {bool main = false}) {
      final busy = _busySlot == slot.id && _busyAction == action;
      // Nhãn đọc kèm lượng nước và giờ để biết nút thuộc giờ nào (đặc tả ui-fixes-batch-3, mục C).
      final child = BusyLabel(
        label,
        busy: busy,
        semanticsLabel: l10n.rowActionSemantics(label, title, formatMinutesHhMm(slot.timeOfDay)),
      );
      // Không nút nào mờ đi khi một nút đang ghi; chạm thêm thì bỏ qua (`_guard`).
      return main
          ? FilledButton.tonal(onPressed: onPressed, child: child)
          : OutlinedButton(onPressed: onPressed, child: child);
    }

    final skip = button(l10n.doseSkip, #skip, () => unawaited(_guard(slot.id, #skip, () => _mark(_vm.skip, slot.id))));
    // "Đã uống", "Uống sớm?" ghi giờ lúc bấm (`clock.now()`), không phải lúc mở màn.
    final (String? status, List<Widget> actions) = switch (state.phase) {
      ScheduleWindowPhase.skipped => (
        l10n.doseSkipped,
        [
          button(
            l10n.doseUnskip,
            #unskip,
            () => unawaited(_guard(slot.id, #unskip, () => _mark(_vm.clearSkip, slot.id))),
          ),
        ],
      ),
      ScheduleWindowPhase.overdue => (
        l10n.doseNotMarked,
        [
          button(l10n.doseMark, #take, () => unawaited(_guard(slot.id, #take, () => _markOverdue(slot))), main: true),
          skip,
        ],
      ),
      ScheduleWindowPhase.inWindow => (
        null,
        [
          button(
            l10n.doseTaken,
            #take,
            () => unawaited(_guard(slot.id, #take, () => _take(slot, clock.now()))),
            main: true,
          ),
          skip,
        ],
      ),
      ScheduleWindowPhase.early || ScheduleWindowPhase.taken => (
        null,
        [
          if (state.offersEarly)
            button(l10n.doseEarly, #take, () => unawaited(_guard(slot.id, #take, () => _take(slot, clock.now())))),
          skip,
        ],
      ),
    };
    return ListRow(
      title: title,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (status != null) Text(status),
          RowActions(children: actions),
        ],
      ),
    );
  }

  /// Mục "Các giờ" (và lúc đang tắt): mỗi giờ một dòng, chạm mở Sửa giờ; dòng Thêm giờ ở thẻ riêng.
  List<Widget> _slotsSection(BuildContext context, AppLocalizations l10n, WaterSchedule schedule) => [
    if (schedule.slots.isNotEmpty)
      Gutter(
        child: GroupCard(
          dividerInset: GroupCard.textRowTextInset,
          children: [
            for (final s in schedule.slots)
              ListRow(
                title: formatMinutesHhMm(s.timeOfDay),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.todayWaterTotal(fmtWaterMl(s.ml))),
                    const SizedBox(width: AppSpacing.sm),
                    const Chevron(),
                  ],
                ),
                onTap: () => unawaited(_editSlot(s)),
              ),
          ],
        ),
      ),
    if (schedule.slots.length < maxWaterSlots)
      Gutter(
        top: AppSpacing.md,
        child: GroupCard(
          children: [
            ListRow(
              leading: IconBadge(AppDuotone.add, tone: context.dsColors.series4),
              title: l10n.waterScheduleAddSlot,
              trailing: const Chevron(),
              onTap: () => unawaited(_addSlot()),
            ),
          ],
        ),
      )
    else
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: SectionNote(l10n.waterScheduleMaxSlots),
      ),
  ];
}
