import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Chưa dùng được (dưới tuổi tối thiểu, mang thai hoặc cho con bú). Luồng nâng cấp có thêm nút xóa dữ liệu cũ.
/// [mentionPregnancy] false (đã chọn Nam) thì câu chữ chỉ nói về tuổi.
class NotEligibleView extends StatelessWidget {
  final bool isUpgrade;
  final bool busy;
  final bool mentionPregnancy;
  final VoidCallback onBack;
  final VoidCallback? onWipeAll;

  const NotEligibleView({
    super.key,
    required this.isUpgrade,
    required this.busy,
    required this.mentionPregnancy,
    required this.onBack,
    this.onWipeAll,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return StepScaffold(
      primaryLabel: l10n.backAction,
      busy: busy,
      onPrimary: onBack,
      secondaryLabel: isUpgrade ? l10n.onbWipeAll : null,
      secondaryDestructive: true,
      onSecondary: isUpgrade ? onWipeAll : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Gutter(
            top: AppSpacing.xl,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconBadge(Icon(Symbols.info), large: true),
            ),
          ),
          Gutter(
            top: AppSpacing.md,
            child: Text(mentionPregnancy ? l10n.onbNotEligible : l10n.onbNotEligibleMale, style: t.bodyLarge),
          ),
          if (isUpgrade)
            Gutter(
              top: AppSpacing.md,
              child: Text(l10n.onbOldDataRemains, style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
            ),
        ],
      ),
    );
  }
}
