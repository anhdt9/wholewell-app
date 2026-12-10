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
    final l10n = AppLocalizations.of(context);
    return Legend(
      items: [
        LegendItem(color: ww.foodSource, text: l10n.todayLegendFood),
        LegendItem(color: ww.supplementSource, text: l10n.todayLegendSupplement),
      ],
    );
  }
}
