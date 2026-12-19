/// Màn Lịch tập (đặc tả planner, đợt 4; thiết kế planner, "Đợt 4. Lịch tập"), route `/workout-plans`: buổi hôm nay,
/// buổi chưa đánh dấu của 7 ngày trước, các lịch, tổng theo lịch của tuần này; nút nổi "Thêm lịch tập".
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/activity_icon.dart';
import '../../core/date_time_format.dart';
import '../../core/listenable_memo.dart';
import '../../core/plan_log_sheet.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/workout_plans_view_model.dart';

/// Tên hiện của lịch: tên người dùng đặt, trống thì "Buổi tập".
String planTitle(AppLocalizations l10n, WorkoutPlan plan) => plan.name ?? l10n.planDefaultName;

class WorkoutPlansScreen extends StatefulWidget {
  const WorkoutPlansScreen({super.key, required this.viewModel});

  final WorkoutPlansViewModel viewModel;

  @override
  State<WorkoutPlansScreen> createState() => _WorkoutPlansScreenState();
}

class _WorkoutPlansScreenState extends State<WorkoutPlansScreen> {
  WorkoutPlansViewModel get _vm => widget.viewModel;

  final _fab = FabExtension();
  final _changes = ListenableMemo();
  late final AppLifecycleListener _lifecycle;

