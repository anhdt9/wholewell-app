import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../core/date_time_format.dart';
import '../../core/system_bar_padding.dart';
import '../view_models/report_export_view_model.dart';
import 'report_labels.dart';

/// Màn Xuất báo cáo (`Tôi → Quyền riêng tư → Xuất báo cáo`, thiết kế report-export): chọn khoảng ngày, xem tệp gồm
/// những gì, xuất CSV qua bộ chọn tệp sau hộp thoại tệp không mã hóa.
class ReportExportScreen extends StatelessWidget {
  const ReportExportScreen({super.key, required this.viewModel});

  final ReportExportViewModel viewModel;

  static final _firstDay = DateTime(2020);

  Future<void> _export(BuildContext context) async {
    if (viewModel.exporting) return;
    final l10n = AppLocalizations.of(context);
    final go = await showConfirmDialog(
      context,
      title: l10n.reportExportDialogTitle,
      message: l10n.privacyExportBody,
      confirmLabel: l10n.privacyExportContinue,
    );
    if (!go || !context.mounted) return;
    final command = viewModel.export;
    await command.execute(reportLabels(l10n));
    if (!context.mounted) return;
    final result = command.result;
    command.clearResult();
    switch (result) {
      case Ok(value: _?):
        AppFeedback.showSnack(context, l10n.reportSaved);
      // Hủy bộ chọn tệp: không báo gì.
      case Ok() || null:
        break;
      case Err():
        AppFeedback.showSnack(context, l10n.reportSaveFailed);
    }
  }

  Future<void> _pickFrom(BuildContext context) async {
    final vm = viewModel;
    final picked = await pickDate(context, initial: vm.from, first: _firstDay, last: vm.today);
    if (picked != null) vm.setFrom(picked);
  }

  Future<void> _pickTo(BuildContext context) async {
    final vm = viewModel;
    final picked = await pickDate(context, initial: vm.to, first: _firstDay, last: vm.today);
    if (picked != null) vm.setTo(picked);
  }

  static String _date(DateTime d) => fmtIsoDate(dayKey(d));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.reportExport)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          final failed = vm.failed && !vm.load.running;
          if (!vm.loaded && !failed) return const DelayedProgress();
          final chips = [
            (ReportRange.days7, l10n.reportRange7),
            (ReportRange.days14, l10n.reportRange14),
            (ReportRange.days30, l10n.reportRange30),
            (ReportRange.custom, l10n.reportRangeCustom),
          ];
          final notes = [
            l10n.reportRangeLine(_date(vm.from), _date(vm.to), vm.dayCount),
            if (vm.clamped) l10n.reportMaxDaysNote,
            if (vm.loggedDays == 0) l10n.reportNoLoggedDays,
          ];
          final contents = [
            l10n.reportContentsNutrients,
            l10n.reportContentsAverage,
            if (vm.hideCalories) l10n.reportContentsMacros else l10n.reportContentsEnergy,
            l10n.reportContentsDosesFoods,
            l10n.reportContentsWaterWorkouts,
          ];
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
            children: [
              SectionHeader.aboveCard(l10n.reportRangeHeader, top: AppSpacing.sm),
              Gutter(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final (range, label) in chips)
                      PillChip(label: label, selected: vm.range == range, onSelected: (_) => vm.selectRange(range)),
                  ],
                ),
              ),
              if (vm.range == ReportRange.custom)
                Gutter(
                  top: AppSpacing.md,
                  child: GroupCard(
                    children: [
                      ValueTile(
                        icon: AppDuotone.calendar,
                        label: l10n.reportFromDate,
                        value: _date(vm.from),
                        onTap: () => _pickFrom(context),
                      ),
                      ValueTile(
                        icon: AppDuotone.endDate,
                        label: l10n.reportToDate,
                        value: _date(vm.to),
                        onTap: () => _pickTo(context),
                      ),
                    ],
                  ),
                ),
              // Khoảng vừa chọn đọc lỗi: vẫn chọn được khoảng khác.
              if (failed)
                Gutter(
                  top: AppSpacing.lg,
                  child: NoticeCard(
                    tone: NoticeTone.error,
                    message: l10n.reportLoadFailed,
                    actions: [OutlinedButton(onPressed: vm.load.execute, child: Text(l10n.retryAction))],
                  ),
                )
              else ...[
                const SizedBox(height: AppSpacing.sm),
                Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final n in notes) SectionNote(n)],
                  ),
                ),
                SectionHeader.aboveCard(l10n.reportContentsHeader),
                for (final c in contents) SectionNote('• $c'),
                const SizedBox(height: AppSpacing.sm),
                SectionNote(l10n.reportNoName),
                const SizedBox(height: AppSpacing.md),
                SectionNote(l10n.reportExcelHint),
                Gutter(
                  top: AppSpacing.xl,
                  child: FilledButton(
                    // Đang tạo tệp: lần bấm thêm bị bỏ qua, không làm mờ nút (Command chặn lần chạy thứ hai).
                    onPressed: () => _export(context),
                    child: BusyLabel(l10n.reportExportAction, busy: vm.exporting),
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
