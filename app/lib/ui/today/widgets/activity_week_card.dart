/// Thẻ "Vận động tuần này" ở Hôm nay (đặc tả và thiết kế activity-weekly): phút vận động vừa tương đương của tuần chứa
/// ngày đang xem so với khoảng khuyến nghị, số ngày tập tăng cơ. Chạm cả thẻ mở màn Vận động.
library;

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/activity_week_summary.dart';
import '../../core/date_time_format.dart';
import '../view_models/today_view_model.dart';

class ActivityWeekCard extends StatelessWidget {
  const ActivityWeekCard({super.key, required this.week, required this.isThisWeek, required this.onOpen});

  /// Tuần của thẻ; null khi lần đọc đầu chưa xong (thẻ chỉ có tiêu đề, giữ chỗ).
  final ActivityWeekView? week;
  final bool isThisWeek;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final week = this.week;
    final now = clock.now();
    final title = week == null
        ? l10n.activityScreenTitle
        : () {
            final r = activityRangeLabel(week.start, week.end, now);
            return isThisWeek ? l10n.activityCardTitle(r) : l10n.activityCardTitleOther(r);
          }();
    return AppCard(
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(AppDuotone.workout, tone: ds.series5),
          const SizedBox(width: AppSize.rowGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: t.titleSmall)),
                    const SizedBox(width: AppSpacing.xs),
                    const Chevron(),
                  ],
                ),
                if (week != null)
                  if (week.isEmpty)
                    Text(l10n.activityCardEmpty, style: t.bodyMedium?.copyWith(color: ds.textSecondary))
                  else
                    ActivityWeekSummary(summary: week.summary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
