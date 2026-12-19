/// Thẻ "Buổi tập theo lịch" ở Hôm nay (thiết kế planner, "Đợt 4. Lịch tập"): buổi chưa đánh dấu sớm nhất của hôm nay,
/// nút "Đã tập" (có Hoàn tác) và ⋮ ("Ghi khác dự kiến…", "Bỏ qua"); chạm phần còn lại mở Lịch tập.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../domain/workout_plans.dart' show isWorkoutSessionEarly;
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/plan_log_sheet.dart';
import '../../core/push_once.dart';
import '../view_models/today_view_model.dart';

class WorkoutPlanCard extends StatefulWidget {
  const WorkoutPlanCard({super.key, required this.viewModel, required this.session, required this.others});

  final TodayViewModel viewModel;
  final PlanSession session;

  /// Số buổi chưa đánh dấu khác của hôm nay.
  final int others;

  @override
  State<WorkoutPlanCard> createState() => _WorkoutPlanCardState();
}

class _WorkoutPlanCardState extends State<WorkoutPlanCard> {
  bool _busy = false;
  Timer? _tick;
  DateTime? _tickAt;
  late final AppLifecycleListener _lifecycle;

  TodayViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resync);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _resync() {
    _tickAt = null;
    if (mounted) setState(() {});
  }

  void _armTick(DateTime now) {
    final target = widget.session.scheduledAt;
    if (!target.isAfter(now)) {
      _tick?.cancel();
      _tickAt = null;
      return;
    }
    if (target == _tickAt && (_tick?.isActive ?? false)) return;
    _tick?.cancel();
    _tickAt = target;
    final wait = target.difference(now);
    _tick = Timer(wait.isNegative ? Duration.zero : wait, () {
      if (mounted) setState(() {});
    });
  }

  String _title(AppLocalizations l10n) => widget.session.plan.name ?? l10n.planDefaultName;

  Future<void> _run(Future<void> Function() body) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await body();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Ghi rồi báo "Đã ghi buổi tập {giờ}" kèm Hoàn tác; lỗi thì thẻ giữ nguyên, báo "Chưa lưu được. Thử lại".
  Future<void> _logged<I>(Command1<List<int>?, I> command, I input) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final time = formatMinutesHhMm(widget.session.plan.timeOfDay);
    await command.execute(input);
    final result = command.result;
    command.clearResult();
    if (messenger == null) return;
    switch (result) {
      case Ok(:final value?):
        unawaited(HapticFeedback.selectionClick());
        AppFeedback.show(
          messenger,
          l10n.planLoggedSnack(time),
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
    if (await _vm.undoPlan(ids) is Err) AppFeedback.show(messenger, l10n.saveFailedSnack);
  }

  Future<void> _take() => _run(() => _logged(_vm.takePlan, widget.session));

  Future<void> _logDifferent() async {
    final l10n = AppLocalizations.of(context);
    final s = widget.session;
    final choice = await showPlanLogSheet(
      context,
      plan: s.plan,
      day: s.day,
      title: _title(l10n),
      initialAt: planLogTime(s, clock.now()),
      activityName: _vm.planActivityLabel,
    );
    if (choice == null || !mounted) return;
    await _run(() => _logged<PlanSessionLog>(_vm.logPlanDifferent, (session: s, items: choice.items, at: choice.at)));
  }

  Future<void> _skip() => _run(() async {
    final l10n = AppLocalizations.of(context);
    await _vm.skipPlan.execute(widget.session);
    if (!mounted) return;
    final failed = _vm.skipPlan.error;
    _vm.skipPlan.clearResult();
    if (failed) AppFeedback.showSnack(context, l10n.saveFailedSnack);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = widget.session.plan;
    final now = clock.now();
    _armTick(now);
    final early = isWorkoutSessionEarly(widget.session, now);
    final time = formatMinutesHhMm(plan.timeOfDay);
    return Gutter(
      bottom: AppSpacing.md,
      child: GroupCard(
        children: [
          ListRow(
            leading: IconBadge(AppDuotone.workout, tone: context.dsColors.series5),
            title: l10n.planCardTitle,
            subtitleWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.planSessionHeader(time, _title(l10n))),
                Text(l10n.planCountLine(plan.items.length, plan.totalMinutes)),
                if (widget.others > 0) Text(l10n.planCardMore(widget.others)),
                RowActions(
                  children: [
                    if (early)
                      OutlinedButton(
                        onPressed: () => unawaited(_take()),
                        child: BusyLabel(l10n.planEarlyAction, busy: _busy),
                      )
                    else
                      FilledButton.tonal(
                        onPressed: () => unawaited(_take()),
                        child: BusyLabel(l10n.planDoneAction, busy: _busy),
                      ),
                  ],
                ),
              ],
            ),
            trailingOverhang: AppSize.iconButtonInset,
            trailing: RowMenuButton(
              tooltip: l10n.planSessionMenu(time),
              items: [
                RowMenuItem(label: l10n.planLogDifferent, onPressed: () => unawaited(_logDifferent())),
                RowMenuItem(label: l10n.planSkipAction, onPressed: () => unawaited(_skip())),
              ],
            ),
            onTap: () => unawaited(context.pushOnce<void>(AppRoutes.workoutPlans)),
          ),
        ],
      ),
    );
  }
}
