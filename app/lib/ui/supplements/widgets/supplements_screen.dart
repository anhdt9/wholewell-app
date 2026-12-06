/// Tab Bổ sung: thẻ Lần uống hôm nay và kho từng sản phẩm (số còn lại, hạn dùng, lịch vượt giới hạn, lưu ý lịch).
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/schedule_pause_sheets.dart' show resumeDayText;
import '../../core/date_time_format.dart';
import '../../labels.dart';
import '../view_models/supplements_view_model.dart';
import 'forecast_text.dart';
import '../../core/push_once.dart';

class SupplementsScreen extends StatefulWidget {
  const SupplementsScreen({super.key, required this.viewModel});

  final SupplementsViewModel viewModel;

  @override
  State<SupplementsScreen> createState() => _SupplementsScreenState();
}

class _SupplementsScreenState extends State<SupplementsScreen> {
  SupplementsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.activate();
  }

  @override
  void didUpdateWidget(SupplementsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) _vm.activate();
  }

  Future<void> _addProduct() => context.pushOnce<void>(AppRoutes.addProduct);

  static double _stockBarRatio(ProductSummary s) {
    if (s.validRemaining <= 0) return 0;
    // Lịch kết thúc trước khi hết hàng, hoặc đủ hơn 2 năm: thanh đầy.
    final kind = s.forecast?.kind;
    if (kind == StockForecastKind.wholeSchedule || kind == StockForecastKind.beyondHorizon) return 1;
    if (s.estimatedDaysLeft != null) {
      return (s.estimatedDaysLeft! / 30.0).clamp(0.06, 1.0);
    }
    final servings = s.validRemaining / s.product.unitsPerServing;
    return (servings / 30.0).clamp(0.06, 1.0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;

    if (vm.failed) {
      return ErrorState(message: l10n.supplementsLoadFailed, actionLabel: l10n.retryAction, onAction: vm.retry);
    }
    if (!vm.loaded) {
      return const DelayedProgress();
    }
    final items = vm.products;
    if (items.isEmpty) {
      return EmptyState(message: l10n.supplementsEmpty, actionLabel: l10n.supplementsAddProduct, onAction: _addProduct);
    }

    final withNotice = vm.noticeProducts;

    // Không lồng Scaffold trong thân của màn chính: nút Thêm sản phẩm là [SupplementsAddProductFab] (rà soát P2-3).
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.fabClearance),
      children: [
        Gutter(child: _TodayPlanCard(vm)),
        if (vm.unmarkedCount > 0)
          Gutter(
            top: AppSpacing.sm,
            child: Card.outlined(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Symbols.pending),
                title: Text(l10n.unmarkedCount(vm.unmarkedCount)),
                subtitle: Text(l10n.unmarkedWindow),
                trailing: const Icon(Symbols.chevron_right),
                onTap: () => context.pushOnce<void>(AppRoutes.unmarkedDoses),
              ),
            ),
          ),
        SectionHeader(l10n.supplementsStock),
        // Mỗi sản phẩm một thẻ viền, cách nhau 8: dòng trải ngang sát nhau thì không thấy ranh giữa các sản phẩm (chủ dự
        // án góp ý 06/12/2026; M3: dùng khoảng hở để chia nhóm trong danh sách có khung). Cùng kiểu hai thẻ phía trên.
        for (final s in items)
          Gutter(
            top: AppSpacing.sm,
            child: Card.outlined(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: _ProductRow(summary: s, hasNotice: withNotice.contains(s.product.id), ratio: _stockBarRatio(s)),
            ),
          ),
      ],
    );
  }
}

/// Nút "Thêm sản phẩm" của tab Bổ sung, đặt ở Scaffold của màn chính. Chỉ hiện khi đã có sản phẩm (danh sách trống thì
/// nút nằm trong màn trống), không hiện khi đang tải hoặc lỗi.
class SupplementsAddProductFab extends StatelessWidget {
  const SupplementsAddProductFab({super.key, required this.viewModel, required this.extension});

