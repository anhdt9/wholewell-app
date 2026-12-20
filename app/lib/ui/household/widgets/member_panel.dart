/// Phần của một tab người nhà ở màn Kho dùng chung (thiết kế kho-dung-chung): thẻ Thời gian biểu của người đó, cảnh
/// báo lịch, lịch sử uống theo ngày (sửa được ngày cũ), hồ sơ vắn tắt ở cuối.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/number_format.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../../common/timetable_groups.dart' show scheduleAmountOf;
import '../../common/ul_warning_sheet.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../view_models/member_view_model.dart';
import 'household_widgets.dart';

class MemberPanel extends StatefulWidget {
  /// [header]: phần đứng trên cùng, cuộn cùng (hàng tab người nhà).
  const MemberPanel({super.key, required this.viewModel, required this.header});

  final MemberViewModel viewModel;
  final List<Widget> header;

  @override
  State<MemberPanel> createState() => _MemberPanelState();
}

class _MemberPanelState extends State<MemberPanel> {
  MemberViewModel get _vm => widget.viewModel;

  /// Đổi một lần (hay cả ngày) ngay, rồi báo kèm Hoàn tác. [message] nhận lượng thực đã trừ hay đã trả vào kho.
  Future<void> _set(
    List<MemberDose> doses, {
    required bool taken,
    required String Function(double units) message,
  }) async {
    if (doses.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    await _vm.setTaken.execute((doses: doses, taken: taken));
    if (!mounted) return;
    final result = _vm.setTaken.result;
    _vm.setTaken.clearResult();
    if (result is! Ok<double>) {
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
      return;
    }
    AppFeedback.showSnack(
      context,
      message(result.value),
      action: SnackBarAction(
        label: l10n.undoAction,
        onPressed: () => unawaited(_vm.setTaken.execute((doses: doses, taken: !taken))),
      ),
    );
  }

  Future<void> _toggle(AppLocalizations l10n, MemberDoseRow row) {
    final taken = row.state != MemberDoseState.taken;
    final product = _vm.productOf(row.schedule.productId);
    final (_, unit) = scheduleAmountOf(l10n, row.schedule, product);
    final name = product?.name ?? '';
    return _set(
      [(schedule: row.schedule, day: _vm.day)],
      taken: taken,
      // Kho không đổi (hết hàng, hộp đã xóa) thì chỉ báo đã đổi trạng thái.
      message: (units) => switch ((taken, units > 1e-9)) {
        (true, true) => l10n.householdSnackTaken(fmt(units), unit, name),
        (true, false) => l10n.householdSnackTakenNoStock,
        (false, true) => l10n.householdSnackSkipped(fmt(units), unit, name),
        (false, false) => l10n.householdSnackSkippedNoStock,
      },
    );
  }

  Future<void> _toggleDay(AppLocalizations l10n) {
    final t = _vm.dayToggle;
    return _set(
      t.doses,
      taken: t.taken,
      message: (_) => t.taken ? l10n.householdSnackDayTaken : l10n.householdSnackDaySkipped,
    );
  }

  Future<void> _pickDay() async {
    final picked = await pickDate(
      context,
      initial: DateTime.parse(_vm.day),
      first: DateTime.parse(_vm.firstDay),
      last: clock.now(),
    );
    if (picked != null) _vm.setDay(dayKey(picked));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final member = vm.member;
    if (vm.loadFailed) {
      return ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
    }
    if (!vm.memberLoaded || member == null) {
      // Cùng khoảng đệm với lúc đã tải, để hàng tab không xô xuống khi phần dưới hiện ra.
      return ListView(padding: _padding(context), children: widget.header);
    }
    return _list(context, l10n, member);
  }

  EdgeInsets _padding(BuildContext context) =>
      const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context);

