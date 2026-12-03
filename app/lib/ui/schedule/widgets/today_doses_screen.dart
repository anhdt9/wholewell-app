/// Màn Lần uống hôm nay: timeline theo khung giờ uống và nút Đã uống / Bỏ qua / Đánh dấu.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/today_doses_view_model.dart';
import 'scheduled_dose_flow.dart';
import '../../core/push_once.dart';
import '../../core/text_measure.dart';

class TodayDosesScreen extends StatefulWidget {
  const TodayDosesScreen({super.key, required this.viewModel});

  final TodayDosesViewModel viewModel;

  @override
  State<TodayDosesScreen> createState() => _TodayDosesScreenState();
}

class _TodayDosesScreenState extends State<TodayDosesScreen> {
  // App trở lại thì làm mới theo giờ hiện tại (rà soát 03/12, L1).
  late final AppLifecycleListener _lifecycle;

  TodayDosesViewModel get viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: viewModel.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.todayDosesTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (!vm.loaded) return const SizedBox.shrink();
          if (vm.schedules.isEmpty) return EmptyState(icon: Symbols.schedule, message: l10n.todayDosesEmpty);
          final times = vm.times;
          final now = vm.now;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              for (var ti = 0; ti < times.length; ti++)
                _TimelineSlotGroup(
                  viewModel: vm,
                  timeOfDay: times[ti],
                  schedules: vm.schedulesAt(times[ti]),
                  now: now,
                  isLastSlot: ti == times.length - 1,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TimelineSlotGroup extends StatelessWidget {
  final TodayDosesViewModel viewModel;
  final int timeOfDay;
  final List<Schedule> schedules;
  final DateTime now;
  final bool isLastSlot;

  const _TimelineSlotGroup({
    required this.viewModel,
    required this.timeOfDay,
    required this.schedules,
    required this.now,
    required this.isLastSlot,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;

    final phases = [for (final s in schedules) viewModel.phaseOf(s, now)];

    final allTaken = phases.every((p) => p == ScheduleWindowPhase.taken);
    final allHandled = phases.every((p) => p == ScheduleWindowPhase.taken || p == ScheduleWindowPhase.skipped);
    final anyActive = phases.any((p) => p == ScheduleWindowPhase.inWindow || p == ScheduleWindowPhase.overdue);

    final Color badgeBg;
    final Color badgeFg;
    final IconData statusIcon;
    if (allTaken) {
      badgeBg = ww.inRange;
      badgeFg = cs.onPrimary;
      statusIcon = Symbols.check;
    } else if (allHandled) {
      badgeBg = ww.scheme.surfaceContainerHighest;
      badgeFg = cs.onSurfaceVariant;
      statusIcon = Symbols.remove;
    } else if (anyActive) {
      badgeBg = cs.primaryContainer;
      badgeFg = cs.onPrimaryContainer;
      statusIcon = Symbols.schedule;
    } else {
      badgeBg = ww.scheme.surfaceContainerHighest;
      badgeFg = cs.onSurfaceVariant;
      statusIcon = Symbols.radio_button_unchecked;
    }

    Widget slot(double cardWidth) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 56,
            child: Column(
              children: [
                Text(
                  formatMinutesHhMm(timeOfDay),
                  style: tabularNumberStyle(t.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    shape: BoxShape.circle,
                    border: allTaken || anyActive ? null : Border.all(color: ww.scheme.outlineVariant),
                  ),
                  child: Icon(statusIcon, size: 16, color: badgeFg),
                ),
                if (!isLastSlot)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      color: ww.scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLastSlot ? 0 : AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < schedules.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: ww.scheme.outlineVariant.withValues(alpha: 0.5)),
                          _ScheduleOccurrenceTile(
                            viewModel: viewModel,
                            schedule: schedules[i],
                            phase: phases[i],
                            cardWidth: cardWidth,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    // Đo bề rộng ở ngoài IntrinsicHeight (LayoutBuilder không chạy được bên trong): bề rộng thẻ cho từng dòng.
    return LayoutBuilder(builder: (context, constraints) => slot(constraints.maxWidth - 56 - AppSpacing.md));
  }
}

class _ScheduleOccurrenceTile extends StatefulWidget {
  final TodayDosesViewModel viewModel;
  final Schedule schedule;
  final ScheduleWindowPhase phase;

  /// Bề rộng thẻ (đo ở nhóm giờ, ngoài IntrinsicHeight) để chọn nút cạnh tên hay dưới tên.
  final double cardWidth;

  const _ScheduleOccurrenceTile({
    required this.viewModel,
    required this.schedule,
    required this.phase,
    required this.cardWidth,
  });

  @override
  State<_ScheduleOccurrenceTile> createState() => _ScheduleOccurrenceTileState();
}

class _ScheduleOccurrenceTileState extends State<_ScheduleOccurrenceTile> {
  bool _busy = false;

  TodayDosesViewModel get _vm => widget.viewModel;

  Future<void> _runGuarded(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _take(DateTime at, {bool asExtra = false}) => logScheduledDose(
    context,
    actions: _vm.actions,
    pack: _vm.pack,
    schedule: widget.schedule,
    scheduleDay: _vm.day,
    at: at,
    product: _vm.productOf(widget.schedule.productId),
    asExtra: asExtra,
  );

  /// Bỏ qua hoặc hủy bỏ qua; ghi lỗi thì báo.
  Future<void> _mark(Command1<void, OccurrenceRef> command) async {
    final failed = AppLocalizations.of(context).saveFailedSnack;
    await command.execute(OccurrenceRef(widget.schedule.id, _vm.day));
    if (command.error && mounted) {
      command.clearResult();
      AppFeedback.showSnack(context, failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final schedule = widget.schedule;
    final product = _vm.productOf(schedule.productId);

    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final name = product?.name ?? l10n.doseProductFallback('${schedule.productId}');
    final doseLabel = product == null
        ? l10n.doseServings(fmt(schedule.servings))
        : '${fmt(schedule.servings * product.unitsPerServing)} ${l10n.countUnit(product.countUnit)}';
    final skipAction = TextButton(
      onPressed: _busy ? null : () => _runGuarded(() => _mark(_vm.skip)),
      child: Text(l10n.doseSkip),
    );

    switch (widget.phase) {
      case ScheduleWindowPhase.taken:
        final dose = _vm.doseOf(schedule);
        return ListTile(
          leading: Icon(Symbols.check_circle, color: ww.inRange),
          title: Text('$name · $doseLabel', style: tabularNumberStyle(t.bodyLarge)),
          subtitle: Text(
            dose == null ? l10n.doseTaken : l10n.doseTakenAt(formatMinutesHhMm(dose.at.hour * 60 + dose.at.minute)),
            style: tabularNumberStyle(t.bodySmall),
          ),
          trailing: dose == null ? null : const Icon(Symbols.chevron_right),
          onTap: dose == null ? null : () => context.pushOnce<void>(AppRoutes.logSupplement, extra: dose),
        );

      case ScheduleWindowPhase.skipped:
        return ListTile(
          leading: Icon(Symbols.do_not_disturb_on, color: cs.onSurfaceVariant),
          title: Text('$name · $doseLabel', style: tabularNumberStyle(t.bodyLarge)),
          subtitle: Text(l10n.doseSkipped),
          trailing: TextButton(
            onPressed: _busy ? null : () => _runGuarded(() => _mark(_vm.clearSkip)),
            child: Text(l10n.doseUnskip),
          ),
        );

      case ScheduleWindowPhase.overdue:
        return _buildActionTile(
          context: context,
          title: '$name · $doseLabel',
          subtitle: l10n.doseNotMarked,
          textTheme: t,
          cs: cs,
          actionLabels: [l10n.doseMark, l10n.doseSkip],
          primaryAction: OutlinedButton(
            onPressed: _busy
                ? null
                : () => _runGuarded(() async {
                    // Giờ lúc chạm, không phải lúc dựng màn (rà soát 03/12, L1).
                    final at = _vm.now;
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: at.hour, minute: at.minute),
                    );
                    if (picked == null || !mounted) return;
                    await _take(DateTime(at.year, at.month, at.day, picked.hour, picked.minute));
                  }),
            child: Text(l10n.doseMark),
          ),
          skipAction: skipAction,
        );

      case ScheduleWindowPhase.inWindow:
        return _buildActionTile(
          context: context,
          title: '$name · $doseLabel',
          textTheme: t,
          cs: cs,
          actionLabels: [l10n.doseTaken, l10n.doseSkip],
          primaryAction: FilledButton.tonal(
            onPressed: _busy
                ? null
                : () {
                    unawaited(HapticFeedback.selectionClick());
                    unawaited(_runGuarded(() => _take(_vm.now)));
                  },
            child: Text(l10n.doseTaken),
          ),
          skipAction: skipAction,
        );

      case ScheduleWindowPhase.early:
        final hhmm = formatMinutesHhMm(schedule.timeOfDay);
        return _buildActionTile(
          context: context,
          title: '$name · $doseLabel',
          textTheme: t,
          cs: cs,
          actionLabels: [l10n.doseEarly, l10n.doseSkip],
          primaryAction: OutlinedButton(
            onPressed: _busy
                ? null
                : () => _runGuarded(() async {
                    final asExtra = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(l10n.doseEarlyQuestion(hhmm)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.doseEarlyExtra)),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(l10n.doseEarlyScheduled(hhmm)),
                          ),
                        ],
                      ),
                    );
                    if (asExtra == null || !mounted) return;
                    await _take(_vm.now, asExtra: asExtra);
                  }),
            child: Text(l10n.doseEarly),
          ),
          skipAction: skipAction,
        );
    }
  }

  Widget _buildActionTile({
    required BuildContext context,
    required String title,
    String? subtitle,
    required TextTheme textTheme,
    required ColorScheme cs,
    required List<String> actionLabels,
    required Widget primaryAction,
    required Widget skipAction,
  }) {
    final titleStyle = tabularNumberStyle(textTheme.bodyLarge);
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: titleStyle),
        if (subtitle != null) Text(subtitle, style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
    final stacked = Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: AppSpacing.xs, runSpacing: AppSpacing.xs, children: [primaryAction, skipAction]),
        ],
      ),
    );
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(1) >= 1.3) return stacked;

    // Nút cạnh tên chỉ khi tên còn đủ chỗ (tối đa 2 dòng, không tách giữa từ), theo bề rộng thật của thẻ; không thì
    // xuống dưới tên (kiểm giao diện 03/12/2026: ở 390 dp tên dài bị ép thành 5 dòng).
    final direction = Directionality.of(context);
    double textWidth(String text, TextStyle? style) =>
        measureTextWidth(text, style, scaler: scaler, direction: direction);
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    // Nút Material 3: lề trong 24 dp mỗi bên (nút chữ 12 dp), rộng tối thiểu 64 dp.
    final buttons = [
      for (final (i, label) in actionLabels.indexed)
        math.max(64, textWidth(label, labelStyle) + (i == actionLabels.length - 1 ? 24 : 48)),
    ].fold<double>(0, (a, b) => a + b);
    final titleRoom =
        widget.cardWidth - 2 * AppSpacing.md - AppSpacing.sm - AppSpacing.xs * (actionLabels.length - 1) - buttons;
    final longestWord = title.split(RegExp(r'\s+')).fold<double>(0, (m, w) => math.max(m, textWidth(w, titleStyle)));
    final fits =
        titleRoom > longestWord &&
        measureTextLines(title, titleStyle, maxWidth: titleRoom, scaler: scaler, direction: direction) <= 2;
    if (!fits) return stacked;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(child: titleBlock),
          const SizedBox(width: AppSpacing.sm),
          primaryAction,
          const SizedBox(width: AppSpacing.xs),
          skipAction,
        ],
      ),
    );
  }
}
