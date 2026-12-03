/// Màn Chi tiết chất, route `/nutrient/:id`: 2 tổng (mức khuyến nghị và giới hạn an toàn), đóng góp trong ngày và
/// biểu đồ 7 ngày qua.
library;

import 'dart:math' as math;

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

class NutrientDetailScreen extends StatefulWidget {
  const NutrientDetailScreen({super.key, required this.viewModel});

  final NutrientDetailViewModel viewModel;

  @override
  State<NutrientDetailScreen> createState() => _NutrientDetailScreenState();
}

class _NutrientDetailScreenState extends State<NutrientDetailScreen> {
  /// Định dạng lượng theo đơn vị hiển thị, gán ở mỗi lần dựng.
  String Function(double) _amt = fmt;
  bool _sevenDayMode = false;

  /// Nhóm đóng góp đang mở (theo khóa gộp); thu gọn khi đổi chế độ hay rời màn.
  final Set<Object> _expanded = {};

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.viewModel, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = widget.viewModel;
    final def = vm.def;
    final group = vm.group;
    final statusToday = vm.todayStatus;
    if (!vm.loaded) {
      return Scaffold(
        appBar: AppBar(title: Text(def?.nameVi ?? l10n.nutrientDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (def == null || group == null || statusToday == null) {
      return Scaffold(
        appBar: AppBar(title: Text(def?.nameVi ?? l10n.nutrientDetailTitle)),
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
    final target = activeStatus.target;
    final foodAndFortified = activeStatus.foodAmount + activeStatus.fortifiedAmount;
    final ulExceeded = activeStatus.ul != null && activeStatus.ulAmount > activeStatus.ul!;
    final groups = vm.contributionGroups;

    return Scaffold(
      appBar: AppBar(title: Text(def.nameVi)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxl),
        children: [
          if (caution) ...[SafetyNote(message: l10n.cautionBanner), const SizedBox(height: AppSpacing.md)],
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment<bool>(value: false, label: Text(l10n.nutrientModeToday)),
                ButtonSegment<bool>(value: true, label: Text(l10n.nutrientMode7Days)),
              ],
              selected: {_sevenDayMode},
              onSelectionChanged: (sel) => setState(() {
                _sevenDayMode = sel.first;
                _expanded.clear();
              }),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _sevenDayMode
                      ? l10n.nutrientAverage(vm.loggedDaysCount, _amt(activeStatus.totalAmount), u)
                      : l10n.nutrientTotal(_amt(activeStatus.totalAmount), u),
                  style: tabularNumberStyle(t.titleMedium),
                ),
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
                    Text(l10n.nutrientEstimateNote, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ],
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _SourceDotLabel(color: ww.foodSource, text: l10n.nutrientFromFood(_amt(foodAndFortified), u)),
                    _SourceDotLabel(
                      color: ww.supplementSource,
                      text: l10n.nutrientFromSupplement(_amt(activeStatus.supplementAmount), u),
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.xl),
                Text(l10n.nutrientUlHeader, style: t.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                if (activeStatus.ul != null) ...[
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.nutrientUlAmount(_amt(activeStatus.ulAmount), _amt(activeStatus.ul!), u),
                        style: tabularNumberStyle(
                          t.titleMedium?.copyWith(color: ulExceeded ? ww.onWarningContainer : cs.onSurface),
                        ),
                      ),
                      if (ulExceeded)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                          decoration: BoxDecoration(
                            color: ww.warningContainer,
                            borderRadius: AppRadius.pillRadius,
                            border: Border.all(color: ww.warningBorder),
                          ),
                          child: Text(
                            l10n.nutrientUlExceeded,
                            style: t.labelSmall?.copyWith(color: ww.onWarningContainer, fontWeight: FontWeight.w600),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(_ulScopeDescription(l10n, def), style: t.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(l10n.nutrientNoMedicines, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ] else
                  Text(l10n.nutrientNoUl, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          // Thư viện món hầu như không có số liệu chất này (đặc tả later-batch-1, mục 4): ghi chú trung tính.
          if (vm.lacksFoodData) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(LucideIcons.info, size: 16, color: cs.onSurfaceVariant),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.nutrientNoFoodDataNote(def.nameVi.toLowerCase()),
                    style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
          if (def.id == 'iron') ...[const SizedBox(height: AppSpacing.md), SafetyNote(message: l10n.nutrientIronNote)],
          const SizedBox(height: AppSpacing.lg),
          if (!_sevenDayMode) ...[
            Text(l10n.nutrientContribHeader, style: t.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (groups.isEmpty)
              SurfaceCard(
                child: Text(
                  l10n.nutrientContribEmpty(def.nameVi),
                  style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              )
            else
              SurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                // Nhóm cách nhau 8 dp, không đường kẻ (đặc tả later-batch-1, mục 2).
                child: Column(
                  children: [
                    for (var i = 0; i < groups.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.sm),
                      // Một lần (kể cả lần có nhiều dạng cùng chất): từng dòng như trước.
                      if (groups[i].count == 1)
                        for (final (j, line) in groups[i].lines.indexed) ...[
                          if (j > 0) const SizedBox(height: AppSpacing.sm),
                          _contributionTile(l10n, line, u, scopedUl: vm.hasScopedUl, t: t),
                        ]
                      else
                        _groupTile(l10n, groups[i], u, scopedUl: vm.hasScopedUl, t: t, cs: cs),
                    ],
                  ],
                ),
              ),
          ] else ...[
            Text(l10n.nutrient7DaysHeader, style: t.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _SevenDayChartCard(
              days: vm.sevenDays,
              targetValue: target?.value,
              caution: caution,
              ulValue: activeStatus.ul,
              unit: u,
              format: _amt,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(_groupDescription(l10n, group), style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.pushOnce<void>(AppRoutes.sources()),
              child: Text(l10n.nutrientSourcesLink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contributionTile(
    AppLocalizations l10n,
    NutrientContribution c,
    String u, {
    required bool scopedUl,
    required TextTheme t,
  }) {
    final (title, detail) = switch (c) {
      DoseContribution() => (
        l10n.nutrientDoseTitle(c.name ?? l10n.nutrientDoseDefaultName, fmt(c.servings)),
        [
          l10n.nutrientSourceSupplement,
          if (c.formName != null) l10n.nutrientForm(c.formName!),
          if (c.formName == null && c.formUncertain) l10n.nutrientForm(l10n.nutrientFormUnknown),
          if (c.labelAmount != null && c.labelUnit != null)
            l10n.nutrientLabelAmount(fmt(c.labelAmount!), unitLabel(c.labelUnit!)),
        ].join(' · '),
      ),
      FoodContribution() => (
        l10n.nutrientFoodTitle(c.name, portionQtyText(fmt(c.portionQty), c.portionUnit), c.portionUnit),
        c.fortified ? l10n.nutrientSourceFortified : l10n.nutrientSourceFood,
      ),
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(
        [detail, if (scopedUl) c.countsTowardUl ? l10n.nutrientCountsUl : l10n.nutrientNotCountsUl].join(' · '),
      ),
      trailing: Text('${_amt(c.amount)} $u', style: tabularNumberStyle(t.titleSmall)),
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
    final header = ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 48,
      title: Text(g.name ?? l10n.nutrientDoseDefaultName),
      subtitle: Text(
        [detail, if (scopedUl) g.countsTowardUl ? l10n.nutrientCountsUl : l10n.nutrientNotCountsUl].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${_amt(g.amount)} $u', style: tabularNumberStyle(t.titleSmall)),
          if (expandable) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 20, color: cs.onSurfaceVariant),
          ],
        ],
      ),
      onTap: expandable ? () => setState(() => expanded ? _expanded.remove(g.key) : _expanded.add(g.key)) : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (expandable)
          // Material trong suốt: hiệu ứng chạm vẽ trên nền thẻ (thẻ có màu nền riêng).
          Material(
            type: MaterialType.transparency,
            child: Semantics(expanded: expanded, onTapHint: l10n.nutrientGroupExpandHint, child: header),
          )
        else
          header,
        if (expanded)
          for (final o in g.occurrences)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.lg, bottom: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(switch (o.first) {
                      final DoseContribution d => l10n.nutrientDoseTitle(fmtTime24(d.at), fmt(d.servings)),
                      final FoodContribution f => l10n.nutrientFoodTitle(
                        fmtTime24(f.at),
                        portionQtyText(fmt(f.portionQty), f.portionUnit),
                        f.portionUnit,
                      ),
                    }, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text('${_amt(o.amount)} $u', style: tabularNumberStyle(t.bodyMedium)),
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

class _SourceDotLabel extends StatelessWidget {
  final Color color;
  final String text;
  const _SourceDotLabel({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: tabularNumberStyle(t.bodySmall))),
      ],
    );
  }
}

class _SevenDayChartCard extends StatelessWidget {
  final List<({DateTime day, double amount})> days;
  final double? targetValue;

  /// Chế độ thận trọng: đường mức khuyến nghị gọi là mức tham chiếu.
  final bool caution;
  final double? ulValue;
  final String unit;

  /// Định dạng lượng theo đơn vị hiển thị.
  final String Function(double) format;

  const _SevenDayChartCard({
    required this.days,
    required this.targetValue,
    required this.caution,
    required this.ulValue,
    required this.unit,
    required this.format,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (days.isEmpty) {
      return SurfaceCard(child: Text(l10n.nutrient7DaysEmpty));
    }

    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;

    final values = days;
    final maxData = values.fold<double>(0, (m, v) => v.amount > m ? v.amount : m);
    final showUlLine = ulValue != null && ulValue! > 0 && maxData >= 0.7 * ulValue!;
    final rawPeak = [
      maxData,
      if (targetValue != null && targetValue! > 0) targetValue!,
      if (showUlLine) ulValue!,
    ].fold<double>(0, math.max);
    final scaleMax = rawPeak <= 0 ? 1.0 : rawPeak * 1.15;

    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 156,
            child: CustomPaint(
              painter: _SevenDayColumnsPainter(
                amounts: [for (final v in values) v.amount],
                scaleMax: scaleMax,
                targetValue: targetValue,
                ulValue: showUlLine ? ulValue : null,
                pastBarColor: cs.primary.withValues(alpha: 0.40),
                latestBarColor: cs.primary,
                trackColor: ww.subtleSurface,
                targetLineColor: cs.onSurfaceVariant.withValues(alpha: 0.65),
                ulLineColor: ww.warningBorder,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Semantics(
                    label: l10n.nutrientDaySemantics(
                      values[i].day.day,
                      values[i].day.month,
                      format(values[i].amount),
                      unit,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final style = tabularNumberStyle(
                          t.labelSmall?.copyWith(
                            fontWeight: i == values.length - 1 ? FontWeight.w600 : FontWeight.w400,
                            color: i == values.length - 1 ? cs.onSurface : cs.onSurfaceVariant,
                          ),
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
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              children: [
                if (targetValue != null && targetValue! > 0)
                  _DashedLegendItem(
                    color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                    text: caution
                        ? l10n.nutrientTargetLegendCaution(format(targetValue!), unit)
                        : l10n.nutrientTargetLegend(format(targetValue!), unit),
                  ),
                if (showUlLine)
                  _DashedLegendItem(color: ww.warningBorder, text: l10n.nutrientUlLegend(format(ulValue!), unit)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DashedLegendItem extends StatelessWidget {
  final Color color;
  final String text;
  const _DashedLegendItem({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 2, color: color),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: tabularNumberStyle(t.bodySmall))),
      ],
    );
  }
}

class _SevenDayColumnsPainter extends CustomPainter {
  final List<double> amounts;
  final double scaleMax;
  final double? targetValue;
  final double? ulValue;
  final Color pastBarColor;
  final Color latestBarColor;
  final Color trackColor;
  final Color targetLineColor;
  final Color ulLineColor;

  const _SevenDayColumnsPainter({
    required this.amounts,
    required this.scaleMax,
    required this.targetValue,
    required this.ulValue,
    required this.pastBarColor,
    required this.latestBarColor,
    required this.trackColor,
    required this.targetLineColor,
    required this.ulLineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (amounts.isEmpty || size.width <= 0 || size.height <= 0) return;

    final baselineY = size.height;
    final slotW = size.width / amounts.length;
    final barW = math.min(26.0, slotW * 0.54);

    for (var i = 0; i < amounts.length; i++) {
      final centerX = slotW * i + slotW / 2;
      final left = centerX - barW / 2;
      final ratio = scaleMax <= 0 ? 0.0 : (amounts[i] / scaleMax).clamp(0.0, 1.0);
      final barH = ratio > 0 ? math.max(4.0, size.height * ratio) : 2.0;
      final top = baselineY - barH;
      final rect = Rect.fromLTWH(left, top, barW, barH);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      final isLatest = i == amounts.length - 1;
      final color = ratio == 0 ? trackColor : (isLatest ? latestBarColor : pastBarColor);
      canvas.drawRRect(rrect, Paint()..color = color);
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
    return scaleMax != oldDelegate.scaleMax ||
        targetValue != oldDelegate.targetValue ||
        ulValue != oldDelegate.ulValue ||
        pastBarColor != oldDelegate.pastBarColor ||
        latestBarColor != oldDelegate.latestBarColor ||
        trackColor != oldDelegate.trackColor ||
        targetLineColor != oldDelegate.targetLineColor ||
        ulLineColor != oldDelegate.ulLineColor;
  }
}
