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
import 'time_slot_screen.dart';
import '../../core/system_bar_padding.dart';

/// Đệm quanh biểu tượng ba chấm 24 dp để nút đúng cỡ nút biểu tượng [AppSize.iconButton].
const double _menuButtonPadding = (AppSize.iconButton - 24) / 2;

/// Lề phải của dòng tên thời gian biểu: tâm nút ba chấm cách mép như tâm biểu tượng 24 dp cuối dòng (lề 16).
const double _menuEndPadding = AppSpacing.lg + 24 / 2 - AppSize.iconButton / 2;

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
    if (!_vm.dayTimesConfirmed) {
      final confirmed = await context.pushOnce<bool>(AppRoutes.dayTimesConfirm);
      if (confirmed != true || !mounted) return;
    }
    final slot = _vm.createSlot(timeOfDay, setId, weekdays);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TimeSlotScreen(viewModel: slot)));
    } finally {
      slot.dispose();
    }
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
        icon: Symbols.schedule,
        message: l10n.timetableNoProducts,
        actionLabel: l10n.supplementsAddProduct,
        onAction: () => context.pushOnce<void>(AppRoutes.addProduct),
      );
    } else if (sections.isEmpty) {
      body = EmptyState(icon: Symbols.schedule, message: l10n.setNoneYet, actionLabel: l10n.setAdd, onAction: _newSet);
    } else {
      body = _list(context, l10n, sections);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.timetableTitle)),
      body: body,
      floatingActionButton: ready && sections.isNotEmpty
          ? ExtendedFab(extension: _fab, icon: Symbols.add, label: l10n.setAdd, onPressed: _newSet)
          : null,
    );
  }

  Widget _list(BuildContext context, AppLocalizations l10n, List<ScheduleSetSection> sections) =>
      NotificationListener<ScrollNotification>(
        onNotification: _fab.handle,
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.fabClearance).withSystemBottom(context),
          children: [
            for (final (i, section) in sections.indexed) ..._setSection(context, l10n, section, first: i == 0),
          ],
        ),
      );

  /// Một thời gian biểu, gom thành một phân đoạn riêng: dòng đầu (tên, công tắc, menu), rồi các giờ của nó, nút "Thêm
  /// giờ", lịch đang tạm dừng theo sản phẩm, nút "Tạm dừng…" và các lưu ý theo lịch hôm nay. Chỉ thời gian biểu đang chạy
  /// có nội dung; cái đang tắt chỉ còn dòng đầu.
  List<Widget> _setSection(
    BuildContext context,
    AppLocalizations l10n,
    ScheduleSetSection section, {
    required bool first,
  }) {
    final timetable = section.timetable;
    final id = section.set.id;
    final shown =
        timetable.slots.isNotEmpty ||
        timetable.weekly.isNotEmpty ||
        timetable.anytime.isNotEmpty ||
        timetable.onlyToday.isNotEmpty;
    return [
      if (!first) const Divider(height: AppSpacing.lg),
      _setHeader(context, l10n, section),
      if (section.enabled) ...[
        if (!shown) Gutter(bottom: AppSpacing.sm, child: Text(l10n.setEmpty)),
        if (timetable.slots.isNotEmpty) _foldHeader(l10n.timetableDaily, '$id:daily'),
        if (!_folded.contains('$id:daily'))
          ..._divided([for (final slot in timetable.slots) _slotRow(context, l10n, slot, id)]),
        if (timetable.weekly.isNotEmpty) _foldHeader(l10n.timetableWeekly, '$id:weekly'),
        if (!_folded.contains('$id:weekly'))
          ..._divided([
            for (final slot in timetable.weekly)
              _slotRow(context, l10n, (timeOfDay: slot.timeOfDay!, rows: slot.rows), id, weekdays: slot.weekdays),
          ]),
        if (timetable.anytime.isNotEmpty) SectionHeader(l10n.timetableAnytime),
        ..._divided([for (final slot in timetable.anytime) _anytimeBlock(context, l10n, slot)]),
        if (timetable.onlyToday.isNotEmpty) SectionHeader(l10n.scheduleOnlyToday),
        ..._divided([
          for (final time in {for (final r in timetable.onlyToday) r.schedule.timeOfDay})
            _slotRow(context, l10n, (
              timeOfDay: time,
              rows: [
                for (final r in timetable.onlyToday)
                  if (r.schedule.timeOfDay == time) r,
              ],
            ), id),
        ]),
        Gutter(
          top: AppSpacing.md,
          bottom: AppSpacing.sm,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              onPressed: () => _openSlot(null, id),
              icon: const Icon(Symbols.add),
              label: Text(l10n.setAddTime),
            ),
          ),
        ),
        if (timetable.paused.isNotEmpty) SectionHeader(l10n.timetablePausedSection),
        for (final group in timetable.paused) _pausedTile(l10n, group),
        if (timetable.runningProducts.isNotEmpty)
          ListTile(
            leading: const Icon(Symbols.pause),
            title: Text(l10n.timetablePauseEntry),
            trailing: const Icon(Symbols.chevron_right),
            onTap: _openPause,
          ),
        for (final n in _vm.notices)
          Gutter(
            top: AppSpacing.sm,
            child: ScheduleRuleNote(
              message: n.messageVi,
              detail: scheduleNoticeDetailText(l10n, _vm.noticeDetail(n), n.timesOfDay),
            ),
          ),
      ],
    ];
  }

  /// Các dòng của một nhóm, ngăn nhau bằng đường kẻ mảnh (không viền thẻ; chủ dự án 07/12/2026).
  List<Widget> _divided(List<Widget> rows) => [
    for (final (i, row) in rows.indexed) ...[
      if (i > 0) const Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg),
      row,
    ],
  ];

  /// Tiêu đề nhóm Mỗi ngày, Theo thứ: chạm gập hoặc mở các dòng của nhóm ([key] là mã nhóm trong [_folded]).
  Widget _foldHeader(String title, String key) {
    final folded = _folded.contains(key);
    return Semantics(
      expanded: !folded,
      child: InkWell(
        onTap: () => setState(() => folded ? _folded.remove(key) : _folded.add(key)),
        child: SectionHeader(title, trailing: Icon(folded ? Symbols.expand_more : Symbols.expand_less)),
      ),
    );
  }

  Widget _setHeader(BuildContext context, AppLocalizations l10n, ScheduleSetSection section) {
    final set = section.set;
    final theme = Theme.of(context);
    final summary = section.enabled
        ? l10n.setSummary(section.hourCount, section.productCount)
        : l10n.setSummaryOff(section.hourCount, section.productCount);
    // Nút ba chấm cỡ nút biểu tượng, biểu tượng 24 dp nằm giữa: lề phải [_menuEndPadding] thì tâm ba chấm thẳng cột với
    // mũi tên gập nhóm và mũi tên của các dòng giờ bên dưới (chủ dự án 07/12/2026).
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: _menuEndPadding),
      title: Text(set.name, style: theme.textTheme.titleMedium),
      subtitle: Text(summary),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: l10n.setToggleSemantics(set.name),
            child: Switch(value: section.enabled, onChanged: (v) => _toggleSet(set, v)),
          ),
          PopupMenuButton<_SetAction>(
            padding: const EdgeInsets.all(_menuButtonPadding),
            tooltip: l10n.setMenuTooltip,
            onSelected: (a) => switch (a) {
              _SetAction.rename => _renameSet(set),
              _SetAction.copy => _newSet(copyFrom: set.id),
              _SetAction.delete => _deleteSet(set),
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: _SetAction.rename, child: Text(l10n.setMenuRename)),
              PopupMenuItem(value: _SetAction.copy, child: Text(l10n.setMenuCopy)),
              PopupMenuItem(
                value: _SetAction.delete,
                child: Text(l10n.setMenuDelete, style: TextStyle(color: theme.colorScheme.error)),
              ),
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

  /// Dòng ghi chú của một lịch: ngày kết thúc, nhắc giờ của lịch không giờ, đổi từ ngày mai.
  List<Widget> _notes(AppLocalizations l10n, TimetableRow row, TextStyle? muted, {bool remind = true}) {
    final s = row.schedule;
    return [
      if (s.validTo != null && row.state == ScheduleRowState.current)
        Text(l10n.scheduleUntil(fmtDayMonth(_previousDay(s.validTo!), clock.now())), style: muted),
      if (remind && s.anytime && s.remind) Text(l10n.timetableRemindAt(formatMinutesHhMm(s.timeOfDay)), style: muted),
      if (row.state == ScheduleRowState.untilToday) Text(l10n.productScheduleUntilToday, style: muted),
      if (row.state == ScheduleRowState.fromTomorrow) Text(l10n.productScheduleFromTomorrow, style: muted),
    ];
  }

  static String _previousDay(String day) {
    final p = day.split('-').map(int.parse).toList();
    return dayKey(DateTime(p[0], p[1], p[2] - 1));
  }

  /// Khối lịch không giờ cố định (một khối cho mỗi nhóm thứ): tiêu đề, rồi mỗi dòng sản phẩm chạm được để sửa lịch đó ở
  /// màn Sửa lịch, vì màn Sửa giờ chỉ dành cho lịch có giờ.
  Widget _anytimeBlock(BuildContext context, AppLocalizations l10n, KindSlot slot) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final title = l10n.timetableAnytimeDays(weekdaysSummary(l10n, slot.weekdays));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
          child: Text(title, style: tabularNumberStyle(theme.textTheme.titleMedium)),
        ),
        for (final row in slot.rows)
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text(() {
              final (amount, unit) = _amountOf(l10n, row.schedule);
              return l10n.timetableRow(_vm.productOf(row.schedule.productId)?.name ?? '', amount, unit);
            }()),
            subtitle: _notes(l10n, row, muted).isEmpty
                ? null
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: _notes(l10n, row, muted)),
            trailing: canEditSchedule(row, _vm.today) ? const Icon(Symbols.chevron_right) : null,
            onTap: canEditSchedule(row, _vm.today) ? () => _editSchedule(row.schedule) : null,
          ),
      ],
    );
  }

  /// Dòng một giờ, phẳng, không viền: giờ (các thứ nối thêm bằng chữ nhạt nếu không phải mỗi ngày) và các dòng sản phẩm
  /// bên dưới; chạm cả dòng mở Sửa giờ của đúng giờ và thứ đó. Mỗi ngày và Theo thứ dùng chung bố cục (chủ dự án
  /// 07/12/2026).
  Widget _slotRow(BuildContext context, AppLocalizations l10n, TimeSlot slot, int setId, {int weekdays = allWeekdays}) {
    final theme = Theme.of(context);
    final time = formatMinutesHhMm(slot.timeOfDay);
    final title = weekdays == allWeekdays ? time : l10n.timetableWeeklyCard(time, weekdaysSummary(l10n, weekdays));
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    // Giờ chỉ còn lịch đến hết hôm nay thì không sửa được nữa.
    final editable = slot.rows.any(isEditableRow);
    return ListTile(
      visualDensity: VisualDensity.compact,
      minVerticalPadding: AppSpacing.sm,
      title: Text.rich(
        TextSpan(
          text: time,
          children: [
            if (title.length > time.length)
              TextSpan(
                text: title.substring(time.length),
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
          ],
        ),
        style: tabularNumberStyle(theme.textTheme.titleMedium),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (:schedule, :state) in slot.rows) ...[
            Text(() {
              final (amount, unit) = _amountOf(l10n, schedule);
              return l10n.timetableRow(_vm.productOf(schedule.productId)?.name ?? '', amount, unit);
            }()),
            ..._notes(l10n, (schedule: schedule, state: state), muted, remind: false),
          ],
        ],
      ),
      trailing: editable ? const Icon(Symbols.chevron_right) : null,
      onTap: editable ? () => _openSlot(slot.timeOfDay, setId, weekdays) : null,
    );
  }

  Widget _pausedTile(AppLocalizations l10n, PausedGroup group) => ListTile(
    leading: const Icon(Symbols.pause_circle),
    title: Text(_vm.productOf(group.productId)?.name ?? ''),
    subtitle: Column(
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
    trailing: const Icon(Symbols.chevron_right),
    onTap: () => _openPause(group),
  );
}

/// Việc trong menu của một thời gian biểu.
enum _SetAction { rename, copy, delete }
