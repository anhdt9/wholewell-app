import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';
import 'common_widgets.dart';
import '../core/push_once.dart';

/// Bảng Ghi: bốn thẻ `Món ăn`, `Bổ sung`, `Nước`, `Buổi tập` (ô biểu tượng theo trụ cột, tên cùng hàng), hai thẻ mỗi hàng;
/// ghi cho ngày đang xem [day].
Future<void> showLogSheet(BuildContext context, {required DateTime day}) {
  final l10n = AppLocalizations.of(context);
  return showDsBottomSheet<void>(
    context: context,
    // Ngày cũ: "Ghi bù cho {ngày}" (thiết kế ux-ra-soat-21-12, mục C).
    header: (_) => SheetTitle(
      DateUtils.isSameDay(day, clock.now())
          ? l10n.logSheetTitle(fmtShortDay(l10n, day))
          : l10n.logSheetBackfillTitle(fmtShortDay(l10n, day)),
    ),
    builder: (ctx) {
      final ds = ctx.dsColors;
      Widget tile(DuotoneIconData icon, DsTone tone, String label, String location) => Expanded(
        child: AppCard(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(ctx).pop();
            unawaited(context.pushOnce<void>(location));
          },
          child: Row(
            children: [
              IconBadge(icon, tone: tone),
              const SizedBox(width: AppSize.rowGap),
              Expanded(child: Text(label, style: Theme.of(ctx).textTheme.titleSmall)),
            ],
          ),
        ),
      );
      Widget pair(Widget first, Widget second) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first,
            const SizedBox(width: AppSpacing.md),
            second,
          ],
        ),
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pair(
            tile(AppDuotone.food, ds.brand, l10n.logSheetFood, AppRoutes.addFood),
            tile(AppDuotone.supplement, ds.series2, l10n.logSheetSupplement, AppRoutes.logSupplement),
          ),
          const SizedBox(height: AppSpacing.md),
          pair(
            tile(AppDuotone.water, ds.series4, l10n.logSheetWater, AppRoutes.logWater),
            tile(AppDuotone.workout, ds.series5, l10n.logSheetWorkout, AppRoutes.logWorkout),
          ),
        ],
      );
    },
  );
}
