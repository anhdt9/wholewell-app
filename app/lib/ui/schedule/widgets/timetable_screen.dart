/// Màn Thời gian biểu uống: lịch cả ngày nhóm theo giờ, lịch đang tạm dừng, cảnh báo giới hạn và lưu ý theo lịch hôm
/// nay (đặc tả planner, đợt 1).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart' show showSaveFailedDialog;
import '../../common/schedule_pause_sheets.dart';
import '../../common/timetable_groups.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../view_models/timetable_view_model.dart';
import 'edit_schedule_screen.dart';
import 'schedule_set_dialog.dart';
import '../../core/system_bar_padding.dart';

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key, required this.viewModel});

  final TimetableViewModel viewModel;

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  late final AppLifecycleListener _lifecycle;
  final _fab = FabExtension();

  /// Đang mở một màn hay bảng con: bấm thêm không mở chồng.
  bool _opening = false;

  TimetableViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _vm.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _fab.dispose();
    super.dispose();
  }

  Future<void> _once(Future<void> Function() open) async {
    if (_opening) return;
    _opening = true;
    try {
      await open();
    } finally {
      _opening = false;
    }
  }

  /// Màn Thêm giờ, hoặc Sửa giờ [timeOfDay] vào các thứ [weekdays], của thời gian biểu [setId]; chưa xác nhận Giờ trong
  /// ngày thì xác nhận trước.
  Future<void> _openSlot([int? timeOfDay, int? setId, int weekdays = allWeekdays]) => _once(() async {
    if (timeOfDay == null && !_vm.dayTimesConfirmed) {
      final confirmed = await context.pushOnce<bool>(AppRoutes.dayTimesConfirm);
      if (confirmed != true || !mounted) return;
    }
    await context.pushOnce<void>(AppRoutes.timeSlotFor(timeOfDay: timeOfDay, setId: setId, weekdays: weekdays));
  });

  /// Màn Sửa lịch của một sản phẩm (lịch theo thứ, không giờ, hay có ngày kết thúc).
  Future<void> _editSchedule(Schedule schedule) => _once(() async {
    final edit = _vm.createEditSchedule(schedule);
    if (edit == null) return;
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditScheduleScreen(viewModel: edit)));
    } finally {
      edit.dispose();
    }
  });

  Future<void> _openPause([PausedGroup? group]) => _once(() async {
    final pause = _vm.createPause();
    try {
      if (group == null) {
        await showPauseSheet(context, pause);
      } else {
        await showPausedSheet(context, pause, group);
      }
    } finally {
      pause.dispose();
    }
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    final ready = !vm.failed && vm.loaded && vm.hasProducts;
    final sections = ready ? vm.sections : const <ScheduleSetSection>[];

    final Widget body;
    if (vm.failed) {
      body = ErrorState(message: l10n.timetableLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    } else if (!vm.loaded) {
      body = const DelayedProgress();
    } else if (!vm.hasProducts) {
      body = EmptyState(
        icon: AppDuotone.time,
        message: l10n.timetableNoProducts,
        actionLabel: l10n.supplementsAddProduct,
        onAction: () => context.pushOnce<void>(AppRoutes.addProduct),
      );
    } else if (sections.isEmpty) {
      body = EmptyState(icon: AppDuotone.time, message: l10n.setNoneYet, actionLabel: l10n.setAdd, onAction: _newSet);
    } else {
      body = _list(context, l10n, sections);
    }

    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.timetableTitle)),
      body: body,
      floatingActionButton: ready && sections.isNotEmpty
          ? ExtendedFab(extension: _fab, icon: AppIcons.add, label: l10n.setAdd, onPressed: _newSet)
          : null,
    );
  }

  /// Thời gian biểu đang chạy (nhiều nhất một) với các giờ của nó, rồi các thời gian biểu đang tắt: mỗi cái chỉ một
  /// dòng, gom vào một thẻ dưới cùng.
  Widget _list(BuildContext context, AppLocalizations l10n, List<ScheduleSetSection> sections) {
    final off = [
      for (final s in sections)
        if (!s.enabled) s,
    ];
    return NotificationListener<ScrollNotification>(
      onNotification: _fab.handle,
      child: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.fabClearance).withSystemBottom(context),
        children: [
          for (final s in sections)
            if (s.enabled) ..._runningSet(l10n, s),
          if (off.isNotEmpty)
            Gutter(
              top: off.length == sections.length ? 0 : AppSpacing.xl,
              child: GroupCard(children: [for (final s in off) _setRow(l10n, s)]),
            ),
        ],
      ),
    );
  }

  /// Thời gian biểu đang chạy: dòng đầu (tên, công tắc, menu), các giờ theo nhóm, việc thêm giờ và tạm dừng, lịch đang
  /// tạm dừng theo sản phẩm, rồi các lưu ý theo lịch hôm nay.
  List<Widget> _runningSet(AppLocalizations l10n, ScheduleSetSection section) {
    final timetable = section.timetable;
    final id = section.set.id;
    final empty = TimetableGroups.isEmpty(timetable);
    final tone = context.dsColors.series2;
    const chevron = Chevron();
    return [
      Gutter(child: GroupCard(children: [_setRow(l10n, section)])),
      TimetableGroups(
        key: ValueKey('set-$id'),
        timetable: timetable,
        productOf: _vm.productOf,
        today: _vm.today,
        onOpenSlot: (time, weekdays) => _openSlot(time, id, weekdays),
        onEditSchedule: _editSchedule,
      ),
      Gutter(
        top: AppSpacing.md,
        child: GroupCard(
          children: [
            ListRow(
              leading: IconBadge(AppDuotone.add, tone: tone),
              title: l10n.setAddTime,
              subtitle: empty ? l10n.setEmpty : null,
              trailing: chevron,
              onTap: () => _openSlot(null, id),
            ),
            if (timetable.runningProducts.isNotEmpty)
              ListRow(
                leading: IconBadge(AppDuotone.pause, tone: tone),
                title: l10n.timetablePauseEntry,
                trailing: chevron,
                onTap: _openPause,
              ),
            if (!empty)
              ListRow(
                leading: IconBadge(AppDuotone.checkCircle, tone: tone),
                title: l10n.adherenceTitle,
                trailing: chevron,
                onTap: () => context.pushOnce<void>(AppRoutes.doseAdherence),
              ),
            if (_vm.overlapCount case final n when n > 0)
              ListRow(
                leading: IconBadge(AppDuotone.list, tone: tone),
                title: l10n.timetableOverlapRow(n),
                trailing: chevron,
                onTap: () => context.pushOnce<void>(AppRoutes.supplementOverlap),
              ),
          ],
        ),
      ),
      if (timetable.paused.isNotEmpty) ...[
        SectionHeader.aboveCard(l10n.timetablePausedSection),
        Gutter(child: GroupCard(children: [for (final group in timetable.paused) _pausedRow(l10n, group)])),
      ],
      for (final n in _vm.notices)
        Gutter(
          top: AppSpacing.md,
          child: ScheduleRuleNote(
            message: n.messageVi,
            detail: scheduleNoticeDetailText(l10n, _vm.noticeDetail(n), n.timesOfDay),
          ),
        ),
    ];
  }

  /// Dòng tên của một thời gian biểu: số giờ và sản phẩm, công tắc, nút ba chấm thẳng cột mũi tên của các dòng bên dưới
  /// (chủ dự án 07/12/2026).
  Widget _setRow(AppLocalizations l10n, ScheduleSetSection section) {
    final set = section.set;
    return ListRow(
      // Đang tắt: ô trung tính.
      leading: IconBadge(AppDuotone.timetable, tone: section.enabled ? context.dsColors.series2 : null),
      title: set.name,
      subtitle: section.enabled
          ? l10n.setSummary(section.hourCount, section.productCount)
          : l10n.setSummaryOff(section.hourCount, section.productCount),
      trailingOverhang: AppSize.iconButtonInset,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: l10n.setToggleSemantics(set.name),
            child: DsSwitch(value: section.enabled, onChanged: (v) => _toggleSet(set, v)),
          ),
          RowMenuButton(
            tooltip: l10n.setMenuTooltip,
            items: [
              RowMenuItem(label: l10n.setMenuRename, onPressed: () => _renameSet(set)),
              RowMenuItem(
                label: l10n.setMenuCopy,
                onPressed: () => _newSet(copyFrom: set.id),
              ),
              RowMenuItem(label: l10n.setMenuDelete, destructive: true, onPressed: () => _deleteSet(set)),
            ],
          ),
        ],
      ),
    );
  }

  /// Tạo thời gian biểu mới (hộp thoại tên, tùy chọn sao chép).
  Future<void> _newSet({int? copyFrom}) => _once(() async {
    final input = await showNewSetDialog(context, _vm, copyFrom: copyFrom);
    if (input == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    await _vm.createSet.execute(input);
    if (!mounted) return;
    final ok = _vm.createSet.result is Ok<int>;
    _vm.createSet.clearResult();
    if (ok) {
      AppFeedback.showSnack(context, l10n.setCreated(input.name));
    } else {
      await showSaveFailedDialog(context);
    }
  });

  Future<void> _renameSet(ScheduleSet set) => _once(() async {
    final name = await showRenameSetDialog(context, _vm, id: set.id);
    if (name == null || name == set.name || !mounted) return;
    await _vm.renameSet.execute((id: set.id, name: name));
    if (!mounted) return;
    final failed = _vm.renameSet.error;
    _vm.renameSet.clearResult();
    if (failed) await showSaveFailedDialog(context);
  });

  Future<void> _toggleSet(ScheduleSet set, bool enabled) => _once(() async {
    final l10n = AppLocalizations.of(context);
    // Chỉ một thời gian biểu chạy: bật cái này thì cái đang chạy tắt; thông báo nói rõ.
    final replaced = enabled ? _vm.runningSet : null;
    await _vm.toggleSet.execute((id: set.id, enabled: enabled));
    if (!mounted) return;
    final failed = _vm.toggleSet.error;
    _vm.toggleSet.clearResult();
    if (failed) {
      AppFeedback.showSnack(context, l10n.saveFailedSnack);
    } else if (!enabled) {
      AppFeedback.showSnack(context, l10n.setEnabledOff(set.name));
    } else {
      AppFeedback.showSnack(
        context,
        replaced == null ? l10n.setEnabledOn(set.name) : l10n.setEnabledOnReplacing(set.name, replaced.name),
      );
    }
  });

  Future<void> _deleteSet(ScheduleSet set) => _once(() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.setDeleteTitle(set.name),
      message: l10n.setDeleteBody,
      confirmLabel: l10n.setDeleteAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _vm.deleteSet.execute(set.id);
    if (!mounted) return;
    final result = _vm.deleteSet.result;
    _vm.deleteSet.clearResult();
    if (result is! Ok<ScheduleSetDeletion>) {
      await showSaveFailedDialog(context);
      return;
    }
    final deletion = result.value;
    AppFeedback.showSnack(
      context,
      l10n.setDeleted(set.name),
      action: SnackBarAction(label: l10n.setUndo, onPressed: () => unawaited(_vm.undoDeleteSet.execute(deletion))),
    );
  });

  (String, String) _amountOf(AppLocalizations l10n, Schedule s) =>
      scheduleAmountOf(l10n, s, _vm.productOf(s.productId));

  Widget _pausedRow(AppLocalizations l10n, PausedGroup group) => ListRow(
    leading: const IconBadge(AppDuotone.paused),
    title: _vm.productOf(group.productId)?.name ?? '',
    subtitleWidget: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in group.schedules)
          Text(() {
            final (amount, unit) = _amountOf(l10n, s);
            return l10n.timetablePausedRow(formatMinutesHhMm(s.timeOfDay), amount, unit);
          }()),
        Text(resumeFromText(l10n, group.resumeDay)),
      ],
    ),
    trailing: const Chevron(),
    onTap: () => _openPause(group),
  );
}
