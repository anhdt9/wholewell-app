import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'text_size.dart';
import 'tokens.dart';

/// Một ô của [PillSegmented]: chữ, biểu tượng, hoặc cả hai. Ô chỉ có biểu tượng cần [semanticLabel].
@immutable
class PillSegment<T> {
  const PillSegment({required this.value, this.label, this.icon, this.semanticLabel, this.reserve = const []})
    : assert(label != null || icon != null, 'PillSegment needs a label or an icon');

  final T value;
  final String? label;
  final Widget? icon;

  /// Tên đọc cho trình đọc màn hình (bắt buộc khi ô chỉ có biểu tượng).
  final String? semanticLabel;

  /// Các nhãn khác có thể thay vào ô này (vd. "Hôm nay", "Hôm qua", "8/12"): ô luôn đủ rộng cho nhãn dài nhất, nên đổi
  /// nhãn không làm nút xê dịch.
  final List<String> reserve;
}

/// Nút chọn kiểu viên thuốc (thiết kế dai-tu-giao-dien, thay `SegmentedButton`). Khung rãnh tròn hết cao 36; ô đang
/// chọn là khối nền chọn lùi 4 dp trong khung, chữ thương hiệu đậm 600; ô thường chữ phụ đậm 500. Không ✓, không viền.
///
/// Chọn một; [selected] null khi chưa chọn ô nào. [expand]: các ô chia đều bề ngang (mặc định); không thì mỗi ô rộng
/// theo chữ (vd. đặt cạnh tiêu đề). Cả ô cao 36 là vùng chạm; trình đọc màn hình đọc ô đang chọn là "đã chọn".
class PillSegmented<T> extends StatelessWidget {
  const PillSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.expand = true,
  });

  /// Cỡ biểu tượng trong ô.
  static const double iconSize = 18;

  /// Bề rộng một ô khi không chia đều: đệm 4 hai bên, đệm ngang trong ô, biểu tượng và chữ ([labelWidth] đã đo).
  static double cellWidth({required bool hasIcon, required bool hasLabel, double labelWidth = 0}) =>
      2 * AppSpacing.xs +
      2 * _PillCell.horizontalPadding(hasLabel: hasLabel) +
      (hasIcon ? iconSize : 0) +
      (hasIcon && hasLabel ? AppSpacing.xs : 0) +
      labelWidth;

  final List<PillSegment<T>> segments;
  final T? selected;

  /// null: cả nút tắt.
  final ValueChanged<T>? onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    // Ô rộng theo chữ ở độ đậm của ô đang chọn, kể cả khi chưa chọn: đổi lựa chọn không làm nút xê dịch.
    final measured = Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600);
    final cells = [
      for (final s in segments)
        _PillCell(
          label: s.label,
          minLabelWidth: s.label == null
              ? 0
              : [s.label!, ...s.reserve].map((l) => dsTextWidth(context, l, measured)).reduce(math.max).ceilToDouble(),
          icon: s.icon,
          semanticLabel: s.semanticLabel,
          selected: s.value == selected,
          onTap: onChanged == null ? null : () => onChanged!(s.value),
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(color: ds.track, borderRadius: AppRadius.pillRadius),
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final c in cells) expand ? Expanded(child: c) : c],
        ),
      ),
    );
  }
}

