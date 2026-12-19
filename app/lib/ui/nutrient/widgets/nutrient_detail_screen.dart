/// Màn Chi tiết chất, route `/nutrient/:id`: 2 tổng (mức khuyến nghị và giới hạn an toàn), đóng góp trong ngày,
/// biểu đồ 7 ngày qua và lịch sử 30 ngày (đặc tả nutrient-history-30d).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../view_models/nutrient_detail_view_model.dart';
import '../../core/push_once.dart';
import '../../core/text_measure.dart';
import '../../core/system_bar_padding.dart';

/// Chế độ xem của Chi tiết chất: ngày đang xem, trung bình 7 ngày, lịch sử 30 ngày.
enum NutrientDetailMode { day, sevenDays, thirtyDays }

class NutrientDetailScreen extends StatefulWidget {
  const NutrientDetailScreen({super.key, required this.viewModel, this.initialMode = NutrientDetailMode.day});

  final NutrientDetailViewModel viewModel;

  /// Chế độ lúc mở: 7 ngày khi mở từ mục vi chất của Hôm nay ở chế độ 7 ngày (đặc tả nutrients-7-day-view), 30 ngày
  /// khi route có `?mode=30d`.
  final NutrientDetailMode initialMode;

  @override
  State<NutrientDetailScreen> createState() => _NutrientDetailScreenState();
}

class _NutrientDetailScreenState extends State<NutrientDetailScreen> {
  /// Định dạng lượng theo đơn vị hiển thị, gán ở mỗi lần dựng.
  String Function(double) _amt = fmt;
  late NutrientDetailMode _mode = widget.initialMode;
  bool get _sevenDayMode => _mode == NutrientDetailMode.sevenDays;
  bool get _thirtyDayMode => _mode == NutrientDetailMode.thirtyDays;