  final SupplementsViewModel viewModel;
  final ValueListenable<bool> extension;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      if (viewModel.failed || !viewModel.loaded || viewModel.products.isEmpty) return const SizedBox.shrink();
      return ExtendedFab(
        extension: extension,
        heroTag: 'add_product',
        icon: Symbols.add,
        label: AppLocalizations.of(context).supplementsAddProduct,
        onPressed: () => context.pushOnce<void>(AppRoutes.addProduct),
      );
    },
  );
}

/// Thẻ lịch uống ở đầu tab Bổ sung (06/12/2026, chủ dự án chọn kiểu một thẻ thay hai thẻ "Lần uống hôm nay" và "Thời gian
/// biểu uống"; cùng ngày đổi thứ tự: thời gian biểu đang chạy ở trên, Lần uống hôm nay ở dưới, vì lịch uống hôm nay do
/// thời gian biểu đang chạy quyết định, mỗi lúc chỉ một cái chạy): hàng trên là tên thời gian biểu đang chạy (hoặc "Chưa có
/// thời gian biểu nào chạy") và mở màn Thời gian biểu uống; hàng dưới mở Lần uống hôm nay, gồm số lần đã uống, cảnh báo
/// vượt giới hạn và các giờ uống hôm nay kèm trạng thái.
class _TodayPlanCard extends StatelessWidget {
  const _TodayPlanCard(this.vm);

  final SupplementsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final schedules = vm.schedules;
    final overLimit = vm.overLimitNutrients;
    final planned = vm.plannedToday;
    final timetable = vm.timetable;
    final running = vm.runningSet;
    final hasTimes = timetable.slots.isNotEmpty || timetable.weekly.isNotEmpty || timetable.anytime.isNotEmpty;
    final paused = timetable.paused;
    final pausedProducts = {for (final g in paused) g.productId}.length;
    final pausedHint = !hasTimes
        ? (paused.isEmpty ? l10n.timetableCardEmpty : l10n.pausedUntil(resumeDayText(l10n, paused.first.resumeDay)))
        : (pausedProducts > 0 ? l10n.timetableCardPaused(pausedProducts) : null);
    final muted = t.bodyMedium?.copyWith(color: cs.onSurfaceVariant);
    final String planTitle;
    final List<String> planLines;
    if (running != null) {
      planTitle = running.name;
      planLines = [l10n.setRunningLabel, ?pausedHint];
    } else if (vm.hasSets) {
      planTitle = l10n.setNoneRunning;
      planLines = [l10n.setNoneRunningHint];
    } else {
      planTitle = l10n.timetableTitle;
      planLines = [l10n.timetableCardEmpty];
    }
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(Symbols.calendar_view_day),
            title: Text(planTitle),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final line in planLines) Text(line, style: muted)],
            ),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => context.pushOnce<void>(AppRoutes.timetable),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Symbols.schedule),
            title: Text(l10n.todayDosesTitle),
            subtitle: schedules.isEmpty
                ? Text(running == null && vm.hasSets ? l10n.todayDosesNoRunning : l10n.todayDosesEmpty)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (planned > 0)
                        Text(l10n.supplementsTodayCount(vm.takenToday, planned), style: tabularNumberStyle(muted)),
                      if (overLimit.isNotEmpty) _OverLimitLine(l10n.supplementsOverLimitLine(overLimit.join(', '))),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [for (final slot in vm.todaySlots) _SlotChip(slot.timeOfDay, slot.state)],
                      ),
                    ],
                  ),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => context.pushOnce<void>(AppRoutes.todayDoses),
          ),
        ],
      ),
    );
  }
}

/// Một giờ uống hôm nay dạng thẻ nhỏ không bấm được (chạm rơi xuống hàng chứa nó): dấu và màu theo trạng thái, giống
/// dấu ở màn Lần uống hôm nay; [timeOfDay] null là lịch không giờ cố định ("Trong ngày").
class _SlotChip extends StatelessWidget {
  const _SlotChip(this.timeOfDay, this.state);

