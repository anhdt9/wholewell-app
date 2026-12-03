/// Tạm trong lúc chuyển từng màn sang Material 3 (đặc tả ui-dong-bo). Xóa tệp này khi màn cuối chuyển xong.
library;

import 'package:design_system/design_system.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

Future<T?> showAppModalSheet<T>({required BuildContext context, required WidgetBuilder builder}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(top: false, child: builder(ctx)),
      ),
    );

List<ButtonSegment<Meal>> enabledMealSegments(
  AppLocalizations l10n,
  DayTimesSettings settings, {
  Meal? alwaysInclude,
}) => [
  if (settings.hasBreakfast || alwaysInclude == Meal.breakfast)
    ButtonSegment(value: Meal.breakfast, label: Text(l10n.mealBreakfastShort)),
  if (settings.hasLunch || alwaysInclude == Meal.lunch)
    ButtonSegment(value: Meal.lunch, label: Text(l10n.mealLunchShort)),
  if (settings.hasDinner || alwaysInclude == Meal.dinner)
    ButtonSegment(value: Meal.dinner, label: Text(l10n.mealDinnerShort)),
  ButtonSegment(value: Meal.snack, label: Text(l10n.mealSnackShort)),
];

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.margin,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card.outlined(
      margin: margin ?? EdgeInsets.zero,
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mediumRadius,
        side: BorderSide(color: borderColor ?? cs.outlineVariant),
      ),
      child: Padding(
        padding: padding,
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
