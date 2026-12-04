/// Màn Lần uống hôm nay: danh sách theo giờ uống, mỗi lần uống một dòng với nút theo trạng thái (đặc tả ui-dong-bo).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entry_time.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/today_doses_view_model.dart';
import 'scheduled_dose_flow.dart';
import '../../core/push_once.dart';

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
          if (!vm.loaded) return const DelayedProgress();
          if (vm.schedules.isEmpty) {
            return EmptyState(
              icon: Symbols.schedule,
              message: l10n.todayDosesEmpty,
              actionLabel: vm.hasNoProducts ? l10n.supplementsAddProduct : null,
              onAction: () => unawaited(context.pushOnce<void>(AppRoutes.addProduct)),
            );
          }
          final now = vm.now;
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: [
              for (final time in vm.times) ...[
                SectionHeader(formatMinutesHhMm(time)),
                for (final s in vm.schedulesAt(time))
                  _DoseTile(key: ValueKey(s.id), viewModel: vm, schedule: s, phase: vm.phaseOf(s, now)),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Một lần uống: đã uống thì chạm để sửa; còn lại các nút nằm dưới tên, không dùng nút tô đặc vì lặp trên nhiều dòng.
class _DoseTile extends StatefulWidget {
  const _DoseTile({super.key, required this.viewModel, required this.schedule, required this.phase});

  final TodayDosesViewModel viewModel;
  final Schedule schedule;
  final ScheduleWindowPhase phase;

  @override
  State<_DoseTile> createState() => _DoseTileState();
}

class _DoseTileState extends State<_DoseTile> {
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

  /// "Đánh dấu" lần đã quá giờ: hỏi giờ đã uống; mốc mặc định là giờ lúc chạm (rà soát 03/12, L1). Giờ chưa tới thì
  /// không ghi (rà soát UX 04/12/2026, mục 5).
  Future<void> _markOverdue() async {
    final at = _vm.now;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at.hour, minute: at.minute),
    );
    if (picked == null || !mounted) return;
    final taken = DateTime(at.year, at.month, at.day, picked.hour, picked.minute);
    if (isFutureEntryTime(taken, now: _vm.now)) {
      AppFeedback.showSnack(context, AppLocalizations.of(context).entryTimeNotYet);
      return;
    }
    await _take(taken);
  }

  Future<void> _takeEarly() async {
    final asExtra = await _showEarlyDoseSheet(context, formatMinutesHhMm(widget.schedule.timeOfDay));
    if (asExtra == null || !mounted) return;
    await _take(_vm.now, asExtra: asExtra);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final schedule = widget.schedule;
    final product = _vm.productOf(schedule.productId);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final name = product?.name ?? l10n.doseProductFallback('${schedule.productId}');
    final doseLabel = product == null
        ? l10n.doseServings(fmt(schedule.servings))
        : '${fmt(schedule.servings * product.unitsPerServing)} ${l10n.countUnit(product.countUnit)}';
    final title = Text('$name · $doseLabel', style: tabularNumberStyle(t.bodyLarge));

    if (widget.phase == ScheduleWindowPhase.taken) {
      final dose = _vm.doseOf(schedule);
      return ListTile(
        leading: Icon(Symbols.check_circle, fill: 1, color: context.wwColors.inRange),
        title: title,
        subtitle: Text(
          dose == null ? l10n.doseTaken : l10n.doseTakenAt(formatMinutesHhMm(dose.at.hour * 60 + dose.at.minute)),
        ),
        trailing: dose == null ? null : const Icon(Symbols.chevron_right),
        onTap: dose == null ? null : () => context.pushOnce<void>(AppRoutes.logSupplement, extra: dose),
      );
    }

    // Vòng quay chỉ khi đang ghi, không phải khi đang hỏi người dùng.
    return ListenableBuilder(
      listenable: Listenable.merge([_vm.actions.take, _vm.skip, _vm.clearSkip]),
      builder: (context, _) {
        final takeRunning = _busy && _vm.actions.take.running;
        final markRunning = _busy && (_vm.skip.running || _vm.clearSkip.running);
        final skip = TextButton(
          onPressed: _busy ? null : () => _runGuarded(() => _mark(_vm.skip)),
          child: BusyLabel(l10n.doseSkip, busy: markRunning),
        );
        final (String? status, List<Widget> actions) = switch (widget.phase) {
          ScheduleWindowPhase.skipped => (
            l10n.doseSkipped,
            [
              TextButton(
                onPressed: _busy ? null : () => _runGuarded(() => _mark(_vm.clearSkip)),
                child: BusyLabel(l10n.doseUnskip, busy: markRunning),
              ),
            ],
          ),
          ScheduleWindowPhase.overdue => (
            l10n.doseNotMarked,
            [
              FilledButton.tonal(
                onPressed: _busy ? null : () => _runGuarded(_markOverdue),
                child: BusyLabel(l10n.doseMark, busy: takeRunning),
              ),
              skip,
            ],
          ),
          ScheduleWindowPhase.inWindow => (
            null,
            [
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () {
                        unawaited(HapticFeedback.selectionClick());
                        unawaited(_runGuarded(() => _take(_vm.now)));
                      },
                child: BusyLabel(l10n.doseTaken, busy: takeRunning),
              ),
              skip,
            ],
          ),
          ScheduleWindowPhase.early || ScheduleWindowPhase.taken => (
            null,
            [
              TextButton(
                onPressed: _busy ? null : () => _runGuarded(_takeEarly),
                child: BusyLabel(l10n.doseEarly, busy: takeRunning),
              ),
              skip,
            ],
          ),
        };
        return ListTile(
          titleAlignment: ListTileTitleAlignment.top,
          leading: Icon(
            widget.phase == ScheduleWindowPhase.skipped ? Symbols.do_not_disturb_on : Symbols.radio_button_unchecked,
            color: widget.phase == ScheduleWindowPhase.inWindow ? cs.primary : cs.onSurfaceVariant,
          ),
          title: title,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (status != null) Text(status),
              const SizedBox(height: AppSpacing.xs),
              Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: actions),
            ],
          ),
        );
      },
    );
  }
}

/// Bảng đáy "Uống sớm": ghi cho lần theo lịch (false) hay lần uống thêm (true); đóng bảng thì không ghi.
Future<bool?> _showEarlyDoseSheet(BuildContext context, String time) => showDsBottomSheet<bool>(
  context: context,
  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
  builder: (ctx) {
    final l10n = AppLocalizations.of(ctx);
    final t = Theme.of(ctx).textTheme;
    // Chạm cả dòng là ghi ngay, không mở màn nào: không đặt mũi tên › ở đuôi.
    Widget option(IconData icon, String label, {required bool asExtra}) =>
        ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(ctx, asExtra));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(l10n.doseEarlyTitle, style: t.titleLarge)),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.doseEarlyQuestion(time), style: t.bodyMedium),
            ],
          ),
        ),
        option(Symbols.schedule, l10n.doseEarlyScheduled(time), asExtra: false),
        option(Symbols.add, l10n.doseEarlyExtra, asExtra: true),
      ],
    );
  },
);
