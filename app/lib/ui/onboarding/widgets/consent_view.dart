import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../../routing/app_router.dart';
import '../../core/push_once.dart';

/// Bước Đồng ý xử lý dữ liệu sức khỏe.
class ConsentView extends StatelessWidget {
  final String? stepLabel;
  final String? title;
  final VoidCallback onBack;
  final bool agreed;
  final ValueChanged<bool> onAgreedChanged;
  final bool busy;
  final String? errorText;
  final VoidCallback? onAccept;
  final VoidCallback onDecline;

  /// Route Chính sách quyền riêng tư trong nhánh đang mở.
  final String privacyPolicyRoute;

  const ConsentView({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.onBack,
    required this.agreed,
    required this.onAgreedChanged,
    required this.busy,
    required this.errorText,
    required this.onAccept,
    required this.onDecline,
    this.privacyPolicyRoute = AppRoutes.welcomePrivacyPolicy,
  });

  void _showFullDetails(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    unawaited(
      showDsBottomSheet<void>(
        context: context,
        header: (_) => SheetTitle(l10n.onbConsentDetailsTitle),
        builder: (_) => Text(l10n.onbConsentDetailsBody),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final error = errorText;
    final brand = context.dsColors.brand;
    const chevron = Chevron();
    return StepScaffold(
      stepLabel: stepLabel,
      title: title,
      onBack: onBack,
      primaryLabel: l10n.onbAcceptContinue,
      busy: busy,
      onPrimary: onAccept,
      secondaryLabel: l10n.onbDecline,
      onSecondary: onDecline,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.onbConsentHeader, style: t.headlineSmall),
          ),
          Gutter(
            top: AppSpacing.md,
            child: Text(l10n.onbConsentIntro, style: t.bodyLarge),
          ),
          Gutter(
            top: AppSpacing.md,
            child: Text(l10n.onbConsentPointEncrypted, style: t.bodyLarge),
          ),
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.onbConsentPointNoShare, style: t.bodyLarge),
          ),
          Gutter(
            top: AppSpacing.sm,
            bottom: AppSpacing.md,
            child: Text(l10n.onbConsentPointControl, style: t.bodyLarge),
          ),
          Gutter(
            child: GroupCard(
              children: [
                ListRow(
                  leading: IconBadge(AppDuotone.document, tone: brand),
                  title: l10n.onbReadFull,
                  trailing: chevron,
                  enabled: !busy,
                  onTap: () => _showFullDetails(context),
                ),
                ListRow(
                  leading: IconBadge(AppDuotone.consent, tone: brand),
                  title: l10n.onbPrivacyPolicy,
                  trailing: chevron,
                  enabled: !busy,
                  onTap: () => context.pushOnce<void>(privacyPolicyRoute),
                ),
              ],
            ),
          ),
          Gutter(
            top: AppSpacing.md,
            child: GroupCard(
              children: [
                CheckboxRow(value: agreed, title: l10n.onbConsentAgree, onChanged: busy ? null : onAgreedChanged),
              ],
            ),
          ),
          if (error != null) Gutter(top: AppSpacing.sm, child: FieldErrorText(error)),
        ],
      ),
    );
  }
}
