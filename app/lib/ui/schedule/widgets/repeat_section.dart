/// Khối "Lặp lại" dùng chung của màn Đặt lịch và màn Thêm giờ, Sửa giờ: Mỗi ngày hoặc Theo thứ, kèm 7 ô thứ.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';

class RepeatSection extends StatelessWidget {
  const RepeatSection({
    super.key,
    required this.weekly,
    required this.weekdays,
    required this.weekdaysMissing,
    required this.onWeekly,
    required this.onToggleWeekday,
  });

  /// Đang chọn "Theo thứ".
  final bool weekly;

  /// Các thứ đã chọn (mặt nạ 7 bit, bit 0 là thứ hai).
  final int weekdays;

  /// Theo thứ mà chưa chọn thứ nào: hiện dòng báo lỗi.
  final bool weekdaysMissing;

  final ValueChanged<bool> onWeekly;
  final ValueChanged<int> onToggleWeekday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gutter(
          top: AppSpacing.md,
          child: Text(l10n.scheduleRepeat, style: theme.textTheme.titleSmall),
        ),
        Gutter(
          top: AppSpacing.xs,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(l10n.scheduleRepeatDaily)),
              ButtonSegment(value: true, label: Text(l10n.scheduleRepeatWeekly)),
            ],
            selected: {weekly},
            onSelectionChanged: (s) => onWeekly(s.first),
          ),
        ),
        if (weekly) ...[
          Gutter(
            top: AppSpacing.sm,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (var i = 0; i < 7; i++)
                  FilterChip(
                    label: Text(weekdayShortLabel(l10n, i)),
                    selected: (weekdays >> i) & 1 == 1,
                    onSelected: (_) => onToggleWeekday(i),
                  ),
              ],
            ),
          ),
          if (weekdaysMissing)
            Gutter(
              top: AppSpacing.xs,
              child: Text(
                l10n.scheduleWeekdaysNone,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ),
        ],
      ],
    );
  }
}
