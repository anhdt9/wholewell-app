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

  /// Chạm thẻ (trừ các nút): mở thời gian biểu uống nước (đặc tả water-schedule).
  final VoidCallback onOpen;

  /// Đuôi tiêu đề cạnh mũi tên khi thời gian biểu đang bật ("Lần tới 13:00", "Đã uống 7/8"); null thì không có.
  final String? tail;

  /// Giờ uống nước đang tới: dòng "Đến giờ … · … ml" và nút "Đã uống" thay dòng tham chiếu; null thì không có.
  final WaterCardDue? due;

  /// Mức tham chiếu tổng nước (L/ngày); null thì không hiện dòng tham chiếu.
  final double? referenceLiters;

  const WaterCard({
    super.key,
    required this.totalMl,
    required this.hasEntries,
    required this.isToday,
    required this.onOpen,
    this.tail,
    this.due,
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

    final grey = tabularNumberStyle(t.bodyMedium?.copyWith(color: ds.textSecondary));
    final tail = this.tail;
    final due = this.due;
    // Hôm nay chạm thân thẻ mở thời gian biểu uống nước (đặc tả water-schedule; Ghi nước có chọn giờ vào bằng ＋ → Nước).
    // Ngày khác hôm nay: không chạm được, ghi nước qua nút Sửa (ui-fixes-batch-2, mục 2).
    return AppCard(
      onTap: isToday ? onOpen : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(AppDuotone.water, tone: ds.series4),
          const SizedBox(width: AppSize.rowGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Đuôi cạnh mũi tên; chữ lớn không đủ chỗ thì đuôi xuống dòng dưới tên, tên không bị bẻ giữa từ.
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        children: [
                          Text(l10n.todayWaterTitle, style: t.titleSmall),
                          if (tail != null) Text(tail, style: grey),
                        ],
                      ),
                    ),
                    if (isToday) ...[const SizedBox(width: AppSpacing.xs), const Chevron()],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(alignment: AlignmentDirectional.centerStart, child: amount),
                // Chỉ tham khảo: không thanh, không phần trăm. Nước đã uống từ 90% mức tham chiếu thì dấu tích xanh ở đầu
                // dòng, chữ cùng màu (chủ dự án 09/12/2026). Mức gồm cả nước trong thức ăn, nên riêng nước uống đã tới
                // 90% thì tổng đã đủ; không có cảnh báo khi uống nhiều vì NASEM không đặt giới hạn cho nước.
                if (due != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Semantics(
                          label: l10n.waterDueSemantics(due.time, due.ml),
                          excludeSemantics: true,
                          child: Text.rich(
                            TextSpan(
                              text: l10n.waterDueAt(due.time),
                              children: [TextSpan(text: ' · ${l10n.todayWaterTotal(due.ml)}', style: grey)],
                            ),
                            style: tabularNumberStyle(t.labelMedium?.copyWith(color: ds.series4.text)),
                          ),
                        ),
                        RowActions(
                          padding: EdgeInsets.zero,
                          children: [
                            FilledButton(
                              onPressed: due.onTake,
                              child: BusyLabel(l10n.doseTaken, busy: due.busy),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else if (referenceLiters case final l?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: _ReferenceLine(text: l10n.todayWaterReference(fmt(l)), near: nearReference(totalMl, l)),
                  ),
                if (buttons != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: buttons,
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
          Icon(AppIcons.checkCircleFill, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Flexible(child: line),
        ],
      ),
    );
  }
}

/// Giờ uống nước đang tới trên thẻ Nước: giờ, lượng (chữ đã định dạng), bấm "Đã uống", đang ghi.
class WaterCardDue {
  const WaterCardDue({required this.time, required this.ml, required this.onTake, this.busy = false});

  final String time;
  final String ml;
  final VoidCallback onTake;
  final bool busy;
}
