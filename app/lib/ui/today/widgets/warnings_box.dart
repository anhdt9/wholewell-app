/// Khung "Cảnh báo hôm nay": chất vượt giới hạn an toàn, đường bổ sung quá mức mỗi bữa.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';
import 'ul_source_text.dart';

class SugarOverCard extends StatelessWidget {
  const SugarOverCard({super.key, required this.sugar, required this.maxMeal, required this.isToday});

  final SugarCheck sugar;
  final double maxMeal;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final fg = context.wwColors.onWarningContainer;
    final l10n = AppLocalizations.of(context);
    final small = t.bodySmall?.copyWith(color: fg);
    return NoticeCard(
      tone: NoticeTone.warning,
      title: l10n.todaySugarHeader,
      children: [
        Text(
          isToday ? l10n.todaySugarTotal(fmt(sugar.addedSugarG)) : l10n.todaySugarTotalDay(fmt(sugar.addedSugarG)),
          style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg, fontWeight: FontWeight.w500)),
        ),
        Text(
          l10n.todaySugarMealsOver(
            fmt(maxMeal),
            [for (final a in sugar.mealsOverLimit) l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams))]
                .join(', '),
          ),
          style: tabularNumberStyle(small),
        ),
        if (sugar.unknownSugarFoods.isNotEmpty)
          Text(l10n.todaySugarUnknown(sugar.unknownSugarFoods.length), style: small),
      ],
    );
  }
}

/// Khung "Cảnh báo hôm nay": tiêu đề, số cảnh báo, ✕ đóng cả khung; bên trong là từng thẻ cảnh báo.
class WarningsBox extends StatelessWidget {
  const WarningsBox({super.key, required this.count, required this.onClose, required this.children, this.footer});

  final int count;
  final VoidCallback onClose;
  final List<Widget> children;

  /// Câu khuyên chung ở cuối khung; null: không có.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ww = context.wwColors;
    final fg = ww.onWarningContainer;
    // Một thẻ cảnh báo duy nhất (M3 không lồng card, rà soát 08/12/2026): các mục bên trong cùng nền nên phẳng, ngăn
    // nhau bằng đường kẻ mảnh.
    return Card.filled(
      margin: EdgeInsets.zero,
      color: ww.warningContainer,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.lg, AppSpacing.xs, AppSpacing.xs, 0),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(l10n.todayWarningsTitle(count), style: t.titleSmall?.copyWith(color: fg)),
                  ),
                ),
                IconButton(
                  tooltip: l10n.todayAlertHideTooltip,
                  icon: const Icon(Symbols.close),
                  color: fg,
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          for (final (i, c) in children.indexed) ...[
            if (i > 0)
              Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg, color: fg.withValues(alpha: 0.2)),
            c,
          ],
          if (footer case final text?)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
              child: Text(text, style: t.bodySmall?.copyWith(color: fg)),
            ),
        ],
      ),
    );
  }
}

class UlBanner extends StatelessWidget {
  final UlFlag flag;
  final UlSourceSplit? split;
  final ReferencePack pack;
  final ValueChanged<String> onOpenNutrient;
  const UlBanner({
    super.key,
    required this.flag,
    required this.split,
    required this.pack,
    required this.onOpenNutrient,
  });

  static String _scope(AppLocalizations l10n, UlScope s) => switch (s) {
    UlScope.total => l10n.todayUlScopeTotal,
    UlScope.supplement => l10n.todayUlScopeSupplement,
    UlScope.synthetic => l10n.todayUlScopeSynthetic,
  };

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    // Chữ đỏ trên nền hổ phách: đạt 4,5:1 cả giao diện tối (kiểm giao diện 03/12/2026).
    final red = ww.scheme.error;
    final fg = ww.onWarningContainer;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final f = flag;
    final def = pack.nutrients[f.nutrientId]!;
    final nu = NutrientUnits.of(context);
    final unit = nu.unit(def);
    String n(double v) => nu.text(def.id, v);
    final scope = _scope(l10n, f.scope);
    final source = ulSourceLine(l10n, split, unit, format: n);
    final note = t.bodySmall?.copyWith(color: fg);
    return NoticeCard(
      tone: NoticeTone.warning,
      accentColor: red,
      actions: [
        TextButton.icon(
          onPressed: () => onOpenNutrient(f.nutrientId),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Symbols.chevron_right),
          label: Text(l10n.todayUlSeeDetail),
        ),
      ],
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(def.nameVi, style: t.titleMedium?.copyWith(color: fg)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(l10n.todayUlAmount(n(f.amount), unit), style: tabularNumberStyle(t.titleMedium?.copyWith(color: red))),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: l10n.todayUlLimitPart(n(f.ul), unit)),
              TextSpan(
                text: l10n.todayUlExcessPart(n(f.excess), unit, f.percentOver.round()),
                style: TextStyle(color: red, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
        ),
        if (f.scope != UlScope.total) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(scope.isEmpty ? scope : scope[0].toUpperCase() + scope.substring(1), style: note),
        ],
        // Nguồn của lượng vượt; câu khuyên theo nguồn (đặc tả alerts-improve-1, mục A).
        if (source != null) ...[const SizedBox(height: AppSpacing.xs), Text(source, style: tabularNumberStyle(note))],
      ],
    );
  }
}

/// Nhắc giờ có thể trễ vì máy chưa cho đặt báo thức chính xác (đặc tả exact-reminder-notice). Không dùng màu cảnh báo
/// để không tranh chỗ với thẻ vượt giới hạn an toàn.
