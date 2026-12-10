/// Thẻ Nước uống ở Hôm nay (đặc tả water-quick-add).
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';

/// Ô biểu tượng nước, tên, lượng đã uống (số 28/34) và hai nút ghi nhanh cùng hàng với số; chật thì nút xuống dưới số,
/// số không bao giờ bị cắt. Dòng tham chiếu nhỏ ở cuối, thẳng cột tên (đặc tả water-reference).
class WaterCard extends StatelessWidget {
  final double totalMl;
  final bool hasEntries;
  final bool isToday;
  final VoidCallback onOpenLog;

  /// Mức tham chiếu tổng nước (L/ngày); null thì không hiện dòng tham chiếu.
  final double? referenceLiters;

  const WaterCard({
    super.key,
    required this.totalMl,
    required this.hasEntries,
    required this.isToday,
    required this.onOpenLog,
    this.referenceLiters,
    this.onQuickAdd,
    this.onOtherAmount,
  });

  /// "+50 ml" và "Khác…" (chỉ hôm nay); null thì không có hàng nút.
  final VoidCallback? onQuickAdd;
  final VoidCallback? onOtherAmount;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final l10n = AppLocalizations.of(context);
    final unit = l10n.todayWaterTotal('').trim();

    final longest = BigNumber.sizeOf(context, fmtWaterMl(8888), unit: unit);
    final amount = ConstrainedBox(
      // Chừa chỗ cho bốn chữ số kể cả khi chưa ghi: chạm ghi nhanh liền tay thì nút và cỡ thẻ vẫn như cũ.
      constraints: BoxConstraints(minWidth: longest.width, minHeight: longest.height),
      child: AnimatedSwitcher(
        duration: Durations.short4,
        layoutBuilder: (current, previous) =>
            Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
        child: hasEntries
            ? BigNumber(fmtWaterMl(totalMl), unit: unit, key: ValueKey(totalMl.round()))
            : Text(
                l10n.todayWaterNone,
                key: const ValueKey('none'),
                style: t.bodyLarge?.copyWith(color: ds.textSecondary),
              ),
      ),
    );
    // Ghi nhanh: một chạm 50 ml (chạm nhiều lần thì cộng dồn), hoặc một lượng khác (đặc tả water-quick-add).
    final quickAdd = onQuickAdd;
    final buttons = quickAdd == null
        ? null
        : RowActions(
            padding: EdgeInsets.zero,
            children: [
              // Dấu cộng là chữ, không phải biểu tượng: đủ chỗ để nút cùng hàng với lượng bốn chữ số ở màn 360 dp.
              FilledButton.tonal(
                onPressed: quickAdd,
                child: Text(
                  l10n.waterQuickAdd(waterQuickMl.round()),
                  semanticsLabel: l10n.waterQuickAddSemantics(waterQuickMl.round()),
                ),
              ),
              OutlinedButton(onPressed: onOtherAmount, child: Text(l10n.waterQuickOther)),
            ],
          );

    // Hôm nay chạm thân thẻ mở Ghi nước đầy đủ. Ngày khác hôm nay: không chạm được, ghi nước qua nút Sửa
    // (ui-fixes-batch-2, mục 2).
    return AppCard(
      onTap: isToday ? onOpenLog : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(const Icon(Symbols.water_drop), tone: ds.series4),
          const SizedBox(width: AppSize.rowGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cao bằng mũi tên kể cả khi không có (ngày khác): tên không xê dịch khi đổi ngày.
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSize.icon),
                  child: Row(
                    children: [
                      Expanded(child: Text(l10n.todayWaterTitle, style: t.titleSmall)),
                      if (isToday) Icon(Symbols.chevron_right, color: ds.textSecondary),
                    ],
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [amount, ?buttons],
                ),
                // Chỉ tham khảo: không thanh, không phần trăm. Nước đã uống từ 90% mức tham chiếu thì dấu tích xanh ở đầu
                // dòng, chữ cùng màu (chủ dự án 09/12/2026). Mức gồm cả nước trong thức ăn, nên riêng nước uống đã tới
                // 90% thì tổng đã đủ; không có cảnh báo khi uống nhiều vì NASEM không đặt giới hạn cho nước.
                if (referenceLiters case final l?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: _ReferenceLine(text: l10n.todayWaterReference(fmt(l)), near: nearReference(totalMl, l)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Nước đã uống [totalMl] đạt từ 90% mức tham chiếu [referenceLiters] (L/ngày).
bool nearReference(double totalMl, double referenceLiters) =>
    referenceLiters > 0 && totalMl >= waterNearReferenceShare * referenceLiters * 1000;

/// Ngưỡng hiện dấu tích xanh: quy tắc của app, không phải chuẩn (chủ dự án chọn 09/12/2026).
const waterNearReferenceShare = 0.9;

class _ReferenceLine extends StatelessWidget {
  const _ReferenceLine({required this.text, required this.near});

  final String text;
  final bool near;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final color = near ? ds.positive.text : ds.textSecondary;
    final line = Text(text, style: tabularNumberStyle(Theme.of(context).textTheme.bodySmall?.copyWith(color: color)));
    if (!near) return line;
    return Semantics(
      label: AppLocalizations.of(context).todayWaterNearReferenceSemantics,
      child: Row(
        children: [
          Icon(Symbols.check_circle, size: 16, fill: 1, color: color),
          const SizedBox(width: AppSpacing.xs),
          Flexible(child: line),
        ],
      ),
    );
  }
}
