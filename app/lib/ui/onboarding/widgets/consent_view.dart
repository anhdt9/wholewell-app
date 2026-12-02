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
      showAppModalSheet<void>(
        context: context,
        // Cuộn trong chính bảng: chữ lớn vẫn đọc được tới câu cuối (kiểm giao diện 03/12/2026, luồng 2).
        builder: (ctx) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xs, AppSpacing.xl, AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.onbConsentDetailsTitle, style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.onbConsentDetailsBody),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.onbConsentHeader, style: t.titleLarge),
          const SizedBox(height: 12),
          Text(l10n.onbConsentIntro),
          const SizedBox(height: 12),
          Text(l10n.onbConsentPointEncrypted),
          const SizedBox(height: 6),
          Text(l10n.onbConsentPointNoShare),
          const SizedBox(height: 6),
          Text(l10n.onbConsentPointControl),
          const SizedBox(height: 20),
          CheckboxListTile(
            value: agreed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.onbConsentAgree),
            onChanged: busy ? null : (v) => onAgreedChanged(v == true),
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: busy ? null : () => _showFullDetails(context),
                child: Text(l10n.onbReadFull),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: busy
                    ? null
                    : () =>
                          Navigator.of(context)
                              .push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen())),
                child: Text(l10n.onbPrivacyPolicy),
              ),
            ],
          ),
          if (errorText != null) ...[
            const SizedBox(height: 8),
            Text(errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    );
  }
}
