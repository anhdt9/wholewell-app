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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.onbEligibilityIntro, style: t.titleMedium),
          const SizedBox(height: 16),
          TextField(
            controller: ageCtl,
            keyboardType: TextInputType.number,
            style: tabularNumberStyle(null),
            decoration: InputDecoration(labelText: l10n.onbAge, errorText: ageError),
            onChanged: onAgeChanged,
          ),
          const SizedBox(height: 20),
          _YesNoQuestion(question: l10n.onbPregnantQuestion, value: pregnantOrLactating, onChanged: onPregnantChanged),
          const SizedBox(height: 20),
          _YesNoQuestion(question: l10n.onbCautionQuestion, value: caution, onChanged: onCautionChanged),
        ],
      ),
    );
  }
}

class _YesNoQuestion extends StatelessWidget {
  final String question;
  final bool? value;
  final ValueChanged<bool> onChanged;
  const _YesNoQuestion({required this.question, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(question, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(l10n.yesAction),
              selected: value == true,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (_) => onChanged(true),
            ),
            ChoiceChip(
              label: Text(l10n.noAction),
              selected: value == false,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (_) => onChanged(false),
            ),
          ],
        ),
      ],
    );
  }
}
