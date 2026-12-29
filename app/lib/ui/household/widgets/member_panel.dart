/// Phần của một tab người nhà ở màn Kho dùng chung (thiết kế kho-dung-chung, bố cục A 21/12/2026): thẻ trên gồm hồ sơ,
/// thời gian biểu và cảnh báo lịch; thẻ lịch sử uống theo ngày (sửa được ngày cũ); một ghi chú ở cuối.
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
        (true, false) when _vm.hasNoBoxes(row.schedule.productId) => l10n.householdSnackTakenNoBoxes,
        (true, false) => l10n.householdSnackTakenNoStock,
        (false, true) => l10n.householdSnackSkipped(fmt(units), unit, name),
        (false, false) => l10n.householdSnackSkippedNoStock,
      },
    );
  }

  Future<void> _toggleDay(AppLocalizations l10n) {
    final t = _vm.dayToggle;
    // Còn lần chưa tới giờ: nút chỉ đổi các lần đã qua, báo đúng số lần và giờ còn giữ thay vì "cả ngày" (rà soát luồng
    // 21/12/2026, mục 7).
    final upcoming = [
      for (final time in _vm.upcomingTimes) time == null ? l10n.timetableAnytimeCard : formatMinutesHhMm(time),
    ].join(', ');
    final count = t.doses.length;
    return _set(
      t.doses,
      taken: t.taken,
      message: (_) => switch ((t.taken, upcoming.isEmpty)) {
        (true, true) => l10n.householdSnackDayTaken,
        (false, true) => l10n.householdSnackDaySkipped,
        (true, false) => l10n.householdSnackPastTaken(count, upcoming),
        (false, false) => l10n.householdSnackPastSkipped(count, upcoming),
      },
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
    final ds = context.dsColors;
    final muted = context.noteText;
    final profile = member.profile;
    final flags = vm.ulFlags;
    final rows = vm.rows;
    final deleted = vm.deletedProductDoses;
    final now = clock.now();
    final profileLine = profile == null
        ? l10n.householdNoLimitsLong
        : [
            if (profile.sex == Sex.female) l10n.householdFemale else l10n.householdMale,
            l10n.householdAgeYears(profile.ageAt(now)),
            if (profile.caution) l10n.householdCautionTag,
          ].join(' · ');
    final counts = vm.timetableCounts;
    final since = fmtDayMonth(vm.firstDay, now);
    // Lịch sử uống của ngày chưa tải xong (mở tab, đổi ngày): chỉ chừa phần danh sách, phần trên giữ nguyên.
    final dayLoaded = vm.dayLoaded;
    final showDayToggle = dayLoaded && vm.hasPast;
    return ListView(
      padding: _padding(context),
      children: [
        ...widget.header,
        // Thẻ trên cùng (chủ dự án 21/12/2026, bố cục A): hồ sơ (chạm để sửa), thời gian biểu, cảnh báo lịch.
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(
            children: [
              ListRow(
                key: const ValueKey('member-profile-row'),
                leading: MemberDot(color: member.color),
                title: member.name,
                subtitle: profileLine,
                trailing: const Chevron(),
                onTap: () => context.pushOnce<void>(AppRoutes.householdEdit(member.id)),
              ),
              ListRow(
                key: const ValueKey('member-timetable-row'),
                leading: IconBadge(AppDuotone.timetable, tone: ds.series2),
                title: l10n.householdTimetableRow,
                subtitle: counts.hours == 0
                    ? l10n.householdNoTimes
                    : l10n.householdBlockSummary(counts.hours, counts.products),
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
        // Cụm ‹ ngày › nằm ở đuôi tiêu đề nhóm, rộng vừa chữ.
        SectionHeader.aboveCard(
          l10n.householdHistory,
          key: const ValueKey('member-history-header'),
          trailing: DayStepper(
            previousTooltip: l10n.householdPrevDay,
            nextTooltip: l10n.householdNextDay,
            onPrevious: vm.canPrev ? vm.prevDay : null,
            onNext: vm.canNext ? vm.nextDay : null,
            label: dayWithWeekdayTitle(l10n, vm.day, now),
            labelKey: const ValueKey('member-day'),
            onLabelTap: _pickDay,
            compact: true,
          ),
        ),
        // Ngày mới chưa tải xong: giữ danh sách của ngày vừa xem, tạm không cho chạm (không nháy).
        if (!dayLoaded)
          const SizedBox.shrink()
        else if (rows.isEmpty && deleted.isEmpty)
          Gutter(child: Text(l10n.householdNoSchedulesDay, style: muted))
        else
          Gutter(
            child: IgnorePointer(
              ignoring: !vm.dayReady,
              child: GroupCard(
                key: const ValueKey('member-history-card'),
                dividerInset: GroupCard.textRowTextInset,
                children: [
                  for (final r in rows) _row(l10n, r),
                  for (final d in deleted)
                    TimedCheckRow(
                      time: formatMinutesHhMm(d.at.hour * 60 + d.at.minute),
                      title: d.name ?? '',
                      subtitle: l10n.scheduleNoticeDeletedProduct,
                      value: true,
                      onChanged: null,
                    ),
                  // Dòng cuối thẻ: đánh dấu cả ngày (chỉ các lần đã qua giờ).
                  if (showDayToggle)
                    ListRow(
                      key: const ValueKey('member-day-toggle'),
                      leading: IconBadge(vm.allSkipped ? AppDuotone.checkCircle : AppDuotone.endDate, tone: ds.brand),
                      // Còn lần chưa tới giờ thì nút chỉ đổi các lần đã qua: không gọi là "cả ngày".
                      title: switch ((vm.allSkipped, vm.upcomingTimes.isEmpty)) {
                        (true, true) => l10n.householdDayTake,
                        (false, true) => l10n.householdDaySkip,
                        (true, false) => l10n.householdPastTake,
                        (false, false) => l10n.householdPastSkip,
                      },
                      enabled: !vm.setTaken.running && vm.dayReady,
                      onTap: () => unawaited(_toggleDay(l10n)),
                    ),
                ],
              ),
            ),
          ),
        // Một ghi chú duy nhất ở cuối (gộp ghi chú lịch sử uống và chữ phụ cuối màn).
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
    final notYet = r.state == MemberDoseState.notYet;
    final subtitle = [
      '$amount $unit',
      if (r.schedule.anytime) l10n.timetableAnytimeCard,
      if (notYet)
        l10n.householdNotYet
      // Không uống thể hiện bằng ô không tích, không cần dòng phụ (chủ dự án 21/12/2026).
      else if (r.state != MemberDoseState.skipped && r.outOfStock)
        _vm.hasNoBoxes(r.schedule.productId) ? l10n.householdNoBoxes : l10n.householdOutOfStock,
    ].join(' · ');
    return TimedCheckRow(
      time: r.schedule.anytime ? '' : formatMinutesHhMm(r.schedule.timeOfDay),
      title: product?.name ?? '',
      subtitle: subtitle,
      value: r.state == MemberDoseState.taken,
      onChanged: notYet ? null : (_) => unawaited(_toggle(l10n, r)),
    );
  }
}
