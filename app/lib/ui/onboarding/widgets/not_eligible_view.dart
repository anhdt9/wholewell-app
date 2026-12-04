import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Chưa dùng được (dưới tuổi tối thiểu, mang thai hoặc cho con bú). Luồng nâng cấp có thêm nút xóa dữ liệu cũ.
class NotEligibleView extends StatelessWidget {
  final bool isUpgrade;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback? onWipeAll;

  const NotEligibleView({super.key, required this.isUpgrade, required this.busy, required this.onBack, this.onWipeAll});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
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
          Gutter(top: AppSpacing.xl, child: Text(l10n.onbNotEligible)),
          if (isUpgrade)
            Gutter(
              top: AppSpacing.lg,
              child: Text(l10n.onbOldDataRemains, style: TextStyle(color: cs.onSurfaceVariant)),
            ),
        ],
      ),
    );
  }
}
