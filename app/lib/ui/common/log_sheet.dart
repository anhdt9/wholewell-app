import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';
import 'common_widgets.dart';
import '../core/push_once.dart';

/// Bảng Ghi bốn thẻ (`Món ăn`, `Bổ sung`, `Nước`, `Buổi tập`), mỗi thẻ ≥ 96 dp; ghi cho ngày đang xem [day].
Future<void> showLogSheet(BuildContext context, {required DateTime day, required bool isToday}) {
  final l10n = AppLocalizations.of(context);
  final dayLabel = fmtShortDay(l10n, day);
  final t = Theme.of(context).textTheme;
  final cs = Theme.of(context).colorScheme;
  final ww = context.wwColors;

  // Khoảng cách gọn để bốn thẻ vừa nửa màn trên máy 360 × 640 dp (bảng đáy chỉ mở nửa màn lúc đầu).
  return showDsBottomSheet<void>(
    context: context,
    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
    builder: (ctx) {
      Widget tile(IconData icon, Color accent, String label, String location) => Expanded(
        child: _LogTile(
          icon: icon,
          accent: accent,
          label: label,
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(ctx).pop();
            unawaited(context.pushOnce<void>(location));
          },
        ),
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.logSheetTitle(dayLabel),
              style: t.titleMedium?.copyWith(fontWeight: isToday ? null : FontWeight.w700),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                tile(Symbols.restaurant, ww.macroProtein, l10n.logSheetFood, AppRoutes.addFood),
                const SizedBox(width: AppSpacing.md),
                tile(Symbols.pill, ww.supplementSource, l10n.logSheetSupplement, AppRoutes.logSupplement),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                tile(Symbols.water_drop, cs.primary, l10n.logSheetWater, AppRoutes.logWater),
                const SizedBox(width: AppSpacing.md),
                tile(Symbols.steps, ww.macroFat, l10n.logSheetWorkout, AppRoutes.logWorkout),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _LogTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final VoidCallback onTap;

  const _LogTile({required this.icon, required this.accent, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 96),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(label, style: Theme.of(context).textTheme.titleSmall, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}
