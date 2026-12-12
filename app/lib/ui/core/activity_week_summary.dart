/// Tóm tắt vận động của một tuần (đặc tả activity-weekly): phút vận động vừa tương đương, thanh có vạch ở hai mức của
/// khoảng khuyến nghị (đọc từ gói dữ liệu), số ngày tập tăng cơ. Dùng ở thẻ Hôm nay và màn Vận động.
library;

import 'package:health_engine/health_engine.dart' show ActivitySummary;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/common_widgets.dart';
import '../labels.dart';

class ActivityWeekSummary extends StatelessWidget {
  const ActivityWeekSummary({super.key, required this.summary, this.detail});

  final ActivitySummary summary;

  /// Dòng thêm dưới thanh (màn Vận động: "Vừa … phút · Mạnh … phút"); null thì không có.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final eq = fmt(summary.moderateEquivalentMinutes);
    final range = summary.weeklyModerateMinRange;
    final low = fmt(range.min);
    final high = fmt(range.max);
    final secondary = tabularNumberStyle(t.bodyMedium?.copyWith(color: ds.textSecondary));
    final detail = this.detail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.activityModerateEquivalent(eq), style: tabularNumberStyle(t.bodyLarge)),
        const SizedBox(height: AppSpacing.xs),
        RangeProgressBar(
          value: summary.moderateEquivalentMinutes,
          low: range.min,
          high: range.max,
          labels: ('0', low, high),
          semanticsLabel: l10n.activityBarSemantics(eq, low, high),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (detail != null) Text(detail, style: secondary),
        Text(l10n.activityStrengthDays('${summary.strengthDays}', '${summary.strengthDaysTarget}'), style: secondary),
      ],
    );
  }
}
