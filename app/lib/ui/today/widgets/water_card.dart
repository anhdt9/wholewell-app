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
                const SizedBox(width: AppSpacing.lg),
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
        // Chỉ tham khảo: không thanh, không phần trăm, không so với lượng đã uống.
        if (referenceLiters case final l?)
          Padding(
            padding: const EdgeInsets.fromLTRB(tileAvatarTextInset, 0, AppSpacing.lg, AppSpacing.sm),
            child: Text(
              l10n.todayWaterReference(fmt(l)),
              style: tabularNumberStyle(t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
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
