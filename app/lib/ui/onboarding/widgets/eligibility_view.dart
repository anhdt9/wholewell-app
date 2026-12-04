import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Bước Điều kiện: tuổi, mang thai hoặc cho con bú, chế độ thận trọng.
class EligibilityView extends StatelessWidget {
  final String? stepLabel;
  final String? title;
  final VoidCallback? onBack;
  final TextEditingController ageCtl;
  final String? ageError;
  final ValueChanged<String> onAgeChanged;
  final bool? pregnantOrLactating;
  final ValueChanged<bool> onPregnantChanged;
  final bool? caution;
  final ValueChanged<bool> onCautionChanged;
  final VoidCallback? onContinue;

  const EligibilityView({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.onBack,
    required this.ageCtl,
    required this.ageError,
    required this.onAgeChanged,
    required this.pregnantOrLactating,
    required this.onPregnantChanged,
    required this.caution,
    required this.onCautionChanged,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return StepScaffold(
      stepLabel: stepLabel,
      title: title,
      onBack: onBack,
      primaryLabel: l10n.onbContinue,
      onPrimary: onContinue,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.onbEligibilityIntro, style: t.titleMedium),
          ),
          Gutter(
            top: AppSpacing.lg,
            child: TextField(
              controller: ageCtl,
              keyboardType: TextInputType.number,
              style: tabularNumberStyle(null),
              decoration: InputDecoration(labelText: l10n.onbAge, errorText: ageError),
              onChanged: onAgeChanged,
            ),
          ),
          Gutter(
            top: AppSpacing.xl,
            child: YesNoField(
              question: l10n.onbPregnantQuestion,
              value: pregnantOrLactating,
              onChanged: onPregnantChanged,
            ),
          ),
          Gutter(
            top: AppSpacing.xl,
            child: YesNoField(question: l10n.onbCautionQuestion, value: caution, onChanged: onCautionChanged),
          ),
        ],
      ),
    );
  }
}
