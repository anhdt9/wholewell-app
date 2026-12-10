/// Khung "Cảnh báo hôm nay": chất vượt giới hạn an toàn, đường bổ sung quá mức mỗi bữa.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/nutrient_units.dart';
import '../../labels.dart';

/// Khung "Cảnh báo hôm nay": một thẻ nhóm nền nhạt, mỗi cảnh báo một dòng; tiêu đề có số cảnh báo, ✕ đóng cả khung. Có
/// chất vượt giới hạn an toàn ([danger]) thì màu nguy hiểm, chỉ có đường bổ sung thì màu chú ý.
class WarningsBox extends StatelessWidget {
  const WarningsBox({
    super.key,
    required this.count,
    required this.danger,
    required this.onClose,
    required this.children,
    this.footer,
  });

  final int count;
  final bool danger;
  final VoidCallback onClose;
  final List<Widget> children;

  /// Câu khuyên chung ở cuối khung; null: không có.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final tone = danger ? ds.danger : ds.warning;
    return GroupCard(
      tone: tone,
      dividerInset: GroupCard.textRowTextInset,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md - AppSize.iconButtonInset,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              ExcludeSemantics(child: Icon(Symbols.warning, size: 20, color: tone.onContainer)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(l10n.todayWarningsTitle(count), style: t.titleSmall?.copyWith(color: tone.onContainer)),
                ),
              ),
              IconButton(
                tooltip: l10n.todayAlertHideTooltip,
                icon: const Icon(Symbols.close),
                color: tone.onContainer,
                onPressed: onClose,
              ),
            ],
          ),
        ),
        ...children,
        if (footer case final text?)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(text, style: t.bodySmall),
          ),
      ],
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
    final red = context.dsColors.danger.text;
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
      child: InkWell(
        onTap: onOpen,
        child: _WarningLines(
          title: def.nameVi,
          amount: amount,
          amountColor: red,
          chevron: true,
          details: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: l10n.todayUlLimitPart(n(f.ul), unit)),
                  TextSpan(
                    text: l10n.todayUlExcessPct(pct),
                    style: t.labelMedium?.copyWith(color: red),
                  ),
                  if (scope != null) TextSpan(text: l10n.todayUlScopeAppend(scope)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bố cục một mục trong khung cảnh báo: tên và lượng cùng hàng (chữ lớn thì lượng xuống dưới), các câu bên dưới rộng hết
/// thẻ; mũi tên ở đuôi khi mục mở được.
class _WarningLines extends StatelessWidget {
  const _WarningLines({
    required this.title,
    required this.amount,
    required this.amountColor,
    required this.details,
    this.chevron = false,
  });

  final String title;
  final String amount;
  final Color amountColor;
  final List<Widget> details;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              style: tabularNumberStyle(t.bodyMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ResponsiveStatRow(
                    leading: Text(title, style: ListRow.titleStyle(context)),
                    trailing: Text(amount, style: tabularNumberStyle(t.titleSmall?.copyWith(color: amountColor))),
                  ),
                  ...details,
                ],
              ),
            ),
          ),
          if (chevron) ...[
            const SizedBox(width: AppSpacing.sm),
            Icon(Symbols.chevron_right, color: context.dsColors.textSecondary),
          ],
        ],
      ),
    );
  }
}

/// Đường bổ sung quá mức mỗi bữa trong khung "Cảnh báo hôm nay": hai dòng như mục một chất (đặc tả today-compact, phần 1);
/// không chạm được.
class SugarOverRow extends StatelessWidget {
  const SugarOverRow({super.key, required this.sugar, required this.maxMeal, required this.isToday});

  final SugarCheck sugar;
  final double maxMeal;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _WarningLines(
      title: l10n.todaySugarHeader,
      amount: isToday ? l10n.todaySugarTotal(fmt(sugar.addedSugarG)) : l10n.todaySugarTotalDay(fmt(sugar.addedSugarG)),
      amountColor: context.dsColors.warning.text,
      details: [
        Text(
          l10n.todaySugarMealsOver(
            fmt(maxMeal),
            [for (final a in sugar.mealsOverLimit) l10n.todaySugarMealItem(l10n.mealInSentence(a.meal), fmt(a.grams))]
                .join(', '),
          ),
        ),
        if (sugar.unknownSugarFoods.isNotEmpty)
          Text(l10n.todaySugarUnknown(sugar.unknownSugarFoods.length), style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
