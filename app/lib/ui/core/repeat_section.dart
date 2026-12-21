/// Khối "Lặp lại" dùng chung của màn Đặt lịch, màn Thêm giờ, Sửa giờ và màn Thêm, Sửa lịch tập: Mỗi ngày hoặc Theo thứ, kèm 7 ô thứ.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/common_widgets.dart';
import '../labels.dart';

/// Lỗi dưới ô ngày kết thúc khi lặp theo thứ mà khoảng ngày không có thứ nào đã chọn ([weekdays]: mặt nạ thứ, bit 0 là
/// thứ hai): chọn một thứ thì gọi tên thứ đó.
String noRunInRangeText(AppLocalizations l10n, int weekdays) {
  for (var i = 0; i < 7; i++) {
    if (weekdays == 1 << i) return l10n.scheduleNoRunInRange(l10n.weekdayName('d${i + 1}'));
  }
  return l10n.scheduleNoRunInRangeMany;
}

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerRow<bool>(
          leading: IconBadge(AppDuotone.repeat, tone: context.dsColors.series2),
          title: l10n.scheduleRepeat,
          segments: [
            PillSegment(value: false, label: l10n.scheduleRepeatDaily),
            PillSegment(value: true, label: l10n.scheduleRepeatWeekly),
          ],
          selected: weekly,
          onChanged: onWeekly,
        ),
        if (weekly)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (var i = 0; i < 7; i++)
                      PillChip(
                        label: weekdayShortLabel(l10n, i),
                        selected: (weekdays >> i) & 1 == 1,
                        onSelected: (_) => onToggleWeekday(i),
                      ),
                  ],
                ),
                if (weekdaysMissing)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: FieldErrorText(l10n.scheduleWeekdaysNone),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Dòng "Bỏ ngày kết thúc" dưới dòng Kết thúc khi đã chọn ngày: lịch trở lại không có ngày kết thúc (đặt lịch uống, lịch
/// tập).
class ClearEndDateRow extends StatelessWidget {
  const ClearEndDateRow({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: GroupCard.iconRowTextInset - AppSpacing.md),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(onPressed: onPressed, child: Text(AppLocalizations.of(context).endDateClear)),
    ),
  );
}
