/// Thẻ cảnh báo lịch hôm nay vượt giới hạn an toàn, đặt ngay đầu nội dung màn Thời gian biểu uống và Lần uống hôm nay:
/// mỗi chất hai dòng (lượng theo lịch; giới hạn và mức vượt). Chạm mở bảng đầy đủ (phạm vi, lời nhắc hỏi bác sĩ).
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/nutrient_units.dart';
import 'common_widgets.dart';
import 'ul_warning_sheet.dart';

class ScheduleUlCard extends StatelessWidget {
  const ScheduleUlCard({super.key, required this.flags, required this.pack, required this.caution});

  /// Chất vượt giới hạn theo tổng lịch hôm nay, vượt nhiều nhất trước.
  final List<UlFlag> flags;
  final ReferencePack pack;
  final bool caution;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final units = NutrientUnits.of(context);
    return NoticeCard(
      tone: NoticeTone.error,
      icon: Symbols.warning,
      title: l10n.scheduleUlTodayTitle,
      trailing: const Icon(Symbols.chevron_right),
      onTap: () => showUlWarningSheet(context, flags: flags, pack: pack, caution: caution),
      children: [
        for (final (i, f) in flags.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.scheduleUlAmount(
              pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
              units.text(f.nutrientId, f.amount),
              units.unitOf(pack, f.nutrientId),
            ),
            style: tabularNumberStyle(t.labelMedium),
          ),
          Text(
            // Có đơn vị ở giới hạn và mức vượt: "35 mg NE/ngày · Vượt: 21 mg NE", không để số trần.
            l10n.scheduleUlLimit(
              units.withUnit(pack, f.nutrientId, f.ul),
              units.withUnit(pack, f.nutrientId, f.excess),
              f.percentOver.round(),
            ),
            style: tabularNumberStyle(t.bodyMedium),
          ),
        ],
      ],
    );
  }
}
