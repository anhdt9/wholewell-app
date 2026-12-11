/// Thẻ báo trước vượt giới hạn an toàn trên nút Lưu (màn ghi lần uống; màn chọn khẩu phần, đặc tả
/// overlap-and-food-preview): mỗi chất một dòng "tên lượng / giới hạn đơn vị (vượt p%)".
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/nutrient_units.dart';
import 'common_widgets.dart';

/// Thẻ báo trước: "Sau lần này sẽ vượt giới hạn an toàn:" và mỗi chất một dòng "Kẽm 80 / 40 mg (vượt 100%)", số và
/// cụm vượt màu lỗi.
class UlPreviewCard extends StatelessWidget {
  const UlPreviewCard({super.key, required this.title, required this.flags, required this.pack});

  /// Tiêu đề thẻ ("Sau lần này…", "Sau món này…").
  final String title;

  final List<UlFlag> flags;
  final ReferencePack pack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final over = t.labelMedium?.copyWith(color: context.dsColors.danger.text);
    final units = NutrientUnits.of(context);
    return NoticeCard(
      tone: NoticeTone.error,
      icon: AppDuotone.warning,
      title: title,
      children: [
        for (final (i, f) in flags.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xs),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId} '),
                TextSpan(
                  text: l10n.dosePreviewAmount(
                    units.text(f.nutrientId, f.amount),
                    units.text(f.nutrientId, f.ul),
                    units.unitOf(pack, f.nutrientId),
                  ),
                  style: over,
                ),
                TextSpan(text: l10n.dosePreviewOver(f.percentOver.round()), style: over),
              ],
            ),
            style: tabularNumberStyle(t.bodyMedium),
          ),
        ],
      ],
    );
  }
}
