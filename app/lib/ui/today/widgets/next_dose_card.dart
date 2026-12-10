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
import 'tile_avatar.dart';
import '../../core/push_once.dart';

/// Lề phải của dòng có nút ✕: biểu tượng ✕ (24 dp, giữa nút [AppSize.iconButton]) cách mép thẻ 16 như viền nút.
const double _closeEndPadding = AppSpacing.lg - (AppSize.iconButton - 24) / 2;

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
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;

    // Thẻ của một giờ uống mở Lần uống hôm nay ở đúng giờ đó (rà soát UX 09/12/2026, U2).
    void openAll([int? at]) =>
        unawaited(context.pushOnce<void>(at == null ? AppRoutes.todayDoses : AppRoutes.todayDosesAt(at)));

    // Hàng đầu như thẻ Nước uống: biểu tượng tròn 40 dp, hai dòng chữ; chạm mở Lần uống hôm nay (đặc tả
    // next-dose-card). Đuôi dòng là mũi tên ›, hoặc nút [action] khi lần uống ngoài khung giờ; chưa tới giờ thì có nút
    // ✕ [close] thay mũi tên.
    Widget header({
      required IconData icon,
      required Color iconColor,
      required Widget title,
      required Widget body,
      Widget? action,
      Widget? close,
      Color? textColor,
      int? at,
    }) => ListTile(
      // Viền nút cách mép thẻ 16 như nút "Đã uống" bên dưới; biểu tượng ✕ (giữa nút 36 dp) cũng cách 16.
      contentPadding: close != null
          ? const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: _closeEndPadding)
          : action == null
          ? null
          : const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      leading: TileAvatar(icon: icon, color: iconColor),
      title: title,
      subtitle: body,
      trailing: close == null
          ? action ?? const Icon(Symbols.chevron_right)
          : action == null
          ? close
          : Row(mainAxisSize: MainAxisSize.min, children: [action, close]),
      textColor: textColor,
      iconColor: textColor,
      onTap: () => openAll(at),
    );

    if (pending.isEmpty && vm.pendingAnytime.isNotEmpty) {
      // Chỉ còn lịch không giờ chưa uống: thẻ riêng, chạm mở Lần uống hôm nay, không có nút "Uống sớm?".
      return _spaced(
        Card.filled(
          margin: EdgeInsets.zero,
          color: cs.secondaryContainer,
          clipBehavior: Clip.antiAlias,
          child: header(
            icon: Symbols.pill,
            iconColor: cs.primary,
            title: Text(l10n.todayAnytimeTitle),
            body: Text(l10n.todayAnytimeBody(vm.pendingAnytime.length)),
            textColor: cs.onSecondaryContainer,
          ),
        ),
      );
    }

    if (pending.isEmpty) {
      return _spaced(
        Card.outlined(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: header(
            icon: Symbols.check_circle,
            iconColor: ww.inRange,
            title: Text(l10n.todayDosesDoneTitle),
            body: Text(l10n.todayDosesDoneBody, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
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
    // Ngoài khung: quá giờ là "Đánh dấu"; trước giờ uống (thẻ chỉ hiện trong 1 giờ trước) là "Uống sớm?".
    final outsideLabel = upcoming ? l10n.todayTakeEarly : l10n.todayMark;
    // Nút viền: nút chữ trên thẻ tô trông như chữ thường (ui-dong-bo, "Nhận ra chỗ bấm được"). "Uống sớm?" ghi ngay lần
    // theo lịch; "Đánh dấu" (quá giờ) mở Lần uống hôm nay để chọn giờ đã uống.
    Widget outsideButton(String label) => OutlinedButton(
      // Lề trong 12 cố định để ở 360 dp giờ uống còn nằm một dòng cạnh nút.
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.onSecondaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      ),
      onPressed: upcoming ? (_busy ? null : () => _markSlotTaken(slot)) : () => openAll(firstTime),
      child: Text(label),
    );
    final close = upcoming
        ? IconButton(
            tooltip: l10n.todayHideDoseTooltip,
            icon: const Icon(Symbols.close),
            color: cs.onSecondaryContainer,
            onPressed: () => unawaited(_hide(todayStr, firstTime)),
          )
        : null;
    Widget nextDose({Widget? action}) => header(
      icon: Symbols.pill,
      iconColor: cs.primary,
      // Cả hàng đọc một câu: giờ, tên sản phẩm, chạm thì mở đâu. Nút ở đuôi đọc riêng.
      title: Text(title, style: tabularNumberStyle(null), semanticsLabel: l10n.todayNextDoseSemantics(time, names)),
      body: ExcludeSemantics(child: Text(names, maxLines: 2, overflow: TextOverflow.ellipsis)),
      action: action,
      close: close,
      textColor: cs.onSecondaryContainer,
      at: firstTime,
    );

    // Thẻ cần thao tác: nền secondaryContainer. Trong khung giờ có nút chính bên dưới; ngoài khung chỉ một dòng danh
    // sách, nút viền ở đuôi. Chữ không đủ chỗ cạnh nút (chữ lớn, màn hẹp, tên dài) thì nút xuống dưới, viền thẳng lề
    // chữ (ui-dong-bo, Hôm nay).
    return _spaced(
      Card.filled(
        margin: EdgeInsets.zero,
        color: cs.secondaryContainer,
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, box) {
            if (!inWindow) {
              if (_fitsBeside(
                context,
                box.maxWidth,
                title: title,
                names: names,
                action: outsideLabel,
                closable: upcoming,
              )) {
                return nextDose(action: outsideButton(outsideLabel));
              }
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                nextDose(),
                if (inWindow)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.md),
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _markSlotTaken(slot),
                      icon: const Icon(Symbols.done_all),
                      label: Text(slotItems.length > 1 ? l10n.todayTakeAll(slotItems.length) : l10n.todayTakeOne),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: tileAvatarTextInset,
                      end: AppSpacing.lg,
                      bottom: AppSpacing.sm,
                    ),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: outsideButton(outsideLabel)),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Widget _spaced(Widget card) => Gutter(bottom: AppSpacing.md, child: card);

  /// Cạnh nút [action] (và nút ✕ khi [closable]) trong thẻ rộng [width], giờ uống còn nằm một dòng và tên sản phẩm
  /// không quá hai dòng.
  static bool _fitsBeside(
    BuildContext context,
    double width, {
    required String title,
    required String names,
    required String action,
    required bool closable,
  }) {
    final t = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final actionWidth = measureTextWidth(action, t.labelLarge, scaler: scaler, direction: direction);
    // Trừ lề trái và biểu tượng, khoảng cách 16 của `ListTile`, nút viền (lề trong 12 mỗi bên), rồi lề phải 16 hoặc
    // nút ✕ 36 với lề phải của nó.
    final end = closable ? AppSize.iconButton + _closeEndPadding : AppSpacing.lg;
    final room = width - tileAvatarTextInset - AppSpacing.lg - end - actionWidth - 2 * AppSpacing.md;
    return measureTextWidth(title, tabularNumberStyle(t.bodyLarge), scaler: scaler, direction: direction) <= room &&
        measureTextLines(names, t.bodyMedium, maxWidth: room, scaler: scaler, direction: direction) <= 2;
  }
}
