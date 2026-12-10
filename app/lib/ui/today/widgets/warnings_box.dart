/// Khung "Cảnh báo hôm nay": chất vượt giới hạn an toàn, đường bổ sung quá mức mỗi bữa.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';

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
    final title = t.titleMedium?.copyWith(color: fg);
    // Hai dòng như mục một chất (đặc tả today-compact, phần 1); không chạm được.
    return NoticeCard(
      tone: NoticeTone.warning,
      firstLineStyle: title,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(l10n.todaySugarHeader, style: title)),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                isToday
                    ? l10n.todaySugarTotal(fmt(sugar.addedSugarG))
                    : l10n.todaySugarTotalDay(fmt(sugar.addedSugarG)),
                textAlign: TextAlign.end,
                style: tabularNumberStyle(title),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.todaySugarMealsOver(
            fmt(maxMeal),
            [for (final a in sugar.mealsOverLimit) l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams))]
                .join(', '),
          ),
          style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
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

/// Một chất vượt giới hạn an toàn trong khung "Cảnh báo hôm nay" (đặc tả today-compact, phần 1): dòng đầu là tên chất và
/// lượng đỏ, dòng sau là giới hạn và phần trăm vượt (kèm phạm vi khi giới hạn chỉ tính một phần). Chạm cả mục mở Chi tiết
/// chất. Lượng từ bổ sung và từ món ăn chỉ còn ở bảng chuông và Chi tiết chất (quyết định 1).
class UlWarningRow extends StatelessWidget {
  const UlWarningRow({super.key, required this.flag, required this.pack, required this.onOpen});

  final UlFlag flag;
  final ReferencePack pack;
  final VoidCallback onOpen;

  static String? _scope(AppLocalizations l10n, UlScope s) => switch (s) {
    UlScope.total => null,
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
    final pct = f.percentOver.round();
    final amount = l10n.todayUlAmount(n(f.amount), unit);
    final scope = _scope(l10n, f.scope);
    final semantics = [
      l10n.todayUlRowSemantics(def.nameVi, amount, l10n.todayUlAmount(n(f.ul), unit), pct),
      ?scope,
    ].join(', ');
    // Mỗi mục một nút riêng (container): không gộp vào nhãn của cả khung.
    return Semantics(
      container: true,
      button: true,
      label: '$semantics. ${l10n.todayUlSeeDetail}',
      onTap: onOpen,
      excludeSemantics: true,
      child: NoticeCard(
        tone: NoticeTone.warning,
        accentColor: red,
        // Tên chất, lượng: cỡ tiêu đề thẻ lưu ý (15/22 đậm 600, thiết kế dai-tu-giao-dien).
        firstLineStyle: t.titleSmall,
        onTap: onOpen,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(def.nameVi, style: t.titleSmall?.copyWith(color: fg)),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(amount, style: tabularNumberStyle(t.titleSmall?.copyWith(color: red))),
              const SizedBox(width: AppSpacing.xs),
              Icon(Symbols.chevron_right, size: 20, color: fg),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: l10n.todayUlLimitPart(n(f.ul), unit)),
                TextSpan(
                  text: l10n.todayUlExcessPct(pct),
                  style: TextStyle(color: red, fontWeight: FontWeight.w500),
                ),
                if (scope != null) TextSpan(text: l10n.todayUlScopeAppend(scope)),
              ],
            ),
            style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// Nhắc giờ có thể trễ vì máy chưa cho đặt báo thức chính xác (đặc tả exact-reminder-notice). Không dùng màu cảnh báo
/// để không tranh chỗ với thẻ vượt giới hạn an toàn.
