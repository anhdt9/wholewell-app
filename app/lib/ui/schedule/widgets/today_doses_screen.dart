/// Màn Lần uống hôm nay: dòng thời gian theo giờ uống (giờ, dấu trạng thái, đường nối), mỗi lần uống một dòng với nút
/// theo trạng thái (đặc tả ui-dong-bo).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/timetable.dart' show isOnlyToday;
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/schedule_pause_sheets.dart' show resumeDayText;
import '../../common/schedule_ul_card.dart';
import '../../core/date_time_format.dart';
import '../../core/text_measure.dart';
import '../../labels.dart';
import '../view_models/today_doses_view_model.dart';
import 'scheduled_dose_flow.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';

/// Lề trên dưới của dòng lần uống: đệm dọc của dòng danh sách (dòng hai hàng cao 56 dp, thiết kế dai-tu-giao-dien). Cột giờ
/// bắt đầu cùng mức, nên dòng đặt cao tối thiểu 0 để [ListTile] không tự canh giữa chữ.
const _rowTop = AppSpacing.sm;
const _rowPadding = EdgeInsetsDirectional.only(start: AppSpacing.md, end: AppSpacing.lg);

/// Cỡ dấu trạng thái (bằng cao một dòng phụ 13/18), cũng là bề rộng tối thiểu của cột giờ.
const _dotSize = 18.0;

class TodayDosesScreen extends StatefulWidget {
  const TodayDosesScreen({super.key, required this.viewModel, this.initialTime});

  final TodayDosesViewModel viewModel;

  /// Giờ uống (phút trong ngày) cần thấy ngay khi mở, vd. từ thẻ lần uống trên Hôm nay: màn cuộn để khung giờ đó ở đầu
  /// vùng nhìn (rà soát UX 09/12/2026, U2). Giờ không còn trong lịch hôm nay thì mở ở đầu như thường.
  final int? initialTime;

  @override
  State<TodayDosesScreen> createState() => _TodayDosesScreenState();
}

class _TodayDosesScreenState extends State<TodayDosesScreen> {
  // App trở lại thì làm mới theo giờ hiện tại (rà soát 03/12, L1).
  late final AppLifecycleListener _lifecycle;

  TodayDosesViewModel get viewModel => widget.viewModel;

  /// Khung giờ [TodayDosesScreen.initialTime]; cuộn tới một lần, khi danh sách đầu tiên có giờ đó.
  final _initialSlotKey = GlobalKey();
  bool _scrolledToInitial = false;

