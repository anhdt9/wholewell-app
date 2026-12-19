import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'icons.dart';
import 'tokens.dart';

/// Ô biểu tượng (thiết kế dai-tu-giao-dien, mục Thẻ, lưu ý, nhãn, ô biểu tượng): ô 32 dp bo 8, nền màu [tone] nhạt
/// (10% sáng, 14% tối), biểu tượng hai tông 18 dp màu chữ của [tone]; [tone] null là ô trung tính (nền rãnh, biểu tượng
/// chữ phụ). [large]: ô 48 dp bo 12, biểu tượng 24 dp, cho trạng thái trống và lỗi. Chỉ để nhìn: trình đọc màn hình bỏ qua.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.tone, this.large = false});

  final DuotoneIconData icon;
  final DsTone? tone;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = this.tone;
    final background = tone == null ? ds.track : tone.color.withValues(alpha: dark ? 0.14 : 0.10);
    final foreground = tone == null ? ds.textSecondary : tone.text;
    final size = large ? AppSize.iconBadgeLarge : AppSize.iconBadge;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: large ? AppRadius.fieldRadius : AppRadius.smallRadius,
          ),
          child: Center(
            child: DuotoneIcon(icon, size: large ? 24 : 18, color: foreground),
          ),
        ),
      ),
    );
  }
}

/// Thẻ nội dung (thiết kế dai-tu-giao-dien): nền thẻ, bo 20, viền mờ, đệm 12. Đầu thẻ (khi có [title]): [icon] (thường
/// là [IconBadge]), tiêu đề 15/22 đậm 600, [trailing] (mũi tên, nút nhỏ); đầu thẻ cách thân 8. [onTap]: cả thẻ chạm được.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    this.icon,
    this.title,
    this.trailing,
    this.trailingOverhang = 0,
    this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final Widget? icon;
  final String? title;
  final Widget? trailing;

  /// Phần trong suốt ở mép cuối của [trailing] (vd. [AppSize.iconButtonInset] khi là nút biểu tượng): đuôi lấn vào đệm
  /// thẻ chừng này để biểu tượng thẳng mép nội dung, như `ListRow.trailingOverhang`.
  final double trailingOverhang;
  final Widget? child;
  final VoidCallback? onTap;

  /// Nền khác nền thẻ (vd. thẻ cần thao tác).
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final t = Theme.of(context).textTheme;
    final hasHeader = title != null || icon != null || trailing != null;
    final header = Row(
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: AppSize.rowGap)],
        Expanded(
          child: title == null
              ? const SizedBox.shrink()
              : Semantics(header: true, child: Text(title!, style: t.titleSmall)),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpacing.sm), trailing!],
      ],
    );
    final inner = padding.resolve(Directionality.of(context));
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasHeader)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: inner.left,
              top: inner.top,
              end: inner.right - trailingOverhang,
              bottom: child == null ? inner.bottom : AppSpacing.sm,
            ),
            child: header,
          ),
        if (child != null) Padding(padding: hasHeader ? inner.copyWith(top: 0) : inner, child: child),
      ],
    );
    const shape = RoundedRectangleBorder(borderRadius: AppRadius.cardRadius);
    return Material(
      color: color ?? ds.card,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardRadius,
        side: BorderSide(color: ds.borderSubtle),
      ),
      // Cả thẻ là một nút cho trình đọc màn hình, nhãn gồm chữ trong thẻ. Chỉ cắt hiệu ứng chạm theo góc bo thay vì
      // `Clip.antiAlias` trên cả thẻ mỗi khung hình cuộn.
      child: onTap == null
          ? body
          : Semantics(
              container: true,
              button: true,
              child: InkWell(customBorder: shape, onTap: onTap, child: body),
            ),
    );
  }
}

/// Vạch chia hai phần của một [AppCard]: 1 px viền mờ, cách mỗi phần 12.
class CardDivider extends StatelessWidget {
  const CardDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      Divider(height: 2 * AppSpacing.md + 1, thickness: 1, color: context.dsColors.borderSubtle);
}

/// Kiểu nút dùng chung ngoài theme (thiết kế dai-tu-giao-dien, mục Nút).
abstract final class DsButtonStyles {
  /// Nút nhỏ trong dòng, trong thẻ ("Đã uống", "Bỏ qua", "＋ Ghi"): cao 32, đệm ngang 12 (chữ 200% còn 8, như đệm tự thu
  /// của các nút khác), chữ 13/18 đậm 600. Dùng với nút phụ (`FilledButton.tonal`) hoặc nút viền, không dùng nút chính
  /// vì lặp trên nhiều dòng.
  static ButtonStyle small(BuildContext context) => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, AppSize.smallButton)),
    padding: WidgetStatePropertyAll(
      ButtonStyleButton.scaledPadding(
        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        MediaQuery.textScalerOf(context).scale(1),
      ),
    ),
    textStyle: WidgetStatePropertyAll(Theme.of(context).textTheme.labelMedium),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
  );

  /// Nút chữ của việc phá hủy (xóa, bỏ, ngắt): chữ màu nguy hiểm.
  static ButtonStyle destructive(BuildContext context) =>
      TextButton.styleFrom(foregroundColor: context.dsColors.danger.text);
}
