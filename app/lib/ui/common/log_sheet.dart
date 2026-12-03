import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';
import 'common_widgets.dart';
import '../core/push_once.dart';

/// Bảng Ghi 4 ô (`Món ăn`, `Bổ sung`, `Nước`, `Buổi tập`), bo 16 dp, mỗi ô ≥ 96 dp; ghi cho ngày đang xem [day].
Future<void> showLogSheet(BuildContext context, {required DateTime day, required bool isToday}) {
  final l10n = AppLocalizations.of(context);
  final dayLabel = fmtShortDay(l10n, day);
  final t = Theme.of(context).textTheme;
  final cs = Theme.of(context).colorScheme;
  final ww = context.wwColors;

  void open(String location) {
    unawaited(HapticFeedback.selectionClick());
    Navigator.of(context).pop();
    unawaited(context.pushOnce<void>(location));
  }

  return showAppModalSheet<void>(
    context: context,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.logSheetTitle(dayLabel),
            style: (t.titleMedium ?? const TextStyle()).copyWith(
              fontWeight: isToday ? FontWeight.w600 : FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _LogTile(
                  icon: LucideIcons.utensils,
                  accent: ww.macroProtein,
                  label: l10n.logSheetFood,
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    Navigator.of(context).pop();
                    unawaited(context.pushOnce<void>(AppRoutes.addFood));
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _LogTile(
                  icon: LucideIcons.pill,
                  accent: ww.supplementSource,
                  label: l10n.logSheetSupplement,
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    Navigator.of(context).pop();
                    unawaited(context.pushOnce<void>(AppRoutes.logSupplement));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _LogTile(
                  icon: LucideIcons.droplet,
                  accent: cs.primary,
                  label: l10n.logSheetWater,
                  onTap: () => open(AppRoutes.logWater),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _LogTile(
                  icon: LucideIcons.footprints,
                  accent: ww.macroFat,
                  label: l10n.logSheetWorkout,
                  onTap: () => open(AppRoutes.logWorkout),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _LogTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final VoidCallback onTap;

  const _LogTile({required this.icon, required this.accent, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;
    return Material(
      color: ww.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardRadius,
        side: BorderSide(color: ww.outlineSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 100),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), shape: BoxShape.circle),
                  child: Icon(icon, size: 22, color: accent),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(label, style: t.titleSmall, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
