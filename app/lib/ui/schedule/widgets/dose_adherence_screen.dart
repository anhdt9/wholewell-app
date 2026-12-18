/// Màn Xem lại lịch uống (thiết kế dose-adherence), route `/dose-adherence`: nút chọn 7 · 30 ngày, tổng đã uống trên đến
/// hạn (chữ màu thường, không chấm điểm), mỗi lịch một khối có lưới ngày; chạm ô chưa đánh dấu mở "Lần chưa đánh dấu".
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../labels.dart';
import '../view_models/dose_adherence_view_model.dart';

class DoseAdherenceScreen extends StatelessWidget {
  const DoseAdherenceScreen({super.key, required this.viewModel});

  final DoseAdherenceViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.adherenceTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.failed) {
            return ErrorState(message: l10n.adherenceLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
          }
          if (!vm.loaded) return const DelayedProgress();
          return _body(context, l10n, vm);
        },
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n, DoseAdherenceViewModel vm) {
    final t = Theme.of(context).textTheme;
    final now = clock.now();
    final a = vm.adherence;
    final picker = Gutter(
      top: AppSpacing.sm,
      child: PillSegmented<int>(
        segments: [
          PillSegment(value: 7, label: l10n.nutrientMode7Days),
          PillSegment(value: 30, label: l10n.adherence30Days),
        ],
        selected: vm.days,
        onChanged: vm.setDays,
      ),
    );
    if (a.rows.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          picker,
          Expanded(
            child: EmptyState(icon: AppDuotone.timetable, message: l10n.adherenceEmpty(vm.days)),
          ),
        ],
      );
    }
    final muted = t.bodyMedium?.copyWith(color: context.dsColors.textSecondary);
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
      children: [
        picker,
        Gutter(
          top: AppSpacing.md,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.adherenceRange(fmtDayMonth(a.days.first, now), fmtDayMonth(a.days.last, now)), style: muted),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.adherenceTotal(a.taken, a.due, a.percent ?? 0), style: tabularNumberStyle(t.titleMedium)),
              Text(l10n.adherenceSub(a.skipped, a.unmarked), style: tabularNumberStyle(t.bodyMedium)),
              if (a.extra > 0) Text(l10n.adherenceExtra(a.extra), style: tabularNumberStyle(t.bodyMedium)),
              if (a.todayDue > 0)
                Text(l10n.adherenceToday(a.todayMarked, a.todayDue), style: tabularNumberStyle(t.bodyMedium)),
            ],
          ),
        ),
        SectionHeader.aboveCard(l10n.adherenceBySchedule),
        Gutter(
          child: GroupCard(
            dividerInset: GroupCard.textRowTextInset,
            children: [for (final row in a.rows) _RowBlock(row: row, adherence: a, vm: vm)],
          ),
        ),
        Gutter(
          top: AppSpacing.md,
          child: DayStatusLegend(
            labels: [
              l10n.adherenceLegendTaken,
              l10n.adherenceLegendSkipped,
              l10n.adherenceLegendUnmarked,
              l10n.adherenceLegendNotDue,
            ],
          ),
        ),
      ],
    );
  }
}

class _RowBlock extends StatelessWidget {
  const _RowBlock({required this.row, required this.adherence, required this.vm});

  final AdherenceRow row;
  final DoseAdherence adherence;
  final DoseAdherenceViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final now = clock.now();
    final time = row.timeOfDay;
    final days = adherence.days;
    final notes = [
      if (row.endedOn case final d?) l10n.adherenceEnded(fmtDayMonth(d, now)),
      if (row.pausedNow)
        l10n.adherencePausedNow
      else if ((row.pausedFrom, row.pausedTo) case (final from?, final to?))
        l10n.adherencePaused(fmtDayMonth(from, now), fmtDayMonth(to, now)),
    ];
    return Padding(
      key: ValueKey('adherence-${row.productId}-${time ?? 'anytime'}-${row.lane}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${time == null ? l10n.scheduleAnytime : formatMinutesHhMm(time)}  ${row.productName}',
            style: ListRow.titleStyle(context),
          ),
          Text(
            l10n.adherenceRowCounts(row.taken, row.skipped, row.unmarked),
            style: tabularNumberStyle(t.bodyMedium?.copyWith(color: context.dsColors.textSecondary)),
          ),
          for (final n in notes) Text(n, style: t.bodyMedium?.copyWith(color: context.dsColors.textSecondary)),
          const SizedBox(height: AppSpacing.sm),
          DayStatusGrid(columnLabels: _columnLabels(l10n, days), cells: _cells(context, l10n, days, now)),
        ],
      ),
    );
  }

  /// 7 ngày: nhãn theo thứ của từng ngày; 30 ngày: lịch tháng, cột thứ hai tới chủ nhật.
  List<String> _columnLabels(AppLocalizations l10n, List<String> days) => days.length == 7
      ? [for (final d in days) weekdayShortLabel(l10n, weekdayIndexOf(d))]
      : [for (var i = 0; i < 7; i++) weekdayShortLabel(l10n, i)];

  List<DayStatusCell?> _cells(BuildContext context, AppLocalizations l10n, List<String> days, DateTime now) {
    final cells = <DayStatusCell?>[
      if (days.length != 7) ...List<DayStatusCell?>.filled(weekdayIndexOf(days.first), null),
    ];
    for (final (i, day) in days.indexed) {
      final label = '${weekdayShortLabel(l10n, weekdayIndexOf(day))} ${fmtDayMonth(day, now)}';
      final canMark = vm.canMark(row, day);
      cells.add(switch (row.statuses[i]) {
        AdherenceStatus.taken => DayStatusCell(
          kind: DayStatusKind.done,
          semanticsLabel: l10n.adherenceCellTaken(label),
        ),
        AdherenceStatus.skipped => DayStatusCell(
          kind: DayStatusKind.skipped,
          semanticsLabel: l10n.adherenceCellSkipped(label),
        ),
        AdherenceStatus.unmarked => DayStatusCell(
          kind: DayStatusKind.open,
          semanticsLabel: canMark ? l10n.adherenceCellUnmarkedTap(label) : l10n.adherenceCellUnmarked(label),
          onTap: canMark ? () => context.pushOnce<void>(AppRoutes.unmarkedDosesFor(row.productId, day: day)) : null,
        ),
        AdherenceStatus.notDue => DayStatusCell(
          kind: DayStatusKind.notDue,
          semanticsLabel: l10n.adherenceCellNotDue(label),
        ),
      });
    }
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return cells;
  }
}
