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

/// Giới tính sinh học: thanh chia hai ô, dùng ở bước Điều kiện, 3/3 và Hồ sơ; chưa chọn thì không ô nào được đánh dấu.
class SexField extends StatelessWidget {
  const SexField({super.key, required this.value, required this.onChanged});

  final Sex? value;

  /// null khi đang khóa.
  final ValueChanged<Sex>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final changed = onChanged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.bodySexTitle, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<Sex>(
          expandedInsets: EdgeInsets.zero,
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: Sex.male, label: Text(l10n.sexMale)),
            ButtonSegment(value: Sex.female, label: Text(l10n.sexFemale)),
          ],
          selected: {?value},
          onSelectionChanged: changed == null
              ? null
              : (s) {
                  if (s.isNotEmpty) changed(s.first);
                },
        ),
      ],
    );
  }
}

/// Khối nhập Giới tính sinh học, Chiều cao, Cân nặng, Mức vận động dùng chung giữa 3/3 và Hồ sơ. Tự canh lề (đặt thẳng
/// vào cột toàn chiều ngang): các dòng mức vận động chạy sát hai mép như mọi dòng danh sách.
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

  /// false ở 3/3 khi giới tính đã chọn ở bước Điều kiện.
  final bool showSex;

  /// Ngưỡng phút vận động vừa mỗi ngày của từng mức (`ReferencePack.palSuggestionThresholds`).
  final Map<String, double> levelThresholds;

  /// Gợi ý từ nhật ký; chỉ là chữ, không tự chọn.
  final ActivitySuggestion? suggestion;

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
    required this.levelThresholds,
    this.enabled = true,
    this.showSex = true,
    this.suggestion,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final suggested = suggestion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gutter(child: _measures(l10n)),
        Gutter(
          top: AppSpacing.lg,
          child: Semantics(header: true, child: Text(l10n.bodyActivityLevel, style: t.bodyLarge)),
        ),
        RadioGroup<ActivityLevel>(
          groupValue: level,
          onChanged: (l) {
            if (l != null) onLevelChanged(l);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final l in ActivityLevel.values)
                RadioListTile<ActivityLevel>(
                  value: l,
                  enabled: enabled,
                  title: Text(l10n.activityLevel(l)),
                  subtitle: Text(_description(l10n, l)),
                ),
            ],
          ),
        ),
        Gutter(child: Text(l10n.bodyActivityNote, style: t.bodySmall)),
        if (suggested != null)
          Gutter(
            top: AppSpacing.md,
            child: Text(
              l10n.bodySuggestedLevel(
                suggested.workoutCount,
                suggested.moderateEquivalentMinPerDay,
                l10n.activityLevel(suggested.level),
              ),
              style: t.bodyMedium,
            ),
          ),
      ],
    );
  }

  /// Mô tả mức theo quy tắc gợi ý của app.
  String _description(AppLocalizations l10n, ActivityLevel l) {
    final low = levelThresholds['lowActive']!.round();
    final active = levelThresholds['active']!.round();
    final very = levelThresholds['veryActive']!.round();
    return switch (l) {
      ActivityLevel.inactive => l10n.bodyActivityBelow(low),
      ActivityLevel.lowActive => l10n.bodyActivityRange(low, active - 1),
      ActivityLevel.active => l10n.bodyActivityRange(active, very - 1),
      ActivityLevel.veryActive => l10n.bodyActivityFrom(very),
    };
  }

  Widget _measures(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSex) ...[
          SexField(value: sex, onChanged: enabled ? onSexChanged : null),
          const SizedBox(height: AppSpacing.lg),
        ],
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
      ],
    );
  }
}