  /// Buổi đang ghi và nút vừa chạm: chỉ nút đó quay, các nút khác giữ nguyên; chạm thêm thì bỏ qua.
  WorkoutPlanSession? _busySession;
  Object? _busyAction;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _vm.tick);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _fab.dispose();
    super.dispose();
  }

  Future<void> _guard(PlanSession s, Object action, Future<void> Function() body) async {
    if (_busySession != null) return;
    setState(() {
      _busySession = s.ref;
      _busyAction = action;
    });
    try {
      await body();
    } finally {
      if (mounted) {
        setState(() {
          _busySession = null;
          _busyAction = null;
        });
      }
    }
  }

  /// Ghi bằng [command] rồi báo "Đã ghi buổi tập {giờ}" kèm Hoàn tác.
  Future<void> _logged<I>(Command1<List<int>?, I> command, I input, PlanSession s) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await command.execute(input);
    final result = command.result;
    command.clearResult();
    if (messenger == null) return;
    switch (result) {
      case Ok(:final value?):
        unawaited(HapticFeedback.selectionClick());
        AppFeedback.show(
          messenger,
          l10n.planLoggedSnack(formatMinutesHhMm(s.plan.timeOfDay)),
          action: SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(_undo(messenger, value))),
        );
      case Err():
        AppFeedback.show(messenger, l10n.saveFailedSnack);
      case Ok() || null:
        break;
    }
  }

  Future<void> _undo(ScaffoldMessengerState messenger, List<int> ids) async {
    final l10n = AppLocalizations.of(messenger.context);
    if (await _vm.undoTake(ids) is Err) AppFeedback.show(messenger, l10n.saveFailedSnack);
  }

  Future<void> _take(PlanSession s) => _guard(s, #take, () => _logged(_vm.take, s, s));

  Future<void> _logDifferent(PlanSession s) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showPlanLogSheet(
      context,
      plan: s.plan,
      day: s.day,
      title: planTitle(l10n, s.plan),
      // Giờ lúc mở bảng, không phải lúc mở màn (thử trên S24 16/12/2026).
      initialAt: s.day == _vm.today ? planLogTime(s, clock.now()) : s.scheduledAt,
      activityName: _vm.activityName,
    );
    if (choice == null || !mounted) return;
    await _guard(
      s,
      #take,
      () => _logged<PlanSessionLog>(_vm.logDifferent, (session: s, items: choice.items, at: choice.at), s),
    );
  }

  Future<void> _mark(Command1<void, PlanSession> command, PlanSession s, Object action) => _guard(s, action, () async {
    final l10n = AppLocalizations.of(context);
    await command.execute(s);
    if (!mounted) return;
    final failed = command.error;
    command.clearResult();
    if (failed) AppFeedback.showSnack(context, l10n.saveFailedSnack);
  });

  Future<void> _add() async {
    await context.pushOnce<bool>(AppRoutes.workoutPlanAdd);
  }

  Future<void> _edit(WorkoutPlan p) async {
    await context.pushOnce<bool>(AppRoutes.workoutPlanEdit, extra: p);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes([_vm, _vm.take, _vm.logDifferent, _vm.skip, _vm.clearSkip]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final Widget body;
    final ready = vm.loaded && !vm.failed;
    if (vm.failed) {
      body = ErrorState(message: l10n.planLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    } else if (!vm.loaded) {
      body = const DelayedProgress();
    } else if (vm.plans.isEmpty && vm.todaySessions.isEmpty && vm.unmarked.isEmpty) {
      body = EmptyState(
        icon: AppDuotone.workout,
        tone: context.dsColors.series5,
        message: l10n.planEmpty,
        actionLabel: l10n.planAddTitle,
        onAction: () => unawaited(_add()),
      );
    } else {
      body = _list(context, l10n);
    }
    return AmbientScaffold(
      fadeOnScroll: true,
      glowVisible: ready,
      glowColor: context.dsColors.series5.color,
      glowOpacity: 0.8,
      appBar: DsAppBar(title: Text(l10n.planListTitle), transparentWhenAtTop: true),
      body: body,
      floatingActionButton: ready && (vm.plans.isNotEmpty || vm.unmarked.isNotEmpty || vm.todaySessions.isNotEmpty)
          ? ExtendedFab(
              extension: _fab,
              icon: AppIcons.add,
              label: l10n.planAddTitle,
              onPressed: () => unawaited(_add()),
            )
          : null,
    );
  }

  Widget _list(BuildContext context, AppLocalizations l10n) {
    final vm = _vm;
    final today = vm.todaySessions;
    final unmarked = vm.unmarked;
    final plans = vm.plans;
    return NotificationListener<ScrollNotification>(
      onNotification: _fab.handle,
      child: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.fabClearance).withSystemBottom(context),
        children: [
          if (vm.remindersOff)
            Gutter(
              bottom: AppSpacing.sm,
              child: NoticeCard(
                tone: NoticeTone.warning,
                message: l10n.planRemindersOff,
                actions: [
                  OutlinedButton(
                    onPressed: () => context.pushOnce<void>(AppRoutes.reminders),
                    child: Text(l10n.planRemindersTurnOn),
                  ),
                ],
              ),
            ),
          SectionHeader.aboveCard(l10n.planGroupToday, top: AppSpacing.sm),
          if (today.isEmpty)
            SectionNote(l10n.planTodayNone)
          else
            for (final s in today) Gutter(bottom: AppSpacing.sm, child: _sessionCard(context, l10n, s, today: true)),
          if (unmarked.isNotEmpty) ...[
            SectionHeader.aboveCard(l10n.planGroupUnmarked),
            for (final s in unmarked)
              Gutter(bottom: AppSpacing.sm, child: _sessionCard(context, l10n, s, today: false)),
          ],
          if (plans.isNotEmpty) ...[
            SectionHeader.aboveCard(l10n.planGroupPlans),
            Gutter(child: GroupCard(children: [for (final p in plans) _planRow(context, l10n, p)])),
          ],
          ..._week(context, l10n),
        ],
      ),
    );
  }

  /// Thẻ một buổi: giờ, tên; các hoạt động (hôm nay) hay số hoạt động và tổng phút (ngày trước); nút theo trạng thái.
  Widget _sessionCard(BuildContext context, AppLocalizations l10n, PlanSession s, {required bool today}) {
    final vm = _vm;
    final plan = s.plan;
    final time = formatMinutesHhMm(plan.timeOfDay);
    final title = today
        ? l10n.planSessionHeader(time, planTitle(l10n, plan))
        : l10n.planSessionHeaderDay(dayWithWeekdayTitle(l10n, s.day, vm.now), time, planTitle(l10n, plan));
    final busy = _busySession == s.ref;
    Widget button(String label, Object action, VoidCallback onPressed, {bool main = false}) {
      final child = BusyLabel(label, busy: busy && _busyAction == action);
      return main
          ? FilledButton.tonal(onPressed: onPressed, child: child)
          : OutlinedButton(onPressed: onPressed, child: child);
    }

    final lines = <String>[
      if (s.status == PlanSessionStatus.done)
        l10n.planDoneLine(
          formatMinutesHhMm(s.doneAt!.hour * 60 + s.doneAt!.minute),
          s.logged.length,
          fmt(s.loggedMinutes),
        )
      else if (s.status == PlanSessionStatus.skipped)
        l10n.planSkippedLine
      else if (today)
        for (final i in plan.items) l10n.planItemLine(activityLabel(vm.activityName(i.activityCode)), i.minutes)
      else
        l10n.planCountLine(plan.items.length, plan.totalMinutes),
    ];
    final early = today && isWorkoutSessionEarly(s, vm.now);
    final actions = switch (s.status) {
      PlanSessionStatus.pending => [
        if (early)
          button(l10n.planEarlyAction, #take, () => unawaited(_take(s)), main: false)
        else
          button(l10n.planDoneAction, #take, () => unawaited(_take(s)), main: true),
      ],
      PlanSessionStatus.skipped => [
        button(l10n.planUnskipAction, #unskip, () => unawaited(_mark(vm.clearSkip, s, #unskip))),
      ],
      PlanSessionStatus.done => const <Widget>[],
    };
    return GroupCard(
      children: [
        ListRow(
          leading: IconBadge(AppDuotone.workout, tone: context.dsColors.series5),
          title: title,
          subtitleWidget: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in lines) Text(line),
              if (actions.isNotEmpty) RowActions(children: actions),
            ],
          ),
          trailingOverhang: s.status == PlanSessionStatus.pending ? AppSize.iconButtonInset : 0,
          trailing: s.status == PlanSessionStatus.pending
              ? RowMenuButton(
                  tooltip: l10n.planSessionMenu(time),
                  items: [
                    RowMenuItem(label: l10n.planLogDifferent, onPressed: () => unawaited(_logDifferent(s))),
                    RowMenuItem(label: l10n.planSkipAction, onPressed: () => unawaited(_mark(vm.skip, s, #skip))),
                  ],
                )
              : s.status == PlanSessionStatus.done
              ? const Chevron()
              : null,
          onTap: s.status == PlanSessionStatus.done ? () => unawaited(_openLogged(s)) : null,
        ),
      ],
    );
  }

  /// Buổi đã tập: một buổi tập thì mở Sửa buổi tập; nhiều thì chọn trong bảng.
  Future<void> _openLogged(PlanSession s) async {
    if (s.logged.length == 1) {
      await context.pushOnce<void>(AppRoutes.logWorkout, extra: s.logged.single);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final picked = await showDsBottomSheet<WorkoutRecord>(
      context: context,
      header: (_) => SheetTitle(l10n.planSessionHeader(formatMinutesHhMm(s.plan.timeOfDay), planTitle(l10n, s.plan))),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in s.logged)
            ListRow(
              leading: IconBadge(activityIcon(w.workout.activityCode), tone: ctx.dsColors.series5),
              title: l10n.planItemLine(
                activityLabel(_vm.activityName(w.workout.activityCode)),
                w.workout.minutes.round(),
              ),
              trailing: const Chevron(),
              onTap: () => Navigator.of(ctx).pop(w),
            ),
        ],
      ),
    );
    if (picked != null && mounted) await context.pushOnce<void>(AppRoutes.logWorkout, extra: picked);
  }

  Widget _planRow(BuildContext context, AppLocalizations l10n, WorkoutPlan p) {
    final repeat = p.oneOff ? l10n.scheduleOnlyToday : weekdaysSummary(l10n, p.weekdays);
    final until = !p.oneOff && p.validTo != null
        ? l10n.scheduleUntil(fmtDayMonth(shiftDay(p.validTo!, -1), _vm.now))
        : null;
    return ListRow(
      title: planTitle(l10n, p),
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: Text(l10n.planRowSchedule(repeat, formatMinutesHhMm(p.timeOfDay)))),
              if (p.remind) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(AppIcons.reminder, size: AppSize.chevron, semanticLabel: l10n.planRemindOn),
              ],
            ],
          ),
          Text(l10n.planCountLine(p.items.length, p.totalMinutes)),
          if (until != null) Text(until),
        ],
      ),
      trailing: const Chevron(),
      onTap: () => unawaited(_edit(p)),
    );
  }

  /// Tổng theo lịch của tuần này: chỉ để biết, không thanh, không màu.
  List<Widget> _week(BuildContext context, AppLocalizations l10n) {
    final w = _vm.week;
    final s = w.summary;
    return [
      SectionHeader.aboveCard(l10n.planGroupWeek),
      Gutter(
        child: Text(
          l10n.planWeekTotals(s.moderateEquivalentMinutes.round(), s.strengthDays),
          style: tabularNumberStyle(Theme.of(context).textTheme.bodyLarge),
        ),
      ),
      if (w.unknown > 0) Gutter(top: AppSpacing.xs, child: Text(l10n.planWeekUnknown(w.unknown))),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: SectionNote(
          l10n.planWeekNote(
            s.weeklyModerateMinRange.min.round(),
            s.weeklyModerateMinRange.max.round(),
            s.strengthDaysTarget,
          ),
        ),
      ),
    ];
  }
}
