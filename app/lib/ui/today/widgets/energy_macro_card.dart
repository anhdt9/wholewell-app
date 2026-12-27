/// Thẻ Năng lượng ở Hôm nay: calo, tỷ lệ đạm, béo, bột đường.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import 'macro_table.dart';

class EnergyAndMacroCard extends StatelessWidget {
  final DailyReport report;
  final CautionLabels labels;
  final bool hideCalories;

  /// Ngày có món. Không có thì phần "Năng lượng đến từ" chỉ là câu "Chưa ghi bữa ăn nào", kể cả khi đã uống bổ sung.
  final bool hasFood;
  final bool isToday;

  /// Chất xơ của ngày (null khi nhóm của hồ sơ không có mức): dòng cuối bảng đạm, béo, carb.
  final NutrientStatus? fiber;
  final VoidCallback onOpenFiber;

  /// Bảng đạm, béo, carb đang mở khi cả ba nhóm trong khoảng (đặc tả today-compact, phần 3); ViewModel giữ trạng thái.
  final bool macroTableExpanded;

  /// Số buổi tập chưa có số calo, và ngày có buổi đã có số: chỉ toàn buổi chưa có số thì ghi "Chưa có số calo" thay vì
  /// 0 kcal (rà soát an toàn dinh dưỡng 11/12/2026, mục 8).
  final int workoutsMissingKcal;
  final bool hasWorkoutWithKcal;
  final VoidCallback onToggleMacroTable;

  const EnergyAndMacroCard({
    super.key,
    required this.report,
    required this.labels,
    required this.hideCalories,
    required this.hasFood,
    required this.isToday,
    required this.fiber,
    required this.onOpenFiber,
    this.macroTableExpanded = false,
    required this.onToggleMacroTable,
    this.workoutsMissingKcal = 0,
    this.hasWorkoutWithKcal = false,
  });

  /// Chất xơ là một phần của carb: dòng thứ tư của bảng, theo gam so với mức ước tính (chủ dự án chọn 07/12/2026).
  FiberLine? get _fiberLine => switch (fiber) {
    NutrientStatus(:final totalAmount, target: final t?) => FiberLine(
      grams: totalAmount,
      target: t.value,
      onTap: onOpenFiber,
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final r = report;
    final eer = r.eerKcal;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final l10n = AppLocalizations.of(context);

    return AppCard(
      icon: IconBadge(AppDuotone.energy, tone: context.dsColors.series3),
      title: hideCalories ? l10n.todayMacroHeader : l10n.todayEnergyHeader,
      child: _content(context, textScale, l10n, t, cs, r, eer),
    );
  }

  Widget _content(
    BuildContext context,
    double textScale,
    AppLocalizations l10n,
    TextTheme t,
    ColorScheme cs,
    DailyReport r,
    int? eer,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (!hideCalories) ...[
        LayoutBuilder(
          builder: (context, constraints) {
            // Màn 360 dp (trong thẻ còn 304): vòng 112 đặt cạnh số; chỉ xếp dọc khi chữ lớn hoặc thật hẹp (rà mật độ
            // 09/12/2026, D3).
            final stackGauge = textScale >= 1.3 || constraints.maxWidth < 260;
            final gauge = EnergyArcGauge(
              consumedKcal: r.energyInKcal,
              targetKcal: (eer ?? 0).toDouble(),
              size: constraints.maxWidth < 320 ? 112 : 128,
              hideCaloriesOverride: false,
              showTarget: false,
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StatLine(label: labels.calorieGoalLabel, value: eer == null ? l10n.todayNoValue : l10n.todayKcal(eer)),
                const SizedBox(height: AppSpacing.sm),
                _StatLine(
                  label: l10n.todayWorkoutBurn,
                  value: workoutsMissingKcal > 0 && !hasWorkoutWithKcal
                      ? l10n.workoutNoKcal
                      : l10n.todayKcal(r.energyOutWorkoutKcal.round()),
                ),
                if (eer != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(labels.calorieGoalExplainer, style: context.noteText),
                ],
                if (r.eerNotComputed != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(l10n.notComputedReason(r.eerNotComputed!, caution: labels.caution), style: context.noteText),
                ],
              ],
            );

            if (stackGauge) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: gauge),
                  const SizedBox(height: AppSpacing.md),
                  details,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                gauge,
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: details),
              ],
            );
          },
        ),
        if (r.foodsMissingEnergy > 0) ...[
          const SizedBox(height: AppSpacing.md),
          Text(l10n.todayMissingEnergy(r.foodsMissingEnergy), style: context.secondaryText),
        ],
        if (workoutsMissingKcal > 0 && hasWorkoutWithKcal) ...[
          const SizedBox(height: AppSpacing.md),
          Text(l10n.todayWorkoutMissingKcal(workoutsMissingKcal), style: context.secondaryText),
        ],
        const CardDivider(),
        Text(l10n.todayMacroHeader, style: t.titleSmall),
        const SizedBox(height: AppSpacing.sm),
      ],
      // Chưa ghi món, hay món đã ghi không có đạm, béo, carb (nước lọc, rượu mạnh): không có gì để so.
      if (!hasFood || r.macroRatioNotComputed == NotComputedReason.noMacroEnergy) ...[
        Text(
          hasFood
              ? l10n.reasonNoMacroEnergy
              : isToday
              ? l10n.todayNoFood
              : l10n.todayNoFoodDay,
          style: context.secondaryText,
        ),
        // Đã uống bột, viên chất xơ: Hôm nay chỉ có dòng này cho thấy lượng chất xơ, nên giữ lại.
        if (_fiberLine case final f? when f.grams > 0) ...[
          const SizedBox(height: AppSpacing.xs),
          MacroTable(shares: const [], swatch: (_) => (cs.primary, BarPattern.solid), fiber: f, showHeader: false),
        ],
      ]
      // Có món chưa rõ đủ số: không đánh giá tỷ lệ, chỉ nói lý do (đặc tả audit-ux-2026-12-04, mục 3).
      else if (r.macroRatioNotComputed != null)
        Text(l10n.todayMacroNotRated(r.foodsMissingMacros), style: context.secondaryText)
      else
        _MacroShareSection(
          macros: r.macros,
          alcoholPercent: r.alcoholPercentEnergy ?? 0,
          expanded: macroTableExpanded,
          onToggle: onToggleMacroTable,
          fiber: _fiberLine,
        ),
    ],
  );
}

