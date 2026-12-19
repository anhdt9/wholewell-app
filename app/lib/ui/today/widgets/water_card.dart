/// Thẻ Nước uống ở Hôm nay (đặc tả water-quick-add).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../core/text_measure.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';

/// Ô biểu tượng nước, tên cùng hàng với lượng đã uống ở giữa và mũi tên ở góc trên phải; hàng giữa là hai nút ghi
/// nhanh (+50 ml, Khác…) kèm nhãn lịch bên phải khi bật; hàng cuối là dòng tham chiếu hoặc giờ uống đang tới. Chật
/// (chữ 200%) thì lượng tự xuống dưới tên để không tràn (đặc tả water-quick-add, water-reference).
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
      // Chừa chỗ cho bốn chữ số kể cả khi chưa ghi: chạm ghi nhanh liền tay thì số và cỡ thẻ vẫn đứng yên.
      constraints: BoxConstraints(minWidth: longest.width, minHeight: longest.height),
      child: Align(
        alignment: AlignmentDirectional.center,
        widthFactor: 1,
        child: AnimatedSwitcher(
          duration: Durations.short4,
          layoutBuilder: (current, previous) =>
              Stack(alignment: AlignmentDirectional.center, children: [...previous, ?current]),
          child: hasEntries
              ? BigNumber(fmtWaterMl(totalMl), unit: unit, key: ValueKey(totalMl.round()))
              : Text(
                  l10n.todayWaterNone,
                  key: const ValueKey('none'),
                  style: t.bodyLarge?.copyWith(color: ds.textSecondary),
                ),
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
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final titleWidth = measureTextWidth(l10n.todayWaterTitle, t.titleSmall, scaler: scaler, direction: direction);
    final noneWidth = measureTextWidth(l10n.todayWaterNone, t.bodyLarge, scaler: scaler, direction: direction);
    final amountReserveWidth = math.max(longest.width, noneWidth);
    final chevronReserve = isToday ? AppSpacing.sm + AppSize.chevron : 0.0;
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
                // Hàng 1: Nước uống (trái) · lượng đã uống (giữa) · mũi tên › (góc trên phải). Chật thì lượng xuống hàng.
                LayoutBuilder(
                  builder: (context, constraints) {
                    final inlineAmount =
                        titleWidth + AppSpacing.sm + amountReserveWidth + chevronReserve <= constraints.maxWidth;
                    if (inlineAmount) {
                      return Row(
                        children: [
                          Text(l10n.todayWaterTitle, style: t.titleSmall),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: Center(child: amount)),
                          if (isToday) ...[const SizedBox(width: AppSpacing.sm), const Chevron()],
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(l10n.todayWaterTitle, style: t.titleSmall)),
                            if (isToday) ...[const SizedBox(width: AppSpacing.xs), const Chevron()],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        amount,
                      ],
                    );
                  },
                ),
                // Hàng 2: nút ghi nhanh (+50 ml, Khác…) và đuôi lịch ("Lần tới …", "Đã uống x/y") tận dụng khoảng trống.
                if (buttons != null || tail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        ?buttons,
                        if (tail != null) Text(tail, style: grey),
                      ],
                    ),
                  ),
                // Hàng 3: giờ uống đang tới hoặc dòng tham chiếu. Chỉ tham khảo: không thanh, không phần trăm. Nước đã uống
                // từ 90% mức tham chiếu thì dấu tích xanh ở đầu dòng, chữ cùng màu (chủ dự án 09/12/2026).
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