  /// Tiêu đề phần đóng góp của ngày đang chọn ở chế độ 30 ngày: cuộn tới khi chọn một ngày từ danh sách ngày vượt.
  final _selectedDayKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (_thirtyDayMode) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(widget.viewModel.loadHistory()));
  }

  void _setMode(NutrientDetailMode mode) {
    if (mode != _mode) unawaited(HapticFeedback.selectionClick());
    setState(() {
      _mode = mode;
      _expanded.clear();
    });
    if (mode == NutrientDetailMode.thirtyDays) unawaited(widget.viewModel.loadHistory());
  }

  void _showDay(DateTime day) {
    widget.viewModel.showHistoryDay(day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _selectedDayKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), alignment: 0.1);
      }
    });
  }

  /// Nhóm đóng góp đang mở (theo khóa gộp); thu gọn khi đổi chế độ hay rời màn.
  final Set<Object> _expanded = {};

  /// Tên chất ở đầu nội dung đã cuộn khỏi vùng nhìn: thanh trên đổi sang tên chất để vẫn biết đang xem chất nào (rà soát
  /// UX 09/12/2026, U7). Tên đầy đủ ở thân vì tên dài (vd. "Vitamin A dạng có sẵn (retinol)") bị cắt trên thanh trên.
  final _nameKey = GlobalKey();
  bool _nameScrolledAway = false;

  void _syncNameScrolledAway(double pixels) {
    if (!mounted) return;
    final name = _nameKey.currentContext?.findRenderObject();
    // Mức cuộn để đáy dòng tên chạm mép trên vùng nội dung (tính theo nội dung, không phụ thuộc lần dựng trước). Dòng
    // tên đã bị gỡ khỏi danh sách (cuộn xa) thì chắc chắn đã khuất.
    final away = name is RenderBox && name.attached
        ? pixels >= RenderAbstractViewport.of(name).getOffsetToReveal(name, 0).offset + name.size.height
        : pixels > 0;
    if (away != _nameScrolledAway) setState(() => _nameScrolledAway = away);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    final pixels = n.metrics.pixels;
    // RenderViewport có thể phát ScrollStart/MetricsNotification ngay trong flushLayout khi SliverList vừa thu hồi
    // phần tử đầu (Element đang inactive tới hết finalizeTree); lùi sang sau khung hình để không đọc findRenderObject lỗi.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncNameScrolledAway(pixels));
    } else {
      _syncNameScrolledAway(pixels);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.viewModel, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    final def = vm.def;
    final group = vm.group;
    final statusToday = vm.todayStatus;
    // Thanh tiêu đề ngắn; tên chất ở thân (tên dài được xuống dòng). Cuộn khuất tên ở thân thì thanh trên ghi tên chất.
    final appBar = DsAppBar(title: Text(_nameScrolledAway && def != null ? def.nameVi : l10n.nutrientDetailTitle));
    if (vm.loadFailed) {
      return Scaffold(
        appBar: appBar,
        body: ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad),
      );
    }
    if (!vm.loaded) {
      return Scaffold(appBar: appBar, body: const DelayedProgress());
    }
    if (def == null || group == null || statusToday == null) {
      return Scaffold(
        appBar: appBar,
        body: EmptyState(message: l10n.nutrientNoData),
      );
    }

    final activeStatus = _sevenDayMode ? (vm.periodStatus ?? statusToday) : statusToday;
    final caution = vm.caution;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    // Đơn vị hiển thị (vitamin D mcg hoặc IU; đặc tả ui-batch-3, mục C).
    final nu = NutrientUnits.of(context);
    _amt = (v) => nu.text(def.id, v);
    final u = nu.unit(def);
    // Giới hạn của vitamin A, folate tính theo retinol, axit folic (µg), khác đơn vị của tổng (rà soát dinh dưỡng thể
    // thao 11/12/2026, mục 2).
    final ulDef = vm.ulDef ?? def;
    final ulU = nu.unit(ulDef);
    String ulAmt(double v) => nu.text(ulDef.id, v);
    final target = activeStatus.target;
    final foodAndFortified = activeStatus.foodAmount + activeStatus.fortifiedAmount;
    final ulExceeded = activeStatus.ul != null && activeStatus.ulAmount > activeStatus.ul!;
    final groups = vm.contributionGroups;
    // Ngày đang xem khác hôm nay: gọi đúng ngày, không ghi "hôm nay".
    final dayText = fmtShortDay(l10n, vm.day, now: vm.openedAt);
    final daySegment = vm.isToday
        ? l10n.nutrientModeToday
        : vm.isYesterday
        ? l10n.homeDayYesterdayShort
        : l10n.homeDayOtherShort(vm.day.day, vm.day.month);

    return Scaffold(
      appBar: appBar,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xxl).withSystemBottom(context),
          children: [
            if (caution)
              Gutter(
                bottom: AppSpacing.md,
                child: SafetyNote(message: l10n.cautionBanner),
              ),
            ObjectHeader(def.nameVi, key: _nameKey),
            Gutter(
              top: AppSpacing.md,
              child: PillSegmented<NutrientDetailMode>(
                segments: [
                  PillSegment(value: NutrientDetailMode.day, label: daySegment),
                  PillSegment(value: NutrientDetailMode.sevenDays, label: l10n.nutrientMode7Days),
                  PillSegment(value: NutrientDetailMode.thirtyDays, label: l10n.nutrientMode30Days),
                ],
                selected: _mode,
                onChanged: _setMode,
              ),
            ),
            AnimatedSwitcher(
              duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (currentChild, previousChildren) =>
                  Stack(alignment: Alignment.topCenter, children: [...previousChildren, ?currentChild]),
              child: Column(
                key: ValueKey(_mode),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_thirtyDayMode)
                    ..._historySection(context, l10n, def, statusToday, dayText: dayText, u: u, ulU: ulU, ulAmt: ulAmt)
                  else
                    Gutter(
                      top: AppSpacing.md,
                      child: AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _sevenDayMode
                                  ? l10n.nutrientAverage(vm.loggedDaysCount, _amt(activeStatus.totalAmount), u)
                                  : l10n.nutrientTotal(_amt(activeStatus.totalAmount), u),
                              style: tabularNumberStyle(t.titleMedium),
                            ),
                            if (!_sevenDayMode && vm.hasCompoundNameAmount) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                l10n.nutrientCompoundNameNote,
                                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                            if (target != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                _targetLine(l10n, activeStatus, target, u, caution: caution),
                                style: tabularNumberStyle(t.bodyMedium),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TwoSegmentProgressBar(
                                foodAmount: foodAndFortified,
                                supplementAmount: activeStatus.supplementAmount,
                                targetAmount: target.value,
                                overLimit: ulExceeded,
                                semanticsLabel: l10n.nutrientProgressSemantics(
                                  def.nameVi,
                                  _amt(activeStatus.totalAmount),
                                  _amt(target.value),
                                  u,
                                ),
                              ),
                              if (target.isEstimate) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  l10n.nutrientEstimateNote,
                                  style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Legend(
                              items: [
                                LegendItem(
                                  color: ww.foodSource,
                                  text: l10n.nutrientFromFood(_amt(foodAndFortified), u),
                                ),
                                LegendItem(
                                  color: ww.supplementSource,
                                  text: l10n.nutrientFromSupplement(_amt(activeStatus.supplementAmount), u),
                                ),
                              ],
                            ),
                            const CardDivider(),
                            Text(l10n.nutrientUlHeader, style: t.titleSmall),
                            const SizedBox(height: AppSpacing.xs),
                            if (activeStatus.ul != null) ...[
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    l10n.nutrientUlAmount(ulAmt(activeStatus.ulAmount), ulAmt(activeStatus.ul!), ulU),
                                    style: tabularNumberStyle(
                                      t.titleMedium?.copyWith(
                                        color: ulExceeded ? context.dsColors.danger.text : cs.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (ulExceeded) StatusTag(l10n.nutrientUlExceeded, tone: NoticeTone.error),
                                ],
                              ),
                              if (ulExceeded) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  vm.ulFromFoodOnly(average: _sevenDayMode)
                                      ? l10n.todayUlFoodAdvice
                                      : l10n.todayUlFooter,
                                  style: t.bodyMedium,
                                ),
                              ],
                              const SizedBox(height: AppSpacing.xs),
                              Text(_ulScopeDescription(l10n, def), style: t.bodySmall),
                              const SizedBox(height: AppSpacing.xs),
                              Text(l10n.nutrientNoMedicines, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                            ] else
                              Text(l10n.nutrientNoUl, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ),
                  // Thư viện món hầu như không có số liệu chất này (đặc tả later-batch-1, mục 4): ghi chú trung tính.
                  if (vm.lacksFoodData)
                    Gutter(
                      top: AppSpacing.md,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(AppIcons.info, size: 16, color: cs.onSurfaceVariant),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              l10n.nutrientNoFoodDataNote(def.nameVi.toLowerCase()),
                              style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (def.id == 'iron')
                    Gutter(
                      top: AppSpacing.md,
                      child: SafetyNote(message: l10n.nutrientIronNote),
                    ),
                  if (!_thirtyDayMode && !_sevenDayMode) ...[
                    SectionHeader.aboveCard(
                      vm.isToday ? l10n.nutrientContribHeader : l10n.nutrientContribHeaderDay(dayText),
                    ),
                    if (groups.isEmpty)
                      SectionNote(l10n.nutrientContribEmpty(def.nameVi))
                    else
                      Gutter(
                        child: GroupCard(
                          dividerInset: GroupCard.textRowTextInset,
                          children: [
                            for (final g in groups)
                              // Một lần (kể cả lần có nhiều dạng cùng chất): từng dòng.
                              if (g.count == 1)
                                for (final line in g.lines)
                                  _contributionTile(l10n, line, u, scopedUl: vm.hasScopedUl, t: t)
                              else
                                _groupTile(l10n, g, u, scopedUl: vm.hasScopedUl, t: t, cs: cs),
                          ],
                        ),
                      ),
                  ] else if (!_thirtyDayMode) ...[
                    SectionHeader.aboveCard(
                      vm.isToday ? l10n.nutrient7DaysHeader : l10n.nutrient7DaysHeaderDay(dayText),
                    ),
                    Gutter(
                      child: _SevenDayChartCard(
                        days: vm.sevenDays,
                        targetValue: target?.value,
                        caution: caution,
                        ulValue: activeStatus.ul,
                        scopedUl: vm.hasScopedUl,
                        unit: u,
                        format: _amt,
                        ulUnit: ulU,
                        ulFormat: ulAmt,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Gutter(
              top: AppSpacing.lg,
              child: Text(_groupDescription(l10n, group), style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
            Gutter(
              top: AppSpacing.md,
              child: GroupCard(
                children: [
                  ListRow(
                    leading: IconBadge(AppDuotone.sources, tone: context.dsColors.brand),
                    title: l10n.nutrientSourcesLink,
                    trailing: const Chevron(),
                    onTap: () => context.pushOnce<void>(AppRoutes.sources()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chế độ 30 ngày: thẻ trung bình và số ngày vượt, biểu đồ theo ngày, danh sách ngày vượt, đóng góp của ngày đang
  /// chọn (thiết kế nutrient-history-30d).
  List<Widget> _historySection(
    BuildContext context,
    AppLocalizations l10n,
    NutrientDef def,
    NutrientStatus statusToday, {
    required String dayText,
    required String u,
    required String ulU,
    required String Function(double) ulAmt,
  }) {
    final vm = widget.viewModel;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ds = context.dsColors;
    final caution = vm.caution;
    if (vm.historyFailed) {
      return [
        Gutter(
          top: AppSpacing.md,
          child: AppCard(
            child: ErrorState(
              message: l10n.nutrientHistoryLoadFailed,
              actionLabel: l10n.retryAction,
              onAction: () => unawaited(vm.loadHistory()),
            ),
          ),
        ),
      ];
    }
    final h = vm.history;
    if (h == null) {
      return const [
        Gutter(
          top: AppSpacing.md,
          child: SizedBox(height: DailyBarChart.defaultHeight, child: DelayedProgress()),
        ),
      ];
    }
    String dm(DateTime d) => l10n.homeDayOtherShort(d.day, d.month);
    final from = dm(h.days.first.day);
    final to = dm(h.days.last.day);
    final avg = h.average;
    final target = avg?.target ?? statusToday.target;
    final ul = avg?.ul ?? statusToday.ul;
    final logged = h.loggedDays;
    final overDays = h.overUlDays;
    final scoped = vm.hasScopedUl && ul != null;
    final selected = vm.selectedHistoryIndex;

    String barLabel(NutrientHistoryDay d) {
      if (!d.logged) return l10n.nutrientHistoryBarEmpty(dm(d.day));
      final base = l10n.nutrientHistoryBarSemantics(
        dm(d.day),
        _amt(d.total),
        u,
        _amt(d.fromFood),
        _amt(d.fromSupplement),
      );
      return d.overUl == null ? base : '$base${l10n.nutrientHistoryBarOver}';
    }

    final axis = {
      for (final i in [0, 10, 20, h.days.length - 1])
        if (i >= 0 && i < h.days.length) i: dm(h.days[i].day),
    };
    final peak = h.days.fold<NutrientHistoryDay?>(null, (m, d) => d.logged && (m == null || d.total > m.total) ? d : m);
    final summary = avg == null || peak == null
        ? null
        : l10n.nutrientHistorySummary(_amt(avg.totalAmount), u, _amt(peak.total), dm(peak.day)) +
              (overDays.isEmpty ? '' : l10n.nutrientHistorySummaryOver(overDays.length));

    final totalChart = DailyBarChart(
      bars: [
        for (final d in h.days)
          DailyBar(
            primary: d.logged ? d.fromFood : null,
            secondary: d.fromSupplement,
            flagged: d.overUl != null,
            semanticsLabel: barLabel(d),
          ),
      ],
      targetValue: target?.value,
      limitValue: scoped ? null : ul,
      selectedIndex: selected,
      onSelected: (index) {
        unawaited(HapticFeedback.selectionClick());
        vm.selectHistoryDay(index);
      },
      axisLabels: axis,
      semanticsSummary: summary,
    );
    final ulChart = !scoped
        ? null
        : DailyBarChart(
            bars: [
              for (final d in h.days)
                DailyBar(
                  primary: d.logged ? d.ulAmount : null,
                  flagged: d.overUl != null,
                  semanticsLabel: d.logged
                      ? l10n.nutrientHistoryUlBarSemantics(dm(d.day), ulAmt(d.ulAmount), ulU)
                      : l10n.nutrientHistoryBarEmpty(dm(d.day)),
                ),
            ],
            limitValue: ul,
            selectedIndex: selected,
            onSelected: (index) {
              unawaited(HapticFeedback.selectionClick());
              vm.selectHistoryDay(index);
            },
            axisLabels: axis,
            height: 120,
            singleSeries: true,
          );

    final legend = Legend(
      items: [
        LegendItem(color: ds.brand.color, text: l10n.todayLegendFood),
        LegendItem(color: ds.series2.color, text: l10n.todayLegendSupplement),
        if (target != null && target.value > 0)
          LegendItem(
            mark: LegendMark.dash,
            color: ds.textSecondary,
            text: caution
                ? l10n.nutrientTargetLegendCaution(_amt(target.value), u)
                : l10n.nutrientTargetLegend(_amt(target.value), u),
          ),
        if (ul != null && !scoped)
          LegendItem(mark: LegendMark.dash, color: ds.danger.color, text: l10n.nutrientUlLegend(_amt(ul), u)),
      ],
    );

    final selectedDay = selected == null || selected >= h.days.length ? null : h.days[selected];
    final groups = vm.selectedDayGroups;

    return [
      Gutter(
        top: AppSpacing.md,
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                logged == 0
                    ? l10n.nutrientHistoryNoneRange(from, to)
                    : l10n.nutrientHistoryAverageRange(logged, from, to),
                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              if (avg != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.nutrientPerDay(_amt(avg.totalAmount), u), style: tabularNumberStyle(t.titleMedium)),
                if (target != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(_targetLine(l10n, avg, target, u, caution: caution), style: tabularNumberStyle(t.bodyMedium)),
                ],
              ] else ...[
                if (target != null && target.value > 0) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    caution
                        ? l10n.nutrientTargetLegendCaution(_amt(target.value), u)
                        : l10n.nutrientTargetLegend(_amt(target.value), u),
                    style: tabularNumberStyle(t.bodyMedium),
                  ),
                ],
                if (ul != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(l10n.nutrientUlLegend(ulAmt(ul), ulU), style: tabularNumberStyle(t.bodyMedium)),
                ],
              ],
              if (ul != null && logged > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                if (overDays.isNotEmpty)
                  Row(
                    children: [
                      Icon(AppIcons.warning, size: 16, color: ds.danger.text),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          l10n.nutrientHistoryOverDays(overDays.length),
                          style: t.labelMedium?.copyWith(color: ds.danger.text),
                        ),
                      ),
                    ],
                  )
                else
                  Text(l10n.nutrientHistoryNoOverDays, style: t.bodyMedium),
              ],
              const CardDivider(),
              Text(l10n.nutrientUlHeader, style: t.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              if (ul != null) ...[
                Text(_ulScopeDescription(l10n, def), style: t.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.nutrientNoMedicines, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ] else
                Text(l10n.nutrientNoUl, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ),
      if (logged > 0) ...[
        SectionHeader.aboveCard(vm.isToday ? l10n.nutrient30DaysHeader : l10n.nutrient30DaysHeaderDay(dayText)),
        Gutter(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ulChart != null) ...[
                  Text(l10n.nutrientHistoryTotalTitle, style: t.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                ],
                totalChart,
                const SizedBox(height: AppSpacing.md),
                legend,
                if (selected == null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(l10n.nutrientHistoryTapHint, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
                if (ulChart != null && ul != null) ...[
                  const CardDivider(),
                  Text(l10n.nutrientHistoryUlTitle, style: t.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(_ulScopeDescription(l10n, def), style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: AppSpacing.sm),
                  ulChart,
                  const SizedBox(height: AppSpacing.md),
                  Legend(
                    items: [
                      LegendItem(mark: LegendMark.column, color: ds.brand.color, text: l10n.nutrientUlPartLegend),
                      LegendItem(
                        mark: LegendMark.dash,
                        color: ds.danger.color,
                        text: l10n.nutrientUlLegend(ulAmt(ul), ulU),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
      if (overDays.isNotEmpty) ...[
        SectionHeader.aboveCard(l10n.nutrientHistoryOverListTitle),
        Gutter(
          child: GroupCard(
            children: [
              for (final d in overDays)
                ListRow(
                  title: dm(d.day),
                  subtitle: l10n.nutrientHistoryOverRow(
                    ulAmt(d.overUl!.amount),
                    ulAmt(d.overUl!.ul),
                    ulU,
                    d.overUl!.percentOver.round(),
                  ),
                  onTap: () => _showDay(d.day),
                ),
            ],
          ),
        ),
      ],
      if (selectedDay != null) ...[
        KeyedSubtree(
          key: _selectedDayKey,
          // Cột của 30 ngày hẹp hơn đầu ngón tay: bước từng ngày bằng hai nút.
          child: SectionHeader.aboveCard(
            l10n.nutrientContribHeaderDay(dm(selectedDay.day)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.nutrientPreviousDay,
                  icon: const Icon(AppIcons.chevronLeft),
                  onPressed: selected! > 0 ? () => vm.selectHistoryDay(selected - 1) : null,
                ),
                IconButton(
                  tooltip: l10n.nutrientNextDay,
                  icon: const Icon(AppIcons.chevronRight),
                  onPressed: selected < h.days.length - 1 ? () => vm.selectHistoryDay(selected + 1) : null,
                ),
              ],
            ),
          ),
        ),
        if (groups.isEmpty)
          SectionNote(l10n.nutrientContribEmpty(def.nameVi))
        else
          Gutter(
            child: GroupCard(
              dividerInset: GroupCard.textRowTextInset,
              children: [
                for (final g in groups)
                  if (g.count == 1)
                    for (final line in g.lines) _contributionTile(l10n, line, u, scopedUl: vm.hasScopedUl, t: t)
                  else
                    _groupTile(l10n, g, u, scopedUl: vm.hasScopedUl, t: t, cs: cs),
              ],
            ),
          ),
      ],
    ];
  }

  /// [lead] (tên hoặc giờ) kèm lượng uống theo đơn vị của sản phẩm; lần ghi một lần chỉ có [lead].
  String _doseTitle(AppLocalizations l10n, String lead, DoseContribution d) => [
    lead,
    ?l10n.doseAmount(d.servings, productId: d.productId, product: widget.viewModel.product(d.productId)),
  ].join(' · ');

  Widget _contributionTile(
    AppLocalizations l10n,
    NutrientContribution c,
    String u, {
    required bool scopedUl,
    required TextTheme t,
  }) {
    final (title, detail) = switch (c) {
      DoseContribution() => (
        _doseTitle(l10n, c.name ?? l10n.nutrientDoseDefaultName, c),
        [
          l10n.nutrientSourceSupplement,
          if (c.formName != null) l10n.nutrientForm(c.formName!),
          if (c.formName == null && c.formUncertain) l10n.nutrientForm(l10n.nutrientFormUnknown),
          if (c.labelAmount != null && c.labelUnit != null)
            l10n.nutrientLabelAmount(fmt(c.labelAmount!), unitLabel(c.labelUnit!)),
        ].join(' · '),
      ),
      FoodContribution() => (
        l10n.nutrientFoodTitle(c.name, portionLabel(fmt(c.portionQty), c.portionUnit)),
        c.fortified ? l10n.nutrientSourceFortified : l10n.nutrientSourceFood,
      ),
    };
    // Chữ từ 130%: lượng xuống dòng phụ để tên không bị ép.
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final amount = '${_amt(c.amount)} $u';
    return ListRow(
      title: title,
      tags: [if (c is FoodContribution && c.estimate) const EstimateChip()],
      subtitle: [
        if (large) amount,
        detail,
        if (scopedUl) c.countsTowardUl ? l10n.nutrientCountsUl : l10n.nutrientNotCountsUl,
      ].join(' · '),
      subtitleMaxLines: null,
      trailing: large ? null : Text(amount, style: tabularNumberStyle(t.titleSmall)),
    );
  }

  /// Nhóm từ 2 dòng: tên, số lần, loại, dạng và lượng trên nhãn khi mọi lần giống nhau; chạm (khi từ 2 lần) mở ra
  /// từng lần.
  Widget _groupTile(
    AppLocalizations l10n,
    ContributionGroup g,
    String u, {
    required bool scopedUl,
    required TextTheme t,
    required ColorScheme cs,
  }) {
    final String detail;
    if (g.isDose) {
      final doses = g.lines.cast<DoseContribution>();
      final forms = {for (final d in doses) (d.formName, d.formUncertain)};
      final labels = {for (final d in doses) (d.labelAmount, d.labelUnit)};
      final (formName, formUncertain) = forms.first;
      final (labelAmount, labelUnit) = labels.first;
      detail = [
        l10n.nutrientGroupDoseCount(g.count),
        l10n.nutrientSourceSupplement,
        if (forms.length > 1)
          l10n.nutrientManyForms
        else if (formName != null)
          l10n.nutrientForm(formName)
        else if (formUncertain)
          l10n.nutrientForm(l10n.nutrientFormUnknown),
        if (labels.length == 1 && labelAmount != null && labelUnit != null)
          l10n.nutrientLabelAmount(fmt(labelAmount), unitLabel(labelUnit)),
      ].join(' · ');
    } else {
      detail = [
        l10n.nutrientGroupFoodCount(g.count),
        if (g.fortified) l10n.nutrientSourceFortified else l10n.nutrientSourceFood,
      ].join(' · ');
    }
    final expandable = g.count > 1;
    final expanded = expandable && _expanded.contains(g.key);
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final amount = '${_amt(g.amount)} $u';
    final header = ListRow(
      title: g.name ?? l10n.nutrientDoseDefaultName,
      subtitle: [
        if (large) amount,
        detail,
        if (scopedUl) g.countsTowardUl ? l10n.nutrientCountsUl : l10n.nutrientNotCountsUl,
      ].join(' · '),
      subtitleMaxLines: null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!large) Text(amount, style: tabularNumberStyle(t.titleSmall)),
          if (expandable) ...[const SizedBox(width: AppSpacing.xs), Chevron.expand(expanded: expanded)],
        ],
      ),
      onTap: expandable ? () => setState(() => expanded ? _expanded.remove(g.key) : _expanded.add(g.key)) : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (expandable)
          Semantics(expanded: expanded, onTapHint: l10n.nutrientGroupExpandHint, child: header)
        else
          header,
        if (expandable)
          AnimatedExpand(
            key: ValueKey('contrib-expand-${g.key}'),
            expanded: expanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final o in g.occurrences)
                  ListSubRow(
                    indent: ListSubRow.nestedIndent,
                    title: switch (o.first) {
                      final DoseContribution d => _doseTitle(l10n, fmtTime24(d.at), d),
                      final FoodContribution f => l10n.nutrientFoodTitle(
                        fmtTime24(f.at),
                        portionLabel(fmt(f.portionQty), f.portionUnit),
                      ),
                    },
                    value: '${_amt(o.amount)} $u',
                  ),
              ],
            ),
          ),
      ],
    );
  }

  String _targetLine(AppLocalizations l10n, NutrientStatus st, Target target, String u, {required bool caution}) {
    final pct = (st.percentOfTarget ?? 0).round();
    final value = '${_amt(target.value)} $u';
    if (target.isEstimate) {
      return caution ? l10n.nutrientPercentEstimateCaution(pct, value) : l10n.nutrientPercentEstimate(pct, value);
    }
    return caution ? l10n.nutrientPercentTargetCaution(pct, value) : l10n.nutrientPercentTarget(pct, value);
  }

  static String _ulScopeDescription(AppLocalizations l10n, NutrientDef def) => switch (def.id) {
    'vitA' => l10n.nutrientUlScopeVitA,
    'folate' => l10n.nutrientUlScopeFolate,
    _ => switch (def.ulScope) {
      UlScope.total => l10n.nutrientUlScopeTotal,
      UlScope.supplement => l10n.nutrientUlScopeSupplement,
      UlScope.synthetic => l10n.nutrientUlScopeSynthetic,
    },
  };

  static String _groupDescription(AppLocalizations l10n, GroupDef g) {
    final age = g.maxAge == null ? l10n.nutrientAgeFrom(g.minAge) : l10n.nutrientAgeRange(g.minAge, g.maxAge!);
    return switch (g.sex) {
      Sex.female => l10n.nutrientGroupFemale(age),
      Sex.male => l10n.nutrientGroupMale(age),
      null => l10n.nutrientGroupAdult(age),
    };
  }
}

class _SevenDayChartCard extends StatelessWidget {
  final List<({DateTime day, double amount, double ulAmount})> days;
  final double? targetValue;

  /// Chế độ thận trọng: đường mức khuyến nghị gọi là mức tham chiếu.
  final bool caution;
  final double? ulValue;

  /// Giới hạn chỉ tính một phần nguồn: vạch giới hạn so với phần đó, vẽ riêng trong mỗi cột.
  final bool scopedUl;
  final String unit;

  /// Định dạng lượng theo đơn vị hiển thị.
  final String Function(double) format;

  /// Đơn vị và định dạng của phần tính vào giới hạn (khác [unit] ở vitamin A, folate).
  final String ulUnit;
  final String Function(double) ulFormat;

  const _SevenDayChartCard({
    required this.days,
    required this.targetValue,
    required this.caution,
    required this.ulValue,
    required this.scopedUl,
    required this.unit,
    required this.format,
    required this.ulUnit,
    required this.ulFormat,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (days.isEmpty) {
      return AppCard(child: Text(l10n.nutrient7DaysEmpty));
    }

    final ds = context.dsColors;
    final t = Theme.of(context).textTheme;

    final values = days;
    final maxData = values.fold<double>(0, (m, v) => math.max(m, v.amount));
    final maxUl = values.fold<double>(0, (m, v) => math.max(m, v.ulAmount));
    // Vạch giới hạn so với phần xét giới hạn, không so với tổng mọi nguồn (rà soát UX 04/12/2026, mục 2).
    final showUlLine = ulValue != null && ulValue! > 0 && (scopedUl ? maxUl : maxData) >= 0.7 * ulValue!;
    final showUlPart = showUlLine && scopedUl;
    final rawPeak = [
      maxData,
      if (showUlPart) maxUl,
      if (targetValue != null && targetValue! > 0) targetValue!,
      if (showUlLine) ulValue!,
    ].fold<double>(0, math.max);
    final scaleMax = rawPeak <= 0 ? 1.0 : rawPeak * 1.15;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 156,
            child: CustomPaint(
              painter: _SevenDayColumnsPainter(
                amounts: [for (final v in values) v.amount],
                ulParts: showUlPart ? [for (final v in values) v.ulAmount] : null,
                ulPartColor: ds.series2.color,
                scaleMax: scaleMax,
                targetValue: targetValue,
                ulValue: showUlLine ? ulValue : null,
                pastBarColor: ds.brand.color.withValues(alpha: 0.40),
                latestBarColor: ds.brand.color,
                trackColor: ds.track,
                gridColor: ds.borderSubtle,
                targetLineColor: ds.textSecondary,
                ulLineColor: ds.danger.color,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Semantics(
                    label: showUlPart
                        ? l10n.nutrientDayUlSemantics(
                            values[i].day.day,
                            values[i].day.month,
                            format(values[i].amount),
                            unit,
                            ulFormat(values[i].ulAmount),
                            ulUnit,
                          )
                        : l10n.nutrientDaySemantics(
                            values[i].day.day,
                            values[i].day.month,
                            format(values[i].amount),
                            unit,
                          ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final style = tabularNumberStyle(
                          t.labelSmall?.copyWith(color: i == values.length - 1 ? ds.textPrimary : ds.textSecondary),
                        );
                        final full = l10n.nutrientDayLabel(values[i].day.day, values[i].day.month);
                        final fullWidth = measureTextWidth(
                          full,
                          style,
                          scaler: MediaQuery.textScalerOf(context),
                          direction: Directionality.of(context),
                        );
                        // Chữ lớn không đủ chỗ cho "29/11" trên một dòng: ngày ở dòng trên, tháng ở dòng dưới, đọc đủ
                        // từng cột (kiểm giao diện 03/12/2026: 7/7 nhãn bị rút thành "2…").
                        final text = fullWidth <= constraints.maxWidth
                            ? full
                            : '${values[i].day.day}\n/${values[i].day.month}';
                        return Text(text, textAlign: TextAlign.center, softWrap: false, style: style);
                      },
                    ),
                  ),
                ),
            ],
          ),
          if ((targetValue != null && targetValue! > 0) || showUlLine) ...[
            const SizedBox(height: AppSpacing.md),
            Legend(
              items: [
                if (targetValue != null && targetValue! > 0)
                  LegendItem(
                    mark: LegendMark.dash,
                    color: ds.textSecondary,
                    text: caution
                        ? l10n.nutrientTargetLegendCaution(format(targetValue!), unit)
                        : l10n.nutrientTargetLegend(format(targetValue!), unit),
                  ),
                if (showUlLine)
                  LegendItem(
                    mark: LegendMark.dash,
                    color: ds.danger.color,
                    text: l10n.nutrientUlLegend(ulFormat(ulValue!), ulUnit),
                  ),
                if (showUlPart)
                  LegendItem(mark: LegendMark.column, color: ds.series2.color, text: l10n.nutrientUlPartLegend),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SevenDayColumnsPainter extends CustomPainter {
  final List<double> amounts;

  /// Phần xét giới hạn của từng ngày, vẽ hẹp hơn trong cột tổng; null khi giới hạn tính mọi nguồn.
  final List<double>? ulParts;
  final Color ulPartColor;
  final double scaleMax;
  final double? targetValue;
  final double? ulValue;
  final Color pastBarColor;
  final Color latestBarColor;
  final Color trackColor;

  /// Lưới ngang mờ ở đáy, giữa và đỉnh, để so các cột với nhau.
  final Color gridColor;
  final Color targetLineColor;
  final Color ulLineColor;

  const _SevenDayColumnsPainter({
    required this.amounts,
    required this.ulParts,
    required this.ulPartColor,
    required this.scaleMax,
    required this.targetValue,
    required this.ulValue,
    required this.pastBarColor,
    required this.latestBarColor,
    required this.trackColor,
    required this.gridColor,
    required this.targetLineColor,
    required this.ulLineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (amounts.isEmpty || size.width <= 0 || size.height <= 0) return;

    final baselineY = size.height;
    final slotW = size.width / amounts.length;
    final barW = math.min(26.0, slotW * 0.54);
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final y in [0.5, size.height / 2, size.height - 0.5]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    for (var i = 0; i < amounts.length; i++) {
      final centerX = slotW * i + slotW / 2;
      final left = centerX - barW / 2;
      final ratio = scaleMax <= 0 ? 0.0 : (amounts[i] / scaleMax).clamp(0.0, 1.0);
      final barH = ratio > 0 ? math.max(4.0, size.height * ratio) : 2.0;
      final top = baselineY - barH;
      final rect = Rect.fromLTWH(left, top, barW, barH);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      final isLatest = i == amounts.length - 1;
      final color = ratio == 0 ? trackColor : (isLatest ? latestBarColor : pastBarColor);
      canvas.drawRRect(rrect, Paint()..color = color);
      final part = ulParts?[i] ?? 0;
      if (part > 0 && scaleMax > 0) {
        final partH = math.max(3.0, size.height * (part / scaleMax).clamp(0.0, 1.0));
        final partW = barW * 0.5;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(centerX - partW / 2, baselineY - partH, partW, partH),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = ulPartColor,
        );
      }
    }

    if (targetValue != null && targetValue! > 0 && scaleMax > 0) {
      final y = (baselineY - size.height * (targetValue! / scaleMax)).clamp(1.0, baselineY - 1.0);
      _drawDashedLine(canvas, size.width, y, targetLineColor);
    }

    if (ulValue != null && ulValue! > 0 && scaleMax > 0) {
      final y = (baselineY - size.height * (ulValue! / scaleMax)).clamp(1.0, baselineY - 1.0);
      _drawDashedLine(canvas, size.width, y, ulLineColor);
    }
  }

  void _drawDashedLine(Canvas canvas, double width, double y, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    const dash = 5.0;
    const gap = 4.0;
    var x = 0.0;
    while (x < width) {
      final endX = math.min(width, x + dash);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _SevenDayColumnsPainter oldDelegate) {
    if (amounts.length != oldDelegate.amounts.length) return true;
    for (var i = 0; i < amounts.length; i++) {
      if (amounts[i] != oldDelegate.amounts[i]) return true;
    }
    if (!listEquals(ulParts, oldDelegate.ulParts) || ulPartColor != oldDelegate.ulPartColor) return true;
    return scaleMax != oldDelegate.scaleMax ||
        targetValue != oldDelegate.targetValue ||
        ulValue != oldDelegate.ulValue ||
        pastBarColor != oldDelegate.pastBarColor ||
        latestBarColor != oldDelegate.latestBarColor ||
        trackColor != oldDelegate.trackColor ||
        gridColor != oldDelegate.gridColor ||
        targetLineColor != oldDelegate.targetLineColor ||
        ulLineColor != oldDelegate.ulLineColor;
  }
}