  void _scrollToInitialSlot() {
    _scrolledToInitial = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final slot = _initialSlotKey.currentContext;
      if (slot != null && slot.mounted) Scrollable.ensureVisible(slot);
    });
  }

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
      appBar: AppBar(
        title: Text(l10n.todayDosesTitle),
        actions: [
          IconButton(
            tooltip: l10n.timetableTitle,
            icon: const Icon(Symbols.calendar_clock),
            onPressed: () => unawaited(context.pushOnce<void>(AppRoutes.timetable)),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.loadFailed) {
            return ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad);
          }
          if (!vm.loaded) return const DelayedProgress();
          if (vm.schedules.isEmpty) {
            if (vm.hasNoProducts) {
              return EmptyState(
                icon: Symbols.schedule,
                message: l10n.todayDosesEmpty,
                actionLabel: l10n.supplementsAddProduct,
                onAction: () => unawaited(context.pushOnce<void>(AppRoutes.addProduct)),
              );
            }
            if (vm.noneRunning) {
              return EmptyState(
                icon: Symbols.schedule,
                message: l10n.setNoneRunning,
                actionLabel: l10n.timetableOpen,
                onAction: () => unawaited(context.pushOnce<void>(AppRoutes.timetable)),
              );
            }
            if (vm.noneToday) {
              return EmptyState(
                icon: Symbols.schedule,
                message: l10n.todayDosesNoneToday,
                actionLabel: l10n.timetableOpen,
                onAction: () => unawaited(context.pushOnce<void>(AppRoutes.timetable)),
              );
            }
            final resumeDay = vm.allPausedUntil;
            return EmptyState(
              icon: Symbols.schedule,
              message: resumeDay == null
                  ? l10n.timetableEmpty
                  : isIndefiniteResume(resumeDay)
                  ? l10n.timetableAllPausedUnknown
                  : l10n.timetableAllPaused(resumeDayText(l10n, resumeDay)),
              actionLabel: resumeDay == null ? l10n.timetableSetUp : l10n.timetableOpen,
              onAction: () => unawaited(context.pushOnce<void>(AppRoutes.timetable)),
            );
          }
          final now = vm.now;
          final times = vm.times;
          final initialTime = widget.initialTime;
          final scrollToInitial = !_scrolledToInitial && initialTime != null && times.contains(initialTime);
          if (scrollToInitial) _scrollToInitialSlot();
          // Cột giờ nằm ngoài ListTile nên tự chừa vùng khuyết của màn khi xoay ngang.
          return SafeArea(
            top: false,
            bottom: false,
            child: ListView(
              // Khung giờ cần cuộn tới phải được dựng sẵn dù nằm xa dưới vùng nhìn; danh sách một ngày ngắn.
              scrollCacheExtent: scrollToInitial ? const ScrollCacheExtent.pixels(10000) : null,
              padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.lg).withSystemBottom(context),
              children: [
                // Lịch hôm nay cộng lại vượt giới hạn an toàn: chi tiết ngay đầu nội dung (chủ dự án yêu cầu 06/12/2026).
                if (vm.ulFlags.isNotEmpty)
                  Gutter(
                    bottom: AppSpacing.sm,
                    child: ScheduleUlCard(flags: vm.ulFlags, pack: vm.pack, caution: vm.caution),
                  ),
                if (vm.anytimeSchedules.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.lg),
                    child: SectionHeader(l10n.timetableAnytimeCard),
                  ),
                  for (final s in vm.anytimeSchedules)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg),
                      child: _DoseTile(key: ValueKey(s.id), viewModel: vm, schedule: s, phase: vm.phaseOf(s, now)),
                    ),
                ],
                for (final (i, time) in times.indexed)
                  _TimeSlot(
                    key: time == initialTime ? _initialSlotKey : ValueKey(time),
                    time: time,
                    status: vm.slotStatusAt(time, now),
                    isFirst: i == 0,
                    isLast: i == times.length - 1,
                    doses: [
                      for (final s in vm.schedulesAt(time))
                        _DoseTile(key: ValueKey(s.id), viewModel: vm, schedule: s, phase: vm.phaseOf(s, now)),
                    ],
                    bulk: _bulkOf(vm, time, now),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Nút ghi cả giờ [time] của màn: có khi còn từ hai lần chưa đánh dấu cùng pha (trong khung "Đã uống" hoặc đã quá
/// giờ); null khi không đủ điều kiện (chưa tới giờ thì chỉ ghi từng lần, vì "Uống sớm?" phải hỏi từng lần).
Widget? _bulkOf(TodayDosesViewModel vm, int time, DateTime now) {
  final pending = _pendingAt(vm, time, now);
  if (pending == null) return null;
  return _SlotBulkButton(
    key: ValueKey('bulk$time'),
    viewModel: vm,
    time: time,
    phase: pending.phase,
    count: pending.count,
  );
}

/// Các lần chưa đánh dấu của giờ [time] khi chúng cùng pha "Đã uống" hoặc "Đánh dấu"; null khi dưới hai lần.
({ScheduleWindowPhase phase, int count, List<Schedule> items})? _pendingAt(
  TodayDosesViewModel vm,
  int time,
  DateTime now,
) {
  final items = <Schedule>[];
  ScheduleWindowPhase? phase;
  for (final s in vm.schedulesAt(time)) {
    final p = vm.phaseOf(s, now);
    if (p != ScheduleWindowPhase.inWindow && p != ScheduleWindowPhase.overdue) continue;
    if (phase != null && phase != p) return null;
    phase = p;
    items.add(s);
  }
  if (phase == null || items.length < 2) return null;
  return (phase: phase, count: items.length, items: items);
}

/// Một giờ uống trên dòng thời gian: cột trái là giờ, dấu trạng thái và đường nối xuống giờ sau; bên phải là các lần
/// uống của giờ đó. Cột trái cao theo các dòng bên phải nhờ [Stack]. Không dùng [IntrinsicHeight]: [ListTile] tính
/// thiếu chiều cao nội tại khi tên xuống dòng, làm hai giờ đè lên nhau.
class _TimeSlot extends StatelessWidget {
  const _TimeSlot({
    super.key,
    required this.time,
    required this.status,
    required this.isFirst,
    required this.isLast,
    required this.doses,
    this.bulk,
  });

  final int time;
  final DoseSlotStatus status;
  final bool isFirst;
  final bool isLast;
  final List<Widget> doses;

  /// Nút ghi cả giờ, đặt dưới dòng cuối của giờ này.
  final Widget? bulk;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    // Giờ 14 sp đậm 600 (vai nút): cột hẹp đủ để "Đánh dấu cả N" một dòng ở chữ 200%, 360 dp.
    final timeStyle = tabularNumberStyle(t.labelLarge);
    // Cột rộng theo chữ giờ ở cỡ chữ hệ thống; chữ số rộng bằng nhau nên các giờ thẳng cột.
    final columnWidth = math.max(
      _dotSize,
      measureTextWidth('00:00', timeStyle, scaler: scaler, direction: Directionality.of(context)).ceilToDouble(),
    );
    final nameStyle = t.bodyLarge!;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: AppSpacing.lg + columnWidth, bottom: isLast ? 0 : AppSpacing.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...doses, ?bulk]),
        ),
        PositionedDirectional(
          start: AppSpacing.lg,
          top: 0,
          bottom: 0,
          width: columnWidth,
          child: Column(
            children: [
              // Phần cuối của đường nối từ giờ trước, dừng ngay trên giờ này.
              SizedBox(
                height: _rowTop,
                child: isFirst
                    ? null
                    : const Padding(
                        padding: EdgeInsets.only(bottom: AppSpacing.xs),
                        child: _Connector(),
                      ),
              ),
              // Giờ canh giữa dòng tên đầu tiên; dấu ngay dưới, ngang dòng phụ. Cụm hai thứ vừa đúng hai dòng chữ nên
              // nằm giữa dòng danh sách (chủ dự án yêu cầu 04/12/2026).
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: scaler.scale(nameStyle.fontSize!) * nameStyle.height!),
                child: Center(
                  child: Semantics(header: true, child: Text(formatMinutesHhMm(time), style: timeStyle)),
                ),
              ),
              // Chỉ để nhìn: trạng thái từng lần đã có chữ hoặc nút ở dòng.
              ExcludeSemantics(child: _SlotDot(status)),
              if (!isLast)
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xs),
                    child: _Connector(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Đường nối các giờ trên dòng thời gian.
class _Connector extends StatelessWidget {
  const _Connector();

  @override
  Widget build(BuildContext context) => const VerticalDivider(width: 2, thickness: 2);
}

/// Dấu trạng thái của một giờ uống: ✓ đã uống hết, đồng hồ cần uống, — đã xong có lần bỏ qua, vòng viền chưa tới giờ.
class _SlotDot extends StatelessWidget {
  const _SlotDot(this.status);

  final DoseSlotStatus status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final (Color? fill, IconData? icon, Color? ink) = switch (status) {
      DoseSlotStatus.taken => (ww.inRange, Symbols.check, ww.onInRange),
      DoseSlotStatus.due => (cs.primaryContainer, Symbols.schedule, cs.onPrimaryContainer),
      DoseSlotStatus.settled => (cs.surfaceContainerHighest, Symbols.remove, cs.onSurfaceVariant),
      DoseSlotStatus.upcoming => (null, null, null),
    };
    return Container(
      width: _dotSize,
      height: _dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: fill == null ? Border.all(color: cs.outline, width: 2) : null,
      ),
      child: icon == null ? null : Icon(icon, size: 14, color: ink),
    );
  }
}

