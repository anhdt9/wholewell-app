/// Màn Thời gian biểu uống: lịch cả ngày nhóm theo giờ, lịch đang tạm dừng, cảnh báo giới hạn và lưu ý theo lịch hôm
/// nay (đặc tả planner, đợt 1).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart' show showSaveFailedDialog;
import '../../common/schedule_pause_sheets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../labels.dart';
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

  /// Các nhóm đang gập (`mã thời gian biểu:nhóm`); mặc định mở hết, chỉ nhớ khi còn ở màn này.
  final _folded = <String>{};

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
    final empty =
        timetable.slots.isEmpty && timetable.weekly.isEmpty && timetable.anytime.isEmpty && timetable.onlyToday.isEmpty;
    final tone = context.dsColors.series2;
    const chevron = Chevron();
    return [
      Gutter(child: GroupCard(children: [_setRow(l10n, section)])),
      if (timetable.slots.isNotEmpty)
        ..._foldable('$id:daily', l10n.timetableDaily, [for (final slot in timetable.slots) _slotRow(l10n, slot, id)]),
      if (timetable.weekly.isNotEmpty)
        ..._foldable('$id:weekly', l10n.timetableWeekly, [
          for (final slot in timetable.weekly)
            _slotRow(l10n, (timeOfDay: slot.timeOfDay!, rows: slot.rows), id, weekdays: slot.weekdays),
        ]),
      if (timetable.anytime.isNotEmpty) ...[
        SectionHeader.aboveCard(l10n.timetableAnytime),
        _rows([
          for (final slot in timetable.anytime)
            for (final row in slot.rows) _anytimeRow(l10n, slot.weekdays, row),
        ]),
      ],
      if (timetable.onlyToday.isNotEmpty) ...[
        SectionHeader.aboveCard(l10n.scheduleOnlyToday),
        _rows([
          for (final time in {for (final r in timetable.onlyToday) r.schedule.timeOfDay})
            _slotRow(l10n, (
              timeOfDay: time,
              rows: [
                for (final r in timetable.onlyToday)
                  if (r.schedule.timeOfDay == time) r,
              ],
            ), id),
        ]),
      ],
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

  /// Các dòng không có đầu dòng, trong một thẻ nhóm.
  Widget _rows(List<Widget> children) => Gutter(
    child: GroupCard(dividerInset: GroupCard.textRowTextInset, children: children),
  );

  /// Nhóm Mỗi ngày, Theo thứ: chạm tiêu đề để gập hoặc mở các dòng ([key] là mã nhóm trong [_folded]).
  List<Widget> _foldable(String key, String title, List<Widget> rows) {
    final folded = _folded.contains(key);
    return [
      SectionHeader.aboveCard(
        title,
        expanded: !folded,
        onTap: () => setState(() => folded ? _folded.remove(key) : _folded.add(key)),
      ),
      if (!folded) _rows(rows),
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

  /// Lượng mỗi lần của [s] theo đơn vị của sản phẩm: (số, đơn vị).
  (String, String) _amountOf(AppLocalizations l10n, Schedule s) {
    final product = _vm.productOf(s.productId);
    if (product == null) return (fmt(s.servings), '');
    return (fmt(doseUnits(s.servings, product.unitsPerServing)), l10n.countUnit(product.countUnit));
  }

  /// "Magie 250 mg · 1 viên".
  String _productText(AppLocalizations l10n, Schedule s) {
    final (amount, unit) = _amountOf(l10n, s);
    return l10n.timetableRow(_vm.productOf(s.productId)?.name ?? '', amount, unit);
  }

  /// Dòng ghi chú của một lịch: ngày kết thúc, nhắc giờ của lịch không giờ, đổi từ ngày mai.
  List<Widget> _notes(AppLocalizations l10n, TimetableRow row, {bool remind = true}) {
    final s = row.schedule;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return [
      if (row.state == ScheduleRowState.notStarted) Text(startsFromText(l10n, s.validFrom), style: muted),
      if (s.validTo != null && _endIsAhead(row.state))
        Text(l10n.scheduleUntil(fmtDayMonth(_previousDay(s.validTo!), clock.now())), style: muted),
      if (remind && s.anytime && s.remind) Text(l10n.timetableRemindAt(formatMinutesHhMm(s.timeOfDay)), style: muted),
      if (row.state == ScheduleRowState.untilToday) Text(l10n.productScheduleUntilToday, style: muted),
      if (row.state == ScheduleRowState.fromTomorrow) Text(l10n.productScheduleFromTomorrow, style: muted),
    ];
  }

  /// Lịch còn chạy tới ngày kết thúc xa: ghi thêm "Đến hết".
  static bool _endIsAhead(ScheduleRowState state) =>
      state == ScheduleRowState.current ||
      state == ScheduleRowState.fromTomorrow ||
      state == ScheduleRowState.notStarted;

  static String _previousDay(String day) {
    final p = day.split('-').map(int.parse).toList();
    return dayKey(DateTime(p[0], p[1], p[2] - 1));
  }

  /// Dòng một lịch không giờ cố định: sản phẩm, các thứ, ghi chú; chạm mở Sửa lịch của lịch đó, vì màn Sửa giờ chỉ dành
  /// cho lịch có giờ.
  Widget _anytimeRow(AppLocalizations l10n, int weekdays, TimetableRow row) {
    final editable = canEditSchedule(row, _vm.today);
    return ListRow(
      title: _productText(l10n, row.schedule),
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(l10n.timetableAnytimeDays(weekdaysSummary(l10n, weekdays))), ..._notes(l10n, row)],
      ),
      trailing: editable ? const Chevron() : null,
      onTap: editable ? () => _editSchedule(row.schedule) : null,
    );
  }

  /// Dòng một giờ: giờ (kèm các thứ nếu không phải mỗi ngày), bên dưới là các sản phẩm của giờ đó; chạm cả dòng mở Sửa
  /// giờ của đúng giờ và thứ đó. Mỗi ngày và Theo thứ dùng chung bố cục (chủ dự án 07/12/2026).
  Widget _slotRow(AppLocalizations l10n, TimeSlot slot, int setId, {int weekdays = allWeekdays}) {
    final time = formatMinutesHhMm(slot.timeOfDay);
    // Giờ chỉ còn lịch đến hết hôm nay thì không sửa được nữa.
    final editable = slot.rows.any(isEditableRow);
    return ListRow(
      title: weekdays == allWeekdays ? time : l10n.timetableWeeklyCard(time, weekdaysSummary(l10n, weekdays)),
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in slot.rows) ...[Text(_productText(l10n, row.schedule)), ..._notes(l10n, row, remind: false)],
        ],
      ),
      trailing: editable ? const Chevron() : null,
      onTap: editable ? () => _openSlot(slot.timeOfDay, setId, weekdays) : null,
    );
  }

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
