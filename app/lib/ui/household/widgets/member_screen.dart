/// Màn một người nhà (thiết kế kho-dung-chung): hồ sơ vắn tắt, cảnh báo lịch, lịch sử uống theo ngày (sửa được ngày
/// cũ), lối vào thời gian biểu.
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

class MemberScreen extends StatefulWidget {
  const MemberScreen({super.key, required this.viewModel});

  final MemberViewModel viewModel;

  @override
  State<MemberScreen> createState() => _MemberScreenState();
}

class _MemberScreenState extends State<MemberScreen> {
  /// Đã thấy người nhà: mất đi (vừa xóa) thì đóng màn.
  bool _seen = false;
  bool _closing = false;

  MemberViewModel get _vm => widget.viewModel;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Quay lại app vào ngày khác: chuyển sang ngày mới.
    _lifecycle = AppLifecycleListener(onResume: _vm.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _closeIfGone() {
    if (_vm.member != null) {
      _seen = true;
      return;
    }
    if (!_seen || _closing || !_vm.loaded) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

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

  Future<void> _delete(AppLocalizations l10n, HouseholdMember m) async {
    final ok = await showConfirmDialog(
      context,
      title: l10n.householdDeleteTitle(m.name),
      message: l10n.householdDeleteBody(m.name),
      confirmLabel: l10n.deleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _vm.delete.execute();
    if (!mounted) return;
    if (_vm.delete.result is! Ok) {
      await showSaveFailedDialog(context);
      return;
    }
    AppFeedback.showSnack(context, l10n.householdDeleted(m.name));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    _closeIfGone();
    final member = vm.member;
    final Widget body;
    if (vm.loadFailed) {
      body = ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
    } else if (!vm.loaded || member == null) {
      body = const DelayedProgress();
    } else {
      body = _list(context, l10n, member);
    }
    return Scaffold(
      appBar: DsAppBar(
        title: Text(member?.name ?? ''),
        actions: [
          if (member != null)
            RowMenuButton(
              tooltip: l10n.householdMenuTooltip,
              items: [
                RowMenuItem(
                  label: l10n.householdMenuEdit,
                  onPressed: () => context.pushOnce<void>(AppRoutes.householdEdit(member.id)),
                ),
                RowMenuItem(
                  label: l10n.householdMenuDelete,
                  destructive: true,
                  onPressed: () => unawaited(_delete(l10n, member)),
                ),
              ],
            ),
        ],
      ),
      body: body,
    );
  }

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
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl).withSystemBottom(context),
      children: [
        Gutter(
          child: Row(
            children: [
              MemberDot(color: member.color),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(profileLine, style: theme.textTheme.bodyLarge)),
            ],
          ),
        ),
        if (flags.isNotEmpty)
          Gutter(
            top: AppSpacing.md,
            child: NoticeCard(
              tone: NoticeTone.error,
              icon: AppDuotone.warning,
              message: l10n.householdUlCard(member.name, vm.nutrientNames(flags)),
              trailing: const Chevron(),
              onTap: () => showUlWarningSheet(
                context,
                flags: flags,
                pack: vm.pack,
                caution: profile?.caution ?? false,
                title: l10n.householdUlTitle(member.name),
              ),
            ),
          ),
        if (profile?.caution ?? false)
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.householdCautionNote(member.name), style: muted),
          ),
        SectionHeader.aboveCard(l10n.householdHistory),
        Gutter(
          child: Row(
            children: [
              IconButton(
                tooltip: l10n.householdPrevDay,
                icon: const Icon(AppIcons.chevronLeft),
                onPressed: vm.canPrev ? vm.prevDay : null,
              ),
              Expanded(
                child: Center(
                  child: TextButton(
                    onPressed: _pickDay,
                    child: Text(dayWithWeekdayTitle(l10n, vm.day, now), maxLines: 1, overflow: TextOverflow.ellipsis),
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
        if (rows.isEmpty)
          Gutter(child: Text(l10n.householdNoSchedulesDay, style: muted))
        else
          Gutter(child: GroupCard(children: [for (final r in rows) _row(l10n, r)])),
        if (rows.isNotEmpty)
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.householdHistoryNote(member.name), style: muted),
          ),
        if (vm.hasPast)
          Gutter(
            top: AppSpacing.sm,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: vm.setTaken.running ? null : () => unawaited(_toggleDay(l10n)),
                child: Text(vm.allSkipped ? l10n.householdDayTake : l10n.householdDaySkip),
              ),
            ),
          ),
        Gutter(
          top: AppSpacing.md,
          child: GroupCard(
            children: [
              ListRow(
                leading: IconBadge(AppDuotone.timetable, tone: context.dsColors.series2),
                title: l10n.householdEditTimetableOf(member.name),
                trailing: const Chevron(),
                onTap: () => context.pushOnce<void>(AppRoutes.householdTimetableFor(focus: member.id)),
              ),
            ],
          ),
        ),
        Gutter(
          top: AppSpacing.md,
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
      subtitle: r.state == MemberDoseState.skipped
          ? l10n.householdSkipped
          : r.outOfStock
          ? l10n.householdOutOfStock
          : null,
      value: r.state == MemberDoseState.taken,
      onChanged: (_) => unawaited(_toggle(l10n, r)),
    );
  }
}
