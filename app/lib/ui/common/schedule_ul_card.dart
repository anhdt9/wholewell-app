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
    final cs = Theme.of(context).colorScheme;
    final fg = context.wwColors.onWarningContainer;
    final units = NutrientUnits.of(context);
    return NoticeCard(
      tone: NoticeTone.warning,
      accentColor: cs.error,
      icon: Symbols.warning,
      title: l10n.scheduleUlTodayTitle,
      onTap: () => showUlWarningSheet(context, flags: flags, pack: pack, caution: caution),
      children: [
        for (final f in flags) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.scheduleUlAmount(
              pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId,
              units.text(f.nutrientId, f.amount),
              units.unitOf(pack, f.nutrientId),
            ),
            style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg, fontWeight: FontWeight.w500)),
          ),
          Text(
            // Có đơn vị ở giới hạn và mức vượt: "35 mg NE/ngày · Vượt: 21 mg NE", không để số trần.
            l10n.scheduleUlLimit(
              '${units.text(f.nutrientId, f.ul)} ${units.unitOf(pack, f.nutrientId)}',
              '${units.text(f.nutrientId, f.excess)} ${units.unitOf(pack, f.nutrientId)}',
              f.percentOver.round(),
            ),
            style: tabularNumberStyle(t.bodyMedium?.copyWith(color: fg)),
          ),
        ],
      ],
    );
  }
}
