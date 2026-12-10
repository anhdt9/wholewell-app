import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../body_metrics_fields.dart';
import '../../common/common_widgets.dart';

/// Bước Điều kiện: tuổi, giới tính, mang thai hoặc cho con bú (chỉ khi [askPregnancy]), chế độ thận trọng.
class EligibilityView extends StatelessWidget {
  final String? stepLabel;
  final String? title;
  final VoidCallback? onBack;
  final TextEditingController ageCtl;
  final String? ageError;
  final ValueChanged<String> onAgeChanged;
  final Sex? sex;
  final ValueChanged<Sex> onSexChanged;
  final bool askPregnancy;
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
    required this.sex,
    required this.onSexChanged,
    required this.askPregnancy,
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
            top: AppSpacing.lg,
            child: SexField(value: sex, onChanged: onSexChanged),
          ),
          // Có khóa riêng: câu mang thai hiện, ẩn mà ô của câu dưới không bị dựng lại từ trạng thái của nó.
          if (askPregnancy)
            Gutter(
              key: const ValueKey('pregnancy'),
              top: AppSpacing.lg,
              child: YesNoField(
                question: l10n.onbPregnantQuestion,
                value: pregnantOrLactating,
                onChanged: onPregnantChanged,
              ),
            ),
          Gutter(
            key: const ValueKey('caution'),
            top: AppSpacing.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                YesNoField(question: l10n.onbCautionQuestion, value: caution, onChanged: onCautionChanged),
                // Chọn "Có" không bị loại: nói ngay là vẫn dùng được, ở chế độ thận trọng (rà soát UX 09/12/2026, U8).
                if (caution ?? false)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      l10n.onbCautionYesNote,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
