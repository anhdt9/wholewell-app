/// Gợi ý ở Hôm nay khi ngày chưa ghi gì.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

class EmptyTodayHintCard extends StatelessWidget {
  final VoidCallback onLogFood;
  final VoidCallback onAddSupplement;
  const EmptyTodayHintCard({super.key, required this.onLogFood, required this.onAddSupplement});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.todayEmptyTitle, style: t.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.todayEmptyBody, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onLogFood,
                  icon: const Icon(Symbols.restaurant),
                  label: Text(l10n.todayEmptyLogFood),
                ),
                TextButton.icon(
                  onPressed: onAddSupplement,
                  icon: const Icon(Symbols.pill),
                  label: Text(l10n.todayEmptyAddSupplement),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