class _PillCell extends StatelessWidget {
  const _PillCell({
    required this.label,
    required this.minLabelWidth,
    required this.icon,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final String? label;
  final double minLabelWidth;
  final Widget? icon;
  final String? semanticLabel;
  final bool selected;
  final VoidCallback? onTap;

  /// Khung cao [AppSize.segmented], ô trong lùi [AppSpacing.xs] mỗi phía.
  static const double _innerHeight = AppSize.segmented - 2 * AppSpacing.xs;

  /// Đệm ngang trong ô: 12 khi có chữ, 8 khi chỉ có biểu tượng.
  static double horizontalPadding({required bool hasLabel}) => hasLabel ? AppSpacing.md : AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final enabled = onTap != null;
    final fg = selected ? ds.brand.text : ds.textSecondary;
    final color = enabled ? fg : fg.withValues(alpha: 0.38);
    final style = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w500);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null)
          IconTheme(
            data: IconThemeData(size: PillSegmented.iconSize, color: color),
            child: icon!,
          ),
        if (icon != null && label != null) const SizedBox(width: AppSpacing.xs),
        if (label != null)
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: minLabelWidth),
              child: Text(label!, style: style, textAlign: TextAlign.center),
            ),
          ),
      ],
    );
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      // Nhãn riêng bỏ ngữ nghĩa của widget con, kể cả thao tác chạm của InkWell: gắn lại thao tác ở lớp này, chỉ một lớp
      // (kiểm toán S24 22/12/2026, mục 8).
      onTap: semanticLabel != null ? onTap : null,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: _innerHeight, minWidth: _innerHeight),
            // Ô chỉ có biểu tượng đệm 8, ô có chữ đệm 12.
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding(hasLabel: label != null)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? ds.selected : ds.selected.withValues(alpha: 0),
              borderRadius: AppRadius.pillRadius,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Thẻ lọc kiểu viên thuốc (thiết kế dai-tu-giao-dien, thay `FilterChip`): cao 32, đệm ngang 12, tròn hết, không ✓.
/// Đang chọn: nền chọn, chữ thương hiệu đậm 600. Thường: nền thẻ, viền mờ, chữ phụ đậm 500. Hai thẻ cách nhau 8.
/// [icon] (vd. dấu cảnh báo) đứng trước chữ, cỡ 16, tự giữ màu; nói rõ ý nghĩa của nó trong [semanticLabel]. [label] rỗng
/// thì thẻ chỉ có biểu tượng (vd. thẻ "+"), trình đọc màn hình đọc [semanticLabel]. [dot]: chấm đỏ nhỏ sau chữ báo cần
/// chú ý (vd. người nhà có lịch vượt giới hạn); nói rõ ý nghĩa trong [semanticLabel].
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    this.semanticLabel,
    this.icon,
    this.dot = false,
    required this.selected,
    required this.onSelected,
  });

  /// Cỡ biểu tượng trước chữ.
  static const double iconSize = 16;

  /// Đường kính chấm báo sau chữ.
  static const double dotSize = 6;

  /// Chấm đỏ sau chữ.
  final bool dot;

  final String label;

  /// Biểu tượng trước chữ; null: chỉ có chữ.
  final Widget? icon;

  /// Trình đọc màn hình đọc thay [label] (vd. "50 ml" cho thẻ chỉ ghi "50").
  final String? semanticLabel;
  final bool selected;

  /// Nhận giá trị chọn mới (ngược [selected]); null: thẻ tắt.
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final enabled = onSelected != null;
    final fg = selected ? ds.brand.text : ds.textSecondary;
    final color = enabled ? fg : fg.withValues(alpha: 0.38);
    final style = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w500);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label.isEmpty ? semanticLabel : null,
      child: Material(
        color: selected ? ds.selected : ds.card,
        shape: StadiumBorder(side: selected ? BorderSide.none : BorderSide(color: ds.borderSubtle)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => onSelected!(!selected) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.smallButton, minWidth: AppSize.smallButton),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Center(
                widthFactor: 1,
                child: icon == null && !dot
                    ? Text(label, semanticsLabel: semanticLabel, style: style)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null)
                            ExcludeSemantics(
                              child: IconTheme.merge(
                                data: IconThemeData(size: iconSize, color: label.isEmpty ? color : null),
                                child: icon!,
                              ),
                            ),
                          if (label.isNotEmpty) ...[
                            if (icon != null) const SizedBox(width: AppSpacing.xs),
                            Text(label, semanticsLabel: semanticLabel, style: style),
                          ],
                          if (dot) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              key: const ValueKey('pill-dot'),
                              width: dotSize,
                              height: dotSize,
                              decoration: BoxDecoration(color: ds.danger.color, shape: BoxShape.circle),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
