/// Thẻ Nước uống ở Hôm nay (đặc tả water-quick-add).
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart';
import 'tile_avatar.dart';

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
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // Chữ lớn thì hai nút xuống hàng riêng, không ép tên và lượng.
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;

    // Gọn (chủ dự án 07/12/2026: thẻ chiếm quá nhiều chỗ của tab): tên, lượng đã uống và hai nút ghi nhanh cùng một
    // hàng; dòng tham chiếu nhỏ bên dưới, thẳng lề chữ "Nước uống" (đặc tả water-reference). Hàng chính cao ít nhất
    // bằng nút (48 dp) cả khi không có nút, nên biểu tượng ở cùng chỗ khi đổi ngày.
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Tên nhỏ, lượng nổi hơn: vừa cả máy hẹp 360 dp cạnh hai nút.
        Text(
          l10n.todayWaterTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        AnimatedSwitcher(
          duration: Durations.short4,
          layoutBuilder: (current, previous) =>
              Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
          child: Text(
            hasEntries ? l10n.todayWaterTotal(fmtWaterMl(totalMl)) : l10n.todayWaterNone,
            key: ValueKey('${hasEntries}_${totalMl.round()}'),
            maxLines: large ? null : 1,
            overflow: large ? null : TextOverflow.ellipsis,
            style: tabularNumberStyle(t.bodyLarge?.copyWith(color: hasEntries ? cs.onSurface : cs.onSurfaceVariant)),
          ),
        ),
      ],
    );
    // Ghi nhanh: một chạm 50 ml (chạm nhiều lần thì cộng dồn), hoặc một lượng khác (đặc tả water-quick-add).
    final buttons = <Widget>[
      if (onQuickAdd case final quickAdd?) ...[
        // Nút gọn (lề trong 12 dp) để tên và lượng còn chỗ trên máy 360 dp; vùng chạm vẫn 48 dp.
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md)),
          onPressed: quickAdd,
          icon: const Icon(Symbols.add),
          label: Text(
            l10n.waterPresetMl(waterQuickMl.round()),
            semanticsLabel: l10n.waterQuickAddSemantics(waterQuickMl.round()),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm)),
          onPressed: onOtherAmount,
          child: Text(l10n.waterQuickOther),
        ),
      ],
    ];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xs),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
            child: Row(
              children: [
                TileAvatar(icon: Symbols.water_drop, color: cs.primary),
                // Cùng khoảng đầu dòng đến chữ với dòng danh sách (thẻ Lần uống tới), để tiêu đề hai thẻ thẳng lề.
                const SizedBox(width: AppSize.rowGap),
                Expanded(child: texts),
                if (!large)
                  for (final b in buttons) ...[const SizedBox(width: AppSpacing.xs), b],
              ],
            ),
          ),
        ),
        if (large && buttons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(tileAvatarTextInset, 0, AppSpacing.lg, AppSpacing.sm),
            child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: buttons),
          ),
        // Chỉ tham khảo: không thanh, không phần trăm. Nước đã uống từ 90% mức tham chiếu thì dấu tích xanh ở đầu dòng,
        // chữ cùng màu (chủ dự án 09/12/2026). Mức gồm cả nước trong thức ăn, nên riêng nước uống đã tới 90% thì tổng đã
        // đủ; không có cảnh báo khi uống nhiều vì NASEM không đặt giới hạn cho nước.
        if (referenceLiters case final l?)
          Padding(
            padding: const EdgeInsets.fromLTRB(tileAvatarTextInset, 0, AppSpacing.lg, AppSpacing.sm),
            child: _ReferenceLine(text: l10n.todayWaterReference(fmt(l)), near: nearReference(totalMl, l)),
          ),
      ],
    );

    // Không mũi tên; hôm nay chạm thân thẻ vẫn mở Ghi nước đầy đủ. Ngày khác hôm nay: không chạm được, ghi nước qua nút
    // Sửa (ui-fixes-batch-2, mục 2).
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: isToday ? InkWell(onTap: onOpenLog, child: content) : content,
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
    final t = Theme.of(context).textTheme;
    final color = near ? context.wwColors.inRange : Theme.of(context).colorScheme.onSurfaceVariant;
    final line = Text(text, style: tabularNumberStyle(t.bodySmall?.copyWith(color: color)));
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