/// Nút ghi cả giờ dưới dòng cuối của giờ: trong khung "Đã uống" thì "Đã uống cả N" ghi giờ lúc chạm (như thẻ ở Hôm
/// nay); quá giờ thì "Đánh dấu cả N" hỏi giờ đã uống một lần rồi ghi cả nhóm trong một giao dịch, một phản hồi chung,
/// "Hoàn tác" gỡ cả nhóm.
class _SlotBulkButton extends StatefulWidget {
  const _SlotBulkButton({
    super.key,
    required this.viewModel,
    required this.time,
    required this.phase,
    required this.count,
  });

  final TodayDosesViewModel viewModel;
  final int time;
  final ScheduleWindowPhase phase;
  final int count;

  @override
  State<_SlotBulkButton> createState() => _SlotBulkButtonState();
}

class _SlotBulkButtonState extends State<_SlotBulkButton> {
  bool _busy = false;

  TodayDosesViewModel get _vm => widget.viewModel;

  Future<void> _run() async {
    if (_busy) return;
    // Pha lúc chạm, không phải lúc dựng nút: đã ra khỏi khung hay có lần vừa được ghi thì chỉ làm mới.
    final pending = _pendingAt(_vm, widget.time, _vm.now);
    if (pending == null || pending.phase != widget.phase) {
      _vm.refresh();
      return;
    }
    setState(() => _busy = true);
    try {
      var at = _vm.now;
      if (widget.phase == ScheduleWindowPhase.overdue) {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: at.hour, minute: at.minute),
        );
        if (picked == null || !mounted) return;
        at = DateTime(at.year, at.month, at.day, picked.hour, picked.minute);
        if (isFutureEntryTime(at, now: _vm.now)) {
          AppFeedback.showSnack(context, AppLocalizations.of(context).entryTimeNotYet);
          return;
        }
      } else {
        unawaited(HapticFeedback.selectionClick());
      }
      await logScheduledDoses(
        context,
        actions: _vm.actions,
        pack: _vm.pack,
        items: [for (final s in pending.items) (schedule: s, day: _vm.day, product: _vm.productOf(s.productId))],
        at: at,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = widget.phase == ScheduleWindowPhase.overdue
        ? l10n.doseMarkAll(widget.count)
        : l10n.todayTakeAll(widget.count);
    return ListenableBuilder(
      listenable: _vm.actions.takeGroup,
      builder: (context, _) => Padding(
        padding: const EdgeInsetsDirectional.only(start: AppSpacing.md, end: AppSpacing.lg, bottom: AppSpacing.xs),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          // Nút tô tonal như "Đã uống" của từng dòng, không biểu tượng: chữ 200% ở 360 dp vẫn một dòng.
          child: FilledButton.tonal(
            onPressed: _busy ? null : _run,
            child: BusyLabel(label, busy: _busy && _vm.actions.takeGroup.running),
          ),
        ),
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

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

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
    final name = product?.name ?? l10n.doseProductFallback('${schedule.productId}');
    final doseLabel = product == null
        ? l10n.doseServings(fmt(schedule.servings))
        : '${fmt(schedule.servings * product.unitsPerServing)} ${l10n.countUnit(product.countUnit)}';
    final title = Text('$name · $doseLabel', style: tabularNumberStyle(t.bodyLarge));
    // Lịch một lần (đặt nhắc ở Ghi lần uống): ghi rõ để biết hôm sau không còn. Lịch không giờ có nhắc: nói giờ nhắc.
    final muted = t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final onlyToday = isOnlyToday(schedule, dayKey(_vm.now))
        ? Text(l10n.scheduleOnlyToday, style: muted)
        : (schedule.anytime && schedule.remind
              ? Text(l10n.timetableRemindAt(formatMinutesHhMm(schedule.timeOfDay)), style: muted)
              : null);

    if (widget.phase == ScheduleWindowPhase.taken) {
      final dose = _vm.doseOf(schedule);
      final takenText = Text(
        dose == null ? l10n.doseTaken : l10n.doseTakenAt(formatMinutesHhMm(dose.at.hour * 60 + dose.at.minute)),
      );
      return ListTile(
        contentPadding: _rowPadding,
        minTileHeight: 0,
        minVerticalPadding: _rowTop,
        title: title,
        subtitle: onlyToday == null
            ? takenText
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [takenText, onlyToday]),
        trailing: dose == null ? null : const Icon(Symbols.chevron_right),
        onTap: dose == null ? null : () => context.pushOnce<void>(AppRoutes.logSupplement, extra: dose),
      );
    }

    // Vòng quay chỉ khi đang ghi, không phải khi đang hỏi người dùng.
    return ListenableBuilder(
      listenable: _changes([_vm.actions.take, _vm.skip, _vm.clearSkip]),
      builder: (context, _) {
        final takeRunning = _busy && _vm.actions.take.running;
        final markRunning = _busy && (_vm.skip.running || _vm.clearSkip.running);
        // Nút chữ cạnh nội dung có biểu tượng đầu nút (ui-dong-bo, "Nhận ra chỗ bấm được").
        final skip = TextButton.icon(
          onPressed: _busy ? null : () => _runGuarded(() => _mark(_vm.skip)),
          icon: const Icon(Symbols.skip_next),
          label: BusyLabel(l10n.doseSkip, busy: markRunning),
        );
        final (String? status, List<Widget> actions) = switch (widget.phase) {
          ScheduleWindowPhase.skipped => (
            l10n.doseSkipped,
            [
              TextButton.icon(
                onPressed: _busy ? null : () => _runGuarded(() => _mark(_vm.clearSkip)),
                icon: const Icon(Symbols.undo),
                label: BusyLabel(l10n.doseUnskip, busy: markRunning),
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
              // "Uống sớm?" chỉ trong 1 giờ trước giờ uống; sớm hơn thì chỉ có "Bỏ qua".
              if (offersTakeEarly(schedule: schedule, scheduleDay: _vm.day, now: _vm.now))
                TextButton.icon(
                  onPressed: _busy ? null : () => _runGuarded(_takeEarly),
                  icon: const Icon(Symbols.schedule),
                  label: BusyLabel(l10n.doseEarly, busy: takeRunning),
                ),
              skip,
            ],
          ),
        };
        return ListTile(
          contentPadding: _rowPadding,
          minTileHeight: 0,
          minVerticalPadding: _rowTop,
          title: title,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (status != null) Text(status),
              ?onlyToday,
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