  Widget _list(BuildContext context, AppLocalizations l10n, HouseholdMember member) {
    final vm = _vm;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final profile = member.profile;
    final flags = vm.ulFlags;
    final rows = vm.rows;
    final now = clock.now();
    final profileLine = profile == null
        ? l10n.householdNoLimitsLong
        : [
            if (profile.sex == Sex.female) l10n.householdFemale else l10n.householdMale,
            l10n.householdAgeYears(profile.ageAt(now)),
            if (profile.caution) l10n.householdCautionTag,
          ].join(' · ');
    final since = fmtDayMonth(vm.firstDay, now);
    // Lịch sử uống của ngày chưa tải xong (mở tab, đổi ngày): chỉ chừa phần danh sách, phần trên giữ nguyên.
    final dayLoaded = vm.dayLoaded;
    return ListView(
      padding: _padding(context),
      children: [
        ...widget.header,
        // Trên cùng: một thẻ gồm dòng Thời gian biểu của người đó (như thẻ "Thời gian biểu của tôi" ở tab Bổ sung) và,
        // khi lịch vượt giới hạn, dòng cảnh báo màu lỗi (chủ dự án 21/12/2026: gộp một thẻ).
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(
            children: [
              ListRow(
                key: const ValueKey('member-timetable-row'),
                leading: IconBadge(AppDuotone.timetable, tone: context.dsColors.series2),
                title: l10n.householdTimetableOf(member.name),
                trailing: const Chevron(),
                onTap: () => context.pushOnce<void>(AppRoutes.householdTimetableOf(member.id)),
              ),
              if (flags.isNotEmpty)
                MemberUlRow(
                  key: const ValueKey('member-ul-row'),
                  text: l10n.householdUlLine(vm.nutrientNames(flags)),
                  onTap: () => showUlWarningSheet(
                    context,
                    flags: flags,
                    pack: vm.pack,
                    caution: profile?.caution ?? false,
                    title: l10n.householdUlTitle(member.name),
                  ),
                ),
            ],
          ),
        ),
        if (profile?.caution ?? false)
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.householdCautionNote(member.name), style: muted),
          ),
        SectionHeader.aboveCard(l10n.householdHistory),
        // Một hàng: nút cả ngày ở trái; cụm ‹ ngày › ở phải, rộng vừa chữ (chủ dự án 21/12/2026).
        Gutter(
          child: Row(
            children: [
              if (dayLoaded && vm.hasPast)
                OutlinedButton(
                  key: const ValueKey('member-day-toggle'),
                  onPressed: vm.setTaken.running || !vm.dayReady ? null : () => unawaited(_toggleDay(l10n)),
                  child: Text(vm.allSkipped ? l10n.householdDayTake : l10n.householdDaySkip),
                ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: l10n.householdPrevDay,
                      icon: const Icon(AppIcons.chevronLeft),
                      onPressed: vm.canPrev ? vm.prevDay : null,
                    ),
                    Flexible(
                      child: TextButton(
                        onPressed: _pickDay,
                        child: Text(
                          dayWithWeekdayTitle(l10n, vm.day, now),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.householdNextDay,
                      icon: const Icon(AppIcons.chevronRight),
                      onPressed: vm.canNext ? vm.nextDay : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Ngày mới chưa tải xong: giữ danh sách của ngày vừa xem, tạm không cho chạm (không nháy).
        if (!dayLoaded)
          const SizedBox.shrink()
        else if (rows.isEmpty)
          Gutter(child: Text(l10n.householdNoSchedulesDay, style: muted))
        else
          Gutter(
            child: IgnorePointer(
              ignoring: !vm.dayReady,
              child: GroupCard(children: [for (final r in rows) _row(l10n, r)]),
            ),
          ),
        if (dayLoaded && rows.isNotEmpty)
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.householdHistoryNote(member.name), style: muted),
          ),
        Gutter(
          top: AppSpacing.lg,
          child: Row(
            children: [
              MemberDot(color: member.color),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(profileLine, style: theme.textTheme.bodyLarge)),
            ],
          ),
        ),
        Gutter(
          top: AppSpacing.sm,
          child: Text(
            profile == null
                ? l10n.householdFooterNoLimits(member.name, since)
                : l10n.householdFooter(member.name, since),
            style: muted,
          ),
        ),
      ],
    );
  }

  Widget _row(AppLocalizations l10n, MemberDoseRow r) {
    final product = _vm.productOf(r.schedule.productId);
    final (amount, unit) = scheduleAmountOf(l10n, r.schedule, product);
    final time = r.schedule.anytime ? '' : '${formatMinutesHhMm(r.schedule.timeOfDay)} ';
    final title = '$time${l10n.timetableRow(product?.name ?? '', amount, unit)}';
    if (r.state == MemberDoseState.notYet) {
      return ListRow(title: title, subtitle: l10n.householdNotYet);
    }
    return CheckboxRow(
      title: title,
      // Không uống thể hiện bằng ô không tích, không cần dòng phụ (chủ dự án 21/12/2026).
      subtitle: r.state != MemberDoseState.skipped && r.outOfStock ? l10n.householdOutOfStock : null,
      value: r.state == MemberDoseState.taken,
      onChanged: (_) => unawaited(_toggle(l10n, r)),
    );
  }
}
