/// Màn Chưa đánh dấu: lần theo lịch của 7 ngày trước hôm nay, mỗi ngày một thẻ nhóm; dòng như ở Lần uống hôm nay, các
/// nút "Đã uống", "Bỏ qua", "Sửa" dưới tên (docs/design/planner.md, đợt 0; thiết kế dai-tu-giao-dien).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/delete_undo.dart';
import '../../core/dose_time_slot.dart';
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
      appBar: DsAppBar(title: Text(l10n.unmarkedTitle)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.loadFailed) {
            return ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
          }
          if (!vm.loaded) return const DelayedProgress();
          final days = vm.days;
          if (days.isEmpty) return EmptyState(icon: AppDuotone.checkCircle, message: l10n.unmarkedEmpty);
          return ListView(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              Gutter(child: Text(l10n.unmarkedIntro, style: context.secondaryText)),
              for (final day in days) ...[
                SectionHeader.aboveCard(dayWithWeekdayTitle(l10n, day.day, clock.now())),
                if (day.rows.length > 1) _DayBulkButton(key: ValueKey(day.day), viewModel: vm, day: day),
                Gutter(
                  child: GroupCard(
                    dividerInset: GroupCard.textRowTextInset,
                    children: [
                      for (final row in day.rows)
                        _Row(key: ValueKey((row.dose.schedule.id, row.dose.day)), viewModel: vm, row: row),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// "Đã uống cả {n}" dưới tiêu đề ngày (đặc tả ux-thao-tac-2026-12-18, mục 1): ghi mọi lần chưa đánh dấu của ngày, mỗi lần
/// đúng giờ lịch của nó, trong một giao dịch; hỏi hộp hết hạn một lần, một phản hồi, một Hoàn tác cho cả nhóm.
class _DayBulkButton extends StatelessWidget {
  const _DayBulkButton({super.key, required this.viewModel, required this.day});

  final UnmarkedDosesViewModel viewModel;
  final UnmarkedDay day;

  Future<void> _run(BuildContext context) async {
    final vm = viewModel;
    if (!vm.startWritingDay(day.day)) return;
    await logScheduledDoses(
      context,
      actions: vm.actions,
      pack: vm.pack,
      items: [for (final r in day.rows) (schedule: r.dose.schedule, day: r.dose.day, product: r.product)],
      at: UnmarkedDosesViewModel.atOf(day.rows.first.dose),
      atScheduleTime: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = viewModel;
    final busy = vm.writingDay == day.day;
    final onTap = busy ? null : () => unawaited(_run(context));
    final label = l10n.todayTakeAll(day.rows.length);
    return RowActions(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
      children: [
        Semantics(
          container: true,
          button: true,
          enabled: !busy,
          label: l10n.unmarkedTakeDaySemantics(day.rows.length, dayWithWeekdayTitle(l10n, day.day, clock.now())),
          excludeSemantics: true,
          onTap: onTap,
          child: FilledButton.tonal(
            onPressed: onTap,
            child: BusyLabel(label, busy: busy),
          ),
        ),
      ],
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
    if (!vm.startWriting(d)) return;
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
    if (!vm.startWriting(d)) return;
    final l10n = AppLocalizations.of(context);
    // Dòng rời danh sách ngay khi lưu xong: giữ sẵn nơi hiện thông báo và cách hoàn tác.
    final messenger = ScaffoldMessenger.of(context);
    final undo = vm.undoSkip(d);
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
      action: SnackBarAction(label: l10n.undoAction, onPressed: undoReporting(messenger, l10n, undo)),
    );
  }

  void _edit(BuildContext context) {
    if (viewModel.busy) return;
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
    final s = row.dose.schedule;
    final p = row.product;
    final writing = viewModel.writing;
    final rowBusy = writing != null && writing.schedule.id == s.id && writing.day == row.dose.day;
    // Nhãn đọc của nút: kèm tên sản phẩm và giờ (đặc tả ui-fixes-batch-3, mục C).
    String spoken(String action) => l10n.rowActionSemantics(action, p.name, formatMinutesHhMm(s.timeOfDay));
    final busy = rowBusy || viewModel.writingDay == row.dose.day;
    return DoseTimeSlot(
      time: s.timeOfDay,
      children: [
        ListRow(
          title: l10n.unmarkedRow(p.name, fmt(doseUnits(s.servings, p.unitsPerServing)), l10n.countUnit(p.countUnit)),
          subtitleWidget: RowActions(
            children: [
              FilledButton.tonal(
                onPressed: busy ? null : () => unawaited(_take(context)),
                child: BusyLabel(
                  l10n.doseTaken,
                  busy: rowBusy && !viewModel.skipping,
                  semanticsLabel: spoken(l10n.doseTaken),
                ),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => unawaited(_skip(context)),
                child: BusyLabel(
                  l10n.doseSkip,
                  busy: rowBusy && viewModel.skipping,
                  semanticsLabel: spoken(l10n.doseSkip),
                ),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => _edit(context),
                child: Text(l10n.editAction, semanticsLabel: spoken(l10n.editAction)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
