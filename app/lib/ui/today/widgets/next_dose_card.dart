/// Thẻ "Lần uống tới" ở Hôm nay (đặc tả next-dose-card).
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/text_measure.dart';
import '../../schedule/widgets/scheduled_dose_flow.dart';
import '../view_models/today_view_model.dart';
import '../../core/push_once.dart';
import '../../../domain/entry_time.dart';

class NextDoseCard extends StatefulWidget {
  const NextDoseCard({super.key, required this.viewModel});

  final TodayViewModel viewModel;

  @override
  State<NextDoseCard> createState() => _NextDoseCardState();
}

class _NextDoseCardState extends State<NextDoseCard> {
  bool _busy = false;

  // Nút và trạng thái tự đổi khi tới giờ uống, qua mốc +2 giờ, qua nửa đêm hay khi app trở lại (rà soát 03/12, L1);
  // không dựa vào việc màn được dựng lại vì lý do khác.
  Timer? _tick;
  DateTime? _tickAt;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resync);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // Khi máy ngủ, bộ hẹn giờ (đếm theo đồng hồ đơn điệu) chạy trễ so với giờ thật: app trở lại thì đặt lại hẳn.
  void _resync() {
    _tickAt = null;
    _refresh();
  }

  // Gọi trong mỗi lần dựng, nhưng chỉ đặt lại bộ hẹn giờ khi mốc kế tiếp đổi (rà soát 09/12/2026, mục 9.2).
  void _armTick(Iterable<int> times, DateTime now) {
    final at = nextSchedulePhaseChange(times, now);
    if (at == _tickAt && (_tick?.isActive ?? false)) return;
    _tick?.cancel();
    _tickAt = at;
    final wait = at.difference(now);
    _tick = Timer(wait.isNegative ? Duration.zero : wait, _refresh);
  }

  Future<void> _markSlotTaken(NextDoseSlot slot) async {
    if (_busy) return;
    final vm = widget.viewModel;
    // Quyết định ghi hay chỉ làm mới thẻ ở ViewModel, theo giờ lúc chạm (đặc tả today-screen-refactor).
    final now = clock.now();
    if (!vm.canLogSlot(slot, now)) {
      _refresh();
      return;
    }
    setState(() => _busy = true);
    try {
      // Cả khung giờ ghi trong một giao dịch, một phản hồi chung (đặc tả audit-ux-2026-12, mục A).
      await logScheduledDoses(
        context,
        actions: vm.actions,
        pack: vm.pack,
        items: [for (final s in slot.items) (schedule: s, day: slot.day, product: vm.productOf(s.productId))],
        at: now,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Đánh dấu" lần quá giờ: hỏi giờ đã uống ngay trên thẻ (mốc mặc định là giờ lúc chạm, rà soát 03/12, L1) rồi ghi
  /// cả khung giờ như nút nhóm của Lần uống hôm nay (đặc tả ux-thao-tac-2026-12-18, mục 7). Lần của ngày trước, hay đã
  /// được đánh dấu ở nơi khác, thì mở Lần uống hôm nay như trước.
  Future<void> _markOverdue(NextDoseSlot slot, void Function(int) openAll) async {
    if (_busy) return;
    final vm = widget.viewModel;
    var now = clock.now();
    if (!vm.canMarkOverdueSlot(slot, now)) {
      openAll(slot.timeOfDay);
      return;
    }
    setState(() => _busy = true);
    try {
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: now.hour, minute: now.minute),
      );
      if (picked == null || !mounted) return;
      now = clock.now();
      final at = DateTime(now.year, now.month, now.day, picked.hour, picked.minute);
      if (isFutureEntryTime(at, now: now)) {
        AppFeedback.showSnack(context, AppLocalizations.of(context).entryTimeNotYet);
        return;
      }
      // Đọc lại nhóm lúc bấm OK: lần nào vừa được ghi ở nơi khác thì bỏ, chỉ ghi các lần còn chờ.
      final remaining = dayKey(now) == slot.day ? vm.pendingAt(slot.timeOfDay) : const <Schedule>[];
      if (remaining.isEmpty) {
        _refresh();
        return;
      }
      await logScheduledDoses(
        context,
        actions: vm.actions,
        pack: vm.pack,
        items: [for (final s in remaining) (schedule: s, day: slot.day, product: vm.productOf(s.productId))],
        at: at,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// ✕ trên thẻ khi chưa tới giờ: ẩn thẻ của lần này tới giờ uống, kèm "Hoàn tác".
  Future<void> _hide(String day, int timeOfDay) async {
    final vm = widget.viewModel;
    // Giữ sẵn: thẻ ẩn ngay khi ghi xong nên `context` của thẻ không còn dùng được.
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final saved = await vm.hideUpcomingDose(day, timeOfDay);
    AppFeedback.show(
      messenger,
      saved ? l10n.todayDoseHidden(formatMinutesHhMm(timeOfDay)) : l10n.saveFailedSnack,
      action: saved
          ? SnackBarAction(label: l10n.undoAction, onPressed: () => unawaited(vm.undoHideUpcomingDose()))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    final now = clock.now();
    _armTick([for (final s in vm.pendingSchedules) s.timeOfDay], now);
    final todayStr = dayKey(vm.day);
    final pending = vm.pendingSchedules;
    final ds = context.dsColors;

    // Thẻ của một giờ uống mở Lần uống hôm nay ở đúng giờ đó (rà soát UX 09/12/2026, U2).
    void openAll([int? at]) =>
        unawaited(context.pushOnce<void>(at == null ? AppRoutes.todayDoses : AppRoutes.todayDosesAt(at)));

    if (pending.isEmpty && vm.pendingAnytime.isNotEmpty) {
      // Chỉ còn lịch không giờ chưa uống: thẻ riêng, chạm mở Lần uống hôm nay, không có nút "Uống sớm?".
      return _spaced(
        ListRow(
          leading: IconBadge(AppDuotone.supplement, tone: ds.series2),
          title: l10n.todayAnytimeTitle,
          subtitle: l10n.todayAnytimeBody(vm.pendingAnytime.length),
          trailing: const Chevron(),
          onTap: openAll,
        ),
      );
    }

    if (pending.isEmpty) {
      return _spaced(
        ListRow(
          leading: IconBadge(AppDuotone.checkCircle, tone: ds.positive),
          title: l10n.todayDosesDoneTitle,
          subtitle: l10n.todayDosesDoneBody,
          trailing: const Chevron(),
          onTap: openAll,
        ),
      );
    }

    final slot = vm.nextDoseSlot(now)!;
    final slotItems = slot.items;
    final firstTime = slot.timeOfDay;
    final phase = slot.phase;
    // Chưa tới giờ thì thẻ chỉ là gợi ý, chỉ hiện từ 1 giờ trước giờ uống, lúc mời "Uống sớm?" (chủ dự án yêu cầu
    // 07/12/2026); ẩn được bằng ✕ hoặc tắt ở Tôi → Hiển thị. Bộ hẹn giờ (`_armTick`) dựng lại thẻ đúng các mốc đó.
    final upcoming = phase == ScheduleWindowPhase.early;
    if (vm.nextDoseHidden(slot, now)) return const SizedBox.shrink();
    final names = [for (final s in slotItems) vm.productOf(s.productId)?.name ?? l10n.todayProductFallback(s.productId)]
        .join(', ');

    final time = formatMinutesHhMm(firstTime);
    final title = l10n.todayNextDoseAt(time);
    final inWindow = phase == ScheduleWindowPhase.inWindow;
    // Ngoài khung: quá giờ là "Đánh dấu" ("Đánh dấu cả {n}" khi có từ 2 lần); trước giờ uống (thẻ chỉ hiện trong 1 giờ
    // trước) là "Uống sớm?". "Uống sớm?" ghi ngay lần theo lịch; "Đánh dấu" hỏi giờ đã uống ngay trên thẻ rồi ghi cả
    // khung giờ.
    final outsideLabel = upcoming
        ? l10n.todayTakeEarly
        : (slotItems.length > 1 ? l10n.doseMarkAll(slotItems.length) : l10n.todayMark);
    final outsideButton = RowActions(
      padding: EdgeInsets.zero,
      children: [
        OutlinedButton(
          onPressed: _busy ? null : () => upcoming ? _markSlotTaken(slot) : _markOverdue(slot, openAll),
          child: Text(outsideLabel),
        ),
      ],
    );
    final close = upcoming
        ? IconButton(
            tooltip: l10n.todayHideDoseTooltip,
            icon: const Icon(AppIcons.close),
            onPressed: () => unawaited(_hide(todayStr, firstTime)),
          )
        : null;

    // Hàng đầu: ô biểu tượng, giờ, tên sản phẩm (tối đa hai dòng); chạm mở Lần uống hôm nay (đặc tả next-dose-card).
    // Ngoài khung giờ: nút viền nhỏ ở đuôi, chưa tới giờ thì thêm ✕. Chữ không đủ chỗ cạnh nút (chữ lớn, màn hẹp, tên
    // dài) thì nút xuống dưới tên, thẳng lề chữ. Trong khung giờ: mũi tên ở đuôi, nút chính bên dưới.
    return _spaced(
      LayoutBuilder(
        builder: (context, box) {
          final beside =
              !inWindow &&
              _fitsBeside(context, box.maxWidth, title: title, names: names, action: outsideLabel, closable: upcoming);
          final below = !inWindow && !beside;
          final header = ListRow(
            leading: IconBadge(AppDuotone.supplement, tone: ds.series2),
            title: title,
            // Cả hàng đọc một câu: giờ, tên sản phẩm, chạm thì mở đâu. Nút ở đuôi đọc riêng.
            titleSemanticLabel: l10n.todayNextDoseSemantics(time, names),
            subtitleWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(child: Text(names, maxLines: 2, overflow: TextOverflow.ellipsis)),
                if (below)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: outsideButton,
                  ),
              ],
            ),
            trailing: beside
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      outsideButton,
                      if (close != null) ...[const SizedBox(width: AppSpacing.xs), close],
                    ],
                  )
                : close ?? (below ? null : const Chevron()),
            trailingOverhang: close == null ? 0 : AppSize.iconButtonInset,
            onTap: () => openAll(firstTime),
          );
          if (!inWindow) return header;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _markSlotTaken(slot),
                  icon: const Icon(AppIcons.checkAll),
                  label: Text(slotItems.length > 1 ? l10n.todayTakeAll(slotItems.length) : l10n.todayTakeOne),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Thẻ một dòng, tự thêm lề và khoảng cách dưới (ẩn thẻ thì không chừa chỗ).
  static Widget _spaced(Widget row) => Gutter(
    bottom: AppSpacing.md,
    child: GroupCard(children: [row]),
  );

  /// Cạnh nút [action] (và nút ✕ khi [closable]) trong thẻ rộng [width], giờ uống còn nằm một dòng và tên sản phẩm
  /// không quá hai dòng. Chữ từ 130% thì luôn để nút xuống dưới.
  static bool _fitsBeside(
    BuildContext context,
    double width, {
    required String title,
    required String names,
    required String action,
    required bool closable,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(1) >= 1.3) return false;
    final t = Theme.of(context).textTheme;
    final direction = Directionality.of(context);
    // Nút nhỏ: chữ và đệm 12 hai bên, viền 1.
    final actionWidth =
        measureTextWidth(action, t.labelMedium, scaler: scaler, direction: direction) + 2 * AppSpacing.md + 2;
    final end = closable ? AppSpacing.xs + AppSize.iconButton + AppSpacing.md - AppSize.iconButtonInset : AppSpacing.md;
    final room = width - GroupCard.iconRowTextInset - AppSize.rowGap - actionWidth - end;
    return measureTextWidth(
              title,
              tabularNumberStyle(ListRow.titleStyle(context)),
              scaler: scaler,
              direction: direction,
            ) <=
            room &&
        measureTextLines(names, t.bodyMedium, maxWidth: room, scaler: scaler, direction: direction) <= 2;
  }
}