  final int? timeOfDay;
  final TodaySlotState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final label = timeOfDay == null ? l10n.timetableAnytimeCard : formatMinutesHhMm(timeOfDay!);
    final (Color? fill, Color ink, IconData? icon, String stateText) = switch (state) {
      TodaySlotState.taken => (ww.inRange, ww.onInRange, Symbols.check, l10n.supplementsSlotTaken),
      TodaySlotState.due => (cs.primaryContainer, cs.onPrimaryContainer, Symbols.schedule, l10n.supplementsSlotDue),
      TodaySlotState.settled => (
        cs.surfaceContainerHighest,
        cs.onSurfaceVariant,
        Symbols.remove,
        l10n.supplementsSlotSettled,
      ),
      TodaySlotState.upcoming => (null, cs.onSurfaceVariant, null, l10n.supplementsSlotUpcoming),
    };
    return Semantics(
      label: l10n.supplementsSlotLabel(label, stateText),
      excludeSemantics: true,
      child: Chip(
        avatar: icon == null ? null : Icon(icon, size: 18, color: ink),
        label: Text(label, style: tabularNumberStyle(Theme.of(context).textTheme.labelLarge?.copyWith(color: ink))),
        backgroundColor: fill,
        side: fill == null ? null : BorderSide.none,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

/// Dòng cảnh báo lịch vượt giới hạn ở đầu thẻ "Lần uống hôm nay": biểu tượng và chữ màu cảnh báo, một dòng.
class _OverLimitLine extends StatelessWidget {
  const _OverLimitLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.wwColors.warning;
    return Row(
      children: [
        ExcludeSemantics(child: Icon(Symbols.warning, size: 16, color: color)),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// Một sản phẩm trong kho: tên, số còn lại, thanh kho và nhãn trạng thái; chạm mở Chi tiết.
class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.summary, required this.hasNotice, required this.ratio});

  final ProductSummary summary;
  final bool hasNotice;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final s = summary;
    final p = s.product;
    final u = l10n.countUnit(p.countUnit);
    final empty = s.validRemaining <= 0;
    final stock = empty ? l10n.stockEmpty : l10n.stockRemaining(fmt(s.validRemaining), u);
    final tags = [
      if (s.isLowStock) StatusTag(l10n.stockLowPill, tone: NoticeTone.warning),
      if (s.nearestExpiryMonth != null) StatusTag(l10n.boxExpiry(fmtExpiryMonth(s.nearestExpiryMonth!))),
      if (s.expiredRemaining > 0) StatusTag(l10n.stockExpired(fmt(s.expiredRemaining), u), tone: NoticeTone.error),
      if (hasNotice) StatusTag(l10n.scheduleNoticePill),
    ];

    return ListTile(
      title: ResponsiveStatRow(
        leading: Text(p.name),
        trailing: Text(
          stock,
          style: tabularNumberStyle(t.bodyMedium?.copyWith(color: empty ? cs.error : cs.onSurfaceVariant)),
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.sm),
          // Thanh kho chỉ để nhìn: số còn lại đã có chữ ở dòng trên. Đây là mức, không phải tiến trình đang chạy.
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: ratio,
              trackGap: 0,
              stopIndicatorRadius: 0,
              color: s.isLowStock || empty ? ww.warning : ww.foodSource,
              borderRadius: AppRadius.pillRadius,
            ),
          ),
          // Dòng "Đủ đến hết …" và các nhãn chung một dòng; không đủ chỗ thì nhãn xuống dòng dưới (chủ dự án góp ý
          // 06/12/2026).
          if (s.forecast != null || tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (s.forecast case final forecast?)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                    child: Text(
                      forecastShort(l10n, forecast, clock.now()),
                      style: tabularNumberStyle(t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                    ),
                  ),
                ...tags,
              ],
            ),
          ],
        ],
      ),
      trailing: const Icon(Symbols.chevron_right),
      onTap: () => context.pushOnce<void>(AppRoutes.product(p.id)),
    );
  }
}
