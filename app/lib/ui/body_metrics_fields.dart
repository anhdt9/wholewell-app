import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'common/common_widgets.dart';
import 'labels.dart';

/// Kiểm tra và hiển thị thông báo chặn (`<= 0`, trống, `> 300`) hoặc nhắc nhẹ ngoài khoảng hợp lý.
/// Lời nhắn của ô chiều cao, cân nặng (chữ lấy từ ARB khi hiển thị).
enum BodyMeasureMessage { heightInvalid, heightCheck, weightInvalid, weightCheck }

extension on BodyMeasureMessage {
  String text(AppLocalizations l10n) => switch (this) {
    BodyMeasureMessage.heightInvalid => l10n.bodyHeightInvalid,
    BodyMeasureMessage.heightCheck => l10n.bodyHeightCheck,
    BodyMeasureMessage.weightInvalid => l10n.bodyWeightInvalid,
    BodyMeasureMessage.weightCheck => l10n.bodyWeightCheck,
  };
}

class BodyMeasureValidation {
  final double? value;
  final BodyMeasureMessage? blockingError;
  final BodyMeasureMessage? softWarning;

  const BodyMeasureValidation({this.value, this.blockingError, this.softWarning});

  bool get isValid => value != null && blockingError == null;

  static BodyMeasureValidation validateHeight(String raw) {
    final t = raw.trim().replaceAll(',', '.');
    final v = double.tryParse(t);
    if (v == null || !v.isFinite || v <= 0 || v > 300) {
      return const BodyMeasureValidation(blockingError: BodyMeasureMessage.heightInvalid);
    }
    if (v < 120 || v > 220) {
      return BodyMeasureValidation(value: v, softWarning: BodyMeasureMessage.heightCheck);
    }
    return BodyMeasureValidation(value: v);
  }

  static BodyMeasureValidation validateWeight(String raw) {
    final t = raw.trim().replaceAll(',', '.');
    final v = double.tryParse(t);
    if (v == null || !v.isFinite || v <= 0 || v > 300) {
      return const BodyMeasureValidation(blockingError: BodyMeasureMessage.weightInvalid);
    }
    if (v < 30 || v > 250) {
      return BodyMeasureValidation(value: v, softWarning: BodyMeasureMessage.weightCheck);
    }
    return BodyMeasureValidation(value: v);
  }
}

/// Khối nhập Giới tính sinh học, Chiều cao, Cân nặng, Mức vận động dùng chung giữa 3/3 và Hồ sơ.
class BodyMetricsFields extends StatelessWidget {
  final Sex? sex;
  final ValueChanged<Sex> onSexChanged;
  final TextEditingController heightCtl;
  final TextEditingController weightCtl;
  final BodyMeasureValidation? heightCheck;
  final BodyMeasureValidation? weightCheck;
  final ActivityLevel? level;
  final ValueChanged<ActivityLevel> onLevelChanged;
  final VoidCallback onChanged;
  final bool enabled;
  final ActivityLevel? suggestedLevel;

  const BodyMetricsFields({
    super.key,
    required this.sex,
    required this.onSexChanged,
    required this.heightCtl,
    required this.weightCtl,
    required this.heightCheck,
    required this.weightCheck,
    required this.level,
    required this.onLevelChanged,
    required this.onChanged,
    this.enabled = true,
    this.suggestedLevel,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final suggested = suggestedLevel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.bodySexTitle, style: t.bodyLarge),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<Sex>(
          expandedInsets: EdgeInsets.zero,
          // Bước hồ sơ cơ thể chưa chọn gì thì không ô nào được đánh dấu.
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: Sex.male, label: Text(l10n.sexMale)),
            ButtonSegment(value: Sex.female, label: Text(l10n.sexFemale)),
          ],
          selected: {?sex},
          onSelectionChanged: !enabled
              ? null
              : (s) {
                  if (s.isNotEmpty) onSexChanged(s.first);
                },
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: heightCtl,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.bodyHeight,
            suffixText: 'cm',
            errorText: heightCheck?.blockingError?.text(l10n),
            helperText: heightCheck?.blockingError == null ? heightCheck?.softWarning?.text(l10n) : null,
          ),
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: weightCtl,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.bodyWeight,
            suffixText: 'kg',
            errorText: weightCheck?.blockingError?.text(l10n),
            helperText: weightCheck?.blockingError == null ? weightCheck?.softWarning?.text(l10n) : null,
          ),
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: AppSpacing.lg),
        DsDropdown<ActivityLevel>(
          label: l10n.bodyActivityLevel,
          value: level,
          entries: [for (final l in ActivityLevel.values) (value: l, label: l10n.activityLevel(l))],
          onSelected: onLevelChanged,
          helperText: level == null ? l10n.bodyActivityHint : null,
          enabled: enabled,
        ),
        if (suggested != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.bodySuggestedLevel(l10n.activityLevel(suggested)), style: t.bodySmall),
        ],
      ],
    );
  }
}
