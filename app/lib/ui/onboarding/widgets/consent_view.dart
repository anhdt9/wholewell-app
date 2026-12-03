import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../privacy_policy_screen.dart';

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
  });

  void _showFullDetails(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    unawaited(
      showDsBottomSheet<void>(
        context: context,
        header: (ctx) => Gutter(
          bottom: AppSpacing.md,
          child: Text(l10n.onbConsentDetailsTitle, style: Theme.of(ctx).textTheme.titleLarge),
        ),
        builder: (_) => Text(l10n.onbConsentDetailsBody),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final error = errorText;
    const chevron = Icon(Symbols.chevron_right);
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
          Gutter(top: AppSpacing.md, child: Text(l10n.onbConsentIntro)),
          Gutter(top: AppSpacing.md, child: Text(l10n.onbConsentPointEncrypted)),
          Gutter(top: AppSpacing.sm, child: Text(l10n.onbConsentPointNoShare)),
          Gutter(top: AppSpacing.sm, bottom: AppSpacing.md, child: Text(l10n.onbConsentPointControl)),
          ListTile(
            leading: const Icon(Symbols.description),
            title: Text(l10n.onbReadFull),
            trailing: chevron,
            enabled: !busy,
            onTap: () => _showFullDetails(context),
          ),
          ListTile(
            leading: const Icon(Symbols.verified_user),
            title: Text(l10n.onbPrivacyPolicy),
            trailing: chevron,
            enabled: !busy,
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen())),
          ),
          CheckboxListTile(
            value: agreed,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.onbConsentAgree),
            onChanged: busy ? null : (v) => onAgreedChanged(v == true),
          ),
          if (error != null) Gutter(top: AppSpacing.sm, child: FieldErrorText(error)),
        ],
      ),
    );
  }
}
