/// Màn Vận động (thiết kế activity-weekly), route `/activity`: tuần này (phút vận động vừa tương đương so với khoảng
/// khuyến nghị, phút vừa, phút mạnh, số ngày tập tăng cơ, buổi tập theo ngày) và 4 tuần trước (chạm một tuần mở danh
/// sách buổi tập tại chỗ). Chạm một buổi tập mở Sửa buổi tập. Không khuyên tập thêm, không gợi ý bài tập.
library;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart' show WorkoutIntensity;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/activity_icon.dart';
import '../../core/activity_week_summary.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/activity_weekly_view_model.dart';

class ActivityWeeklyScreen extends StatelessWidget {
  const ActivityWeeklyScreen({super.key, required this.viewModel});

  final ActivityWeeklyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AmbientScaffold(
      fadeOnScroll: true,
      glowVisible: viewModel.loaded && !viewModel.failed,
      glowColor: context.dsColors.series5.color,
      glowOpacity: 0.8,
      appBar: DsAppBar(title: Text(l10n.activityScreenTitle), transparentWhenAtTop: true),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.failed) {
            return ErrorState(message: l10n.activityLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
          }
          if (!vm.loaded) return const DelayedProgress();
          // Chưa ghi buổi tập nào vẫn vào được Lịch tập (thiết kế planner, đợt 4).
          if (vm.isEmpty) {
            return EmptyState(
              icon: AppDuotone.workout,
              message: l10n.activityScreenEmpty,
              actionLabel: l10n.planListTitle,
              tonal: true,
              onAction: () => context.pushOnce<void>(AppRoutes.workoutPlans),
            );
          }
          return _content(context, l10n, vm);
        },
      ),
    );
  }

  Widget _content(BuildContext context, AppLocalizations l10n, ActivityWeeklyViewModel vm) {
    final now = clock.now();
    final week = vm.thisWeek;
    final s = week.summary;
    final mod = vm.moderateRange;
    final vig = vm.vigorousRange;
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
      children: [
        if (vm.caution)
          Gutter(
            bottom: AppSpacing.md,
            child: SafetyNote(message: l10n.cautionBanner),
          ),
        SectionHeader.aboveCard(l10n.activityThisWeek(activityRangeLabel(week.start, week.end, now))),
        Gutter(
          child: AppCard(
            child: ActivityWeekSummary(
              summary: s,
              detail: l10n.activityMinutesDetail(fmt(s.moderateMinutes), fmt(s.vigorousMinutes)),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionNote(
          l10n.activityGuideline(fmt(mod.min), fmt(mod.max), fmt(vig.min), fmt(vig.max), '${vm.strengthDaysTarget}'),
        ),
        // Lịch tập (thiết kế planner, đợt 4): dòng dưới phần tuần này.
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(
            children: [
              ListRow(
                leading: IconBadge(AppDuotone.calendar, tone: context.dsColors.series5),
                title: l10n.planListTitle,
                trailing: const Chevron(),
                onTap: () => context.pushOnce<void>(AppRoutes.workoutPlans),
              ),
            ],
          ),
        ),
        if (week.workouts.isNotEmpty) ...[
          SectionHeader.aboveCard(l10n.activityWorkoutsThisWeek),
          Gutter(
            child: GroupCard(
              children: [for (final r in week.workouts.reversed) _workoutRow(context, l10n, vm, r, now)],
            ),
          ),
        ],
        SectionHeader.aboveCard(l10n.activityPastWeeks(ActivityWeeklyViewModel.weekCount - 1)),
        Gutter(
          child: GroupCard(
            children: [for (final (i, w) in vm.pastWeeks.indexed) _pastWeek(context, l10n, vm, i, w, now)],
          ),
        ),
      ],
    );
  }

  Widget _pastWeek(
    BuildContext context,
    AppLocalizations l10n,
    ActivityWeeklyViewModel vm,
    int index,
    ActivityWeekView w,
    DateTime now,
  ) {
    final s = w.summary;
    final expanded = vm.isExpanded(index);
    final eq = fmt(s.moderateEquivalentMinutes);
    final low = fmt(s.weeklyModerateMinRange.min);
    final high = fmt(s.weeklyModerateMinRange.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListRow(
          key: ValueKey('activity-week-$index'),
          title: activityRangeLabel(w.start, w.end, now),
          subtitle: w.isEmpty ? l10n.activityPastWeekNone : null,
          // Tóm tắt và thanh nhỏ không nhãn số (số có trong câu của trình đọc màn hình).
          subtitleWidget: w.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.activityPastWeekSummary(eq, '${s.strengthDays}'), style: tabularNumberStyle(null)),
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: RangeProgressBar(
                        value: s.moderateEquivalentMinutes,
                        low: s.weeklyModerateMinRange.min,
                        high: s.weeklyModerateMinRange.max,
                        height: 6,
                        semanticsLabel: l10n.activityBarSemantics(eq, low, high),
                      ),
                    ),
                  ],
                ),
          trailing: w.isEmpty ? null : Chevron.expand(expanded: expanded),
          onTap: w.isEmpty ? null : () => vm.toggle(index),
        ),
        if (!w.isEmpty)
          AnimatedExpand(
            key: ValueKey('activity-week-expand-$index'),
            expanded: expanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final r in w.workouts.reversed) _workoutRow(context, l10n, vm, r, now, sub: true)],
            ),
          ),
      ],
    );
  }

  Widget _workoutRow(
    BuildContext context,
    AppLocalizations l10n,
    ActivityWeeklyViewModel vm,
    WorkoutRecord r,
    DateTime now, {
    bool sub = false,
  }) {
    final d = DateTime.parse(r.day);
    final date = l10n.activityWorkoutDate(weekdayShortLabel(l10n, d.weekday - 1), fmtDayMonth(r.day, now));
    final i = vm.intensityOf(r);
    final parts = [
      date,
      l10n.activityWorkoutMinutes(fmt(r.workout.minutes)),
      // Chỉ tập tăng cơ (tạ, chống đẩy): không ghi mức gắng sức vì phút không tính vào phút vừa, mạnh.
      if (i != null && i.aerobic)
        switch (i.intensity) {
          WorkoutIntensity.light => l10n.activityIntensityLight,
          WorkoutIntensity.moderate => l10n.activityIntensityModerate,
          WorkoutIntensity.vigorous => l10n.activityIntensityVigorous,
        },
      if (i != null && i.strengthening) i.aerobic ? l10n.activityStrengthTag : l10n.activityStrengthOnlyTag,
    ];
    final name = activityLabel(vm.activityName(r));
    void open() => context.pushOnce<void>(AppRoutes.logWorkout, extra: r);
    if (sub) {
      return ListSubRow(
        key: ValueKey('activity-workout-${r.id}'),
        title: name,
        subtitle: parts.join(' · '),
        onTap: open,
      );
    }
    return ListRow(
      key: ValueKey('activity-workout-${r.id}'),
      leading: IconBadge(activityIcon(r.workout.activityCode), tone: context.dsColors.series5),
      title: name,
      subtitle: parts.join(' · '),
      trailing: const Chevron(),
      onTap: open,
    );
  }
}