class _StatLine extends StatelessWidget {
  final String label;
  final String value;
  const _StatLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.noteText),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(value, key: ValueKey(value), style: tabularNumberStyle(t.titleMedium)),
        ),
      ],
    );
  }
}

/// Thanh chồng "Năng lượng đến từ" và mỗi nhóm một dòng so với khoảng (đặc tả today-warnings-and-energy, mục 4).
/// Chỉ dựng khi tỷ lệ được đánh giá (`DailyReport.macroRatioNotComputed` là null), nên phần trăm luôn có.
///
/// Cả ba nhóm trong khoảng (đặc tả today-compact, phần 3): bảng thu thành hàng chú thích và dòng "Cả ba trong khoảng
/// khuyến nghị"; chạm dòng đó mở bảng đầy đủ (hàng chú thích ẩn vì bảng đã có ô màu), chạm lần nữa thu lại. Có nhóm
/// ngoài khoảng thì luôn là bảng đầy đủ. Dòng chất xơ luôn có.
///
/// Ngày có rượu, bia (đặc tả ruou-bia-nang-luong): phần "Cồn" ở cuối thanh, chú thích và bảng, không có khoảng khuyến
/// nghị. Dưới 1% sau khi làm tròn thì không hiện.
class _MacroShareSection extends StatelessWidget {
  final List<MacroShare> macros;
  final double alcoholPercent;
  final FiberLine? fiber;
  final bool expanded;
  final VoidCallback onToggle;
  const _MacroShareSection({
    required this.macros,
    required this.alcoholPercent,
    this.fiber,
    required this.expanded,
    required this.onToggle,
  });

