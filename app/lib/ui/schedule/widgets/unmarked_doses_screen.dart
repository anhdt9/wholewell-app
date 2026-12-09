/// Màn Chưa đánh dấu: lần theo lịch của 7 ngày trước hôm nay, nhóm theo ngày; mỗi dòng "Bỏ qua", "Sửa", "Đã uống"
/// (docs/design/planner.md, đợt 0).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../labels.dart';
import '../view_models/unmarked_doses_view_model.dart';
import 'scheduled_dose_flow.dart';
import '../../core/system_bar_padding.dart';

class UnmarkedDosesScreen extends StatelessWidget {
  const UnmarkedDosesScreen({super.key, required this.viewModel});

  final UnmarkedDosesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.unmarkedTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.loadFailed) {
            return ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
          }
          if (!vm.loaded) return const DelayedProgress();
          final days = vm.days;
          if (days.isEmpty) return EmptyState(icon: Symbols.check_circle, message: l10n.unmarkedEmpty);
          final t = Theme.of(context).textTheme;
          final cs = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              Gutter(
                child: Text(l10n.unmarkedIntro, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              ),
              for (final day in days) ...[
                SectionHeader(dayWithWeekdayTitle(l10n, day.day, clock.now())),
                for (final row in day.rows)
                  _Row(key: ValueKey((row.dose.schedule.id, row.dose.day)), viewModel: vm, row: row),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.viewModel, required this.row});

  final UnmarkedDosesViewModel viewModel;
  final UnmarkedRow row;

  Future<void> _take(BuildContext context) async {
    final vm = viewModel;
    final d = row.dose;
    vm.startWriting(d);
    await logScheduledDose(
      context,
      actions: vm.actions,
      pack: vm.pack,
      schedule: d.schedule,
      scheduleDay: d.day,
      at: UnmarkedDosesViewModel.atOf(d),
      product: row.product,
    );
  }

  Future<void> _skip(BuildContext context) async {
    final vm = viewModel;
    final d = row.dose;
    if (vm.skip.running) return;
    final l10n = AppLocalizations.of(context);
    // Dòng rời danh sách ngay khi lưu xong: giữ sẵn nơi hiện thông báo và cách hoàn tác.
    final messenger = ScaffoldMessenger.of(context);
    final undo = vm.undoSkip(d);
    vm.startWriting(d);
    await vm.skip.execute(UnmarkedDosesViewModel.refOf(d));
    final result = vm.skip.result;
    if (result == null || !messenger.mounted) return;
    vm.skip.clearResult();
    if (result is Err) {
      AppFeedback.show(messenger, l10n.saveFailedSnack);
      return;
    }
    AppFeedback.show(
      messenger,
      l10n.unmarkedSkipped(formatMinutesHhMm(d.schedule.timeOfDay)),
      action: SnackBarAction(label: l10n.undoAction, onPressed: undo),
    );
  }

  void _edit(BuildContext context) {
    final d = row.dose;
    final DosePrefill prefill = (
      productId: d.schedule.productId,
      scheduleId: d.schedule.id,
      day: d.day,
      timeOfDay: d.schedule.timeOfDay,
      servings: d.schedule.servings,
    );
    unawaited(context.pushOnce<void>(AppRoutes.logSupplement, extra: prefill));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final s = row.dose.schedule;
    final p = row.product;
    final writing = viewModel.writing;
    final busy = writing != null && writing.schedule.id == s.id && writing.day == row.dose.day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gutter(
          top: AppSpacing.sm,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(formatMinutesHhMm(s.timeOfDay), style: tabularNumberStyle(t.bodyLarge)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  l10n.unmarkedRow(p.name, fmt(doseUnits(s.servings, p.unitsPerServing)), l10n.countUnit(p.countUnit)),
                  style: tabularNumberStyle(t.bodyLarge),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.xs,
            children: [
              TextButton.icon(
                onPressed: busy ? null : () => unawaited(_skip(context)),
                icon: const Icon(Symbols.skip_next),
                label: Text(l10n.doseSkip),
              ),
              TextButton.icon(
                onPressed: busy ? null : () => _edit(context),
                icon: const Icon(Symbols.edit),
                label: Text(l10n.editAction),
              ),
              TextButton.icon(
                onPressed: busy ? null : () => unawaited(_take(context)),
                icon: busy ? const ButtonSpinner() : const Icon(Symbols.check),
                label: Text(l10n.doseTaken),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
