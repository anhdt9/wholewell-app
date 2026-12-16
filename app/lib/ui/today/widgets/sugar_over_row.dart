/// Dòng đường bổ sung quá mức mỗi bữa trong khung "Cảnh báo hôm nay".
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../common/warnings_box.dart';
import '../../labels.dart';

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
    return WarningLines(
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