  static const _order = ['protein', 'fat', 'carbohydrate'];

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final sorted = [
      for (final id in _order) ...macros.where((m) => m.macro == id),
      ...macros.where((m) => !_order.contains(m.macro)),
    ];
    (Color, BarPattern) style(String macro) => switch (macro) {
      'protein' => (ww.macroProtein, BarPattern.solid),
      'fat' => (ww.macroFat, BarPattern.stripes),
      'carbohydrate' => (ww.macroCarb, BarPattern.dots),
      'alcohol' => (ww.macroAlcohol, BarPattern.ticks),
      _ => (cs.primary, BarPattern.solid),
    };
    int pctOf(String id) => macros.where((m) => m.macro == id).firstOrNull?.percentEnergy?.round() ?? 0;
    final alcohol = alcoholPercent.round();
    final hasAlcohol = alcohol > 0;
    final allWithin = sorted.isNotEmpty && sorted.every((m) => m.status == RangeStatus.within);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MacroShareBar(
          segments: [
            for (final m in sorted)
              ShareSegment(fraction: m.percentEnergy! / 100, color: style(m.macro).$1, pattern: style(m.macro).$2),
            if (hasAlcohol)
              ShareSegment(fraction: alcoholPercent / 100, color: style('alcohol').$1, pattern: style('alcohol').$2),
          ],
          semanticsLabel: l10n.todayMacroBarSemantics(pctOf('protein'), pctOf('fat'), pctOf('carbohydrate'), alcohol),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!allWithin)
          MacroTable(shares: sorted, alcoholPercent: alcohol, swatch: style, fiber: fiber)
        else ...[
          AnimatedExpand(
            expanded: !expanded,
            child: _MacroLegend(shares: sorted, alcoholPercent: alcohol, swatch: style),
          ),
          _AllWithinToggle(
            expanded: expanded,
            // Dưới "Cồn 12%", câu "Trong khoảng khuyến nghị" dễ hiểu là cồn cũng đạt: nêu rõ ba chất được xét.
            label: hasAlcohol ? l10n.todayMacroAllWithinAlcohol : l10n.todayMacroAllWithin,
            semanticsLabel: l10n.todayMacroAllWithinSemantics(pctOf('protein'), pctOf('fat'), pctOf('carbohydrate')),
            onTap: onToggle,
          ),
          // Thu gọn: bảng chỉ còn dòng chất xơ (không có hàng tiêu đề "Khuyến nghị").
          if (fiber == null)
            AnimatedExpand(
              expanded: expanded,
              child: MacroTable(shares: sorted, alcoholPercent: alcohol, swatch: style, fiber: null, showHeader: true),
            )
          else
            AnimatedSize(
              duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              child: MacroTable(
                shares: expanded ? sorted : const [],
                alcoholPercent: expanded ? alcohol : 0,
                swatch: style,
                fiber: fiber,
                showHeader: expanded,
              ),
            ),
        ],
      ],
    );
  }
}

/// Hàng chú thích khi bảng thu gọn: ô màu và "{nhóm} {phần trăm}" của từng nhóm, tự xuống dòng khi chữ lớn. Trình đọc
/// màn hình đọc phần trăm ở dòng tóm tắt, nên hàng này không đọc.
class _MacroLegend extends StatelessWidget {
  const _MacroLegend({required this.shares, required this.alcoholPercent, required this.swatch});

  final List<MacroShare> shares;

  /// Phần cồn đã làm tròn; 0 thì không hiện.
  final int alcoholPercent;
  final (Color, BarPattern) Function(String macro) swatch;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return ExcludeSemantics(
      child: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.xs,
        children: [
          for (final (id, percent) in [
            for (final s in shares) (s.macro, s.percentEnergy!.round()),
            if (alcoholPercent > 0) ('alcohol', alcoholPercent),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShareSwatch(color: swatch(id).$1, pattern: swatch(id).$2),
                const SizedBox(width: AppSpacing.sm),
                Text(l10n.todayMacroLegendItem(l10n.macroName(id), percent), style: tabularNumberStyle(t.bodyMedium)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Dòng "✓ Cả ba trong khoảng khuyến nghị ⌄/⌃": một nút cao 40 dp, mở hoặc thu bảng đạm, béo, carb.
class _AllWithinToggle extends StatelessWidget {
  const _AllWithinToggle({
    required this.expanded,
    required this.label,
    required this.semanticsLabel,
    required this.onTap,
  });

  final bool expanded;
  final String label;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ww = context.wwColors;
    // Nút riêng (container): không gộp vào nhãn của cả thẻ Năng lượng.
    return Semantics(
      container: true,
      button: true,
      expanded: expanded,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.row),
          child: Row(
            children: [
              Icon(AppIcons.checkCircle, size: 16, color: ww.inRange),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(label, style: t.bodyMedium)),
              const SizedBox(width: AppSpacing.sm),
              Chevron.expand(expanded: expanded),
            ],
          ),
        ),
      ),
    );
  }
}
