/// Chú thích thanh hai đoạn (thực phẩm, bổ sung) của danh sách vi chất.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

class TwoSegmentLegend extends StatelessWidget {
  const TwoSegmentLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: ww.foodSource, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(l10n.todayLegendFood, style: t.bodySmall),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: ww.supplementSource, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(l10n.todayLegendSupplement, style: t.bodySmall),
          ],
        ),
      ],
    );
  }
}

/// Thẻ vượt giới hạn an toàn: một chất, chất vừa vượt gần nhất; thẻ cảnh báo, đỏ ở tiêu đề, lượng, cụm vượt (đặc tả
/// ui-fixes-batch-1, mục 6; ui-dong-bo).
