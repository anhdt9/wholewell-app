import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Thẻ nhóm (thiết kế dai-tu-giao-dien, mục Nhóm, dòng): các dòng của một nhóm trong một thẻ (nền thẻ, bo 20, viền mờ),
/// không đệm; vạch chia 1 px giữa các dòng, từ đầu chữ tới mép phải thẻ. [ListRow] bên trong tự đệm ngang 12.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children, this.dividerInset = iconRowTextInset});

  /// Đầu chữ của dòng có đầu dòng (ô biểu tượng, ô chọn): đệm 12, cột 32, khoảng 12.
  static const double iconRowTextInset = AppSpacing.md + AppSize.iconBadge + AppSize.rowGap;

  /// Đầu chữ của dòng không có đầu dòng.
  static const double textRowTextInset = AppSpacing.md;

  final List<Widget> children;

  /// Lề trái của vạch chia: [iconRowTextInset] hoặc [textRowTextInset].
  final double dividerInset;

  /// Widget nằm trong một [GroupCard] (dòng đệm 12 thay 16).
  static bool contains(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_InGroupCard>() != null;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    return _InGroupCard(
      child: Material(
        color: ds.card,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardRadius,
          side: BorderSide(color: ds.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, indent: dividerInset, color: ds.borderSubtle),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

class _InGroupCard extends InheritedWidget {
  const _InGroupCard({required super.child});

  @override
  bool updateShouldNotify(_InGroupCard oldWidget) => false;
}

/// Dòng (thiết kế dai-tu-giao-dien, mục Nhóm, dòng): đệm dọc 8, ngang 12 trong [GroupCard] (16 khi trải ngang, ở màn tìm
/// và bảng đáy); đầu dòng (ô biểu tượng, ô chọn, nút radio) trong cột 32 dp; tên 15/22 đậm 500; dòng phụ 13/18 chữ phụ,
/// tối đa [subtitleMaxLines] hàng; đuôi (mũi tên, giá trị, công tắc, nút nhỏ) cách chữ 12. Cao: một hàng có đầu dòng 48,
/// không đầu dòng tối thiểu 40, hai hàng 56.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.subtitleMaxLines = 2,
    this.destructive = false,
  });

  /// Ô biểu tượng (`IconBadge`), ô chọn hay nút radio; đặt giữa cột 32 dp.
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  /// null: không giới hạn (vd. Nguồn số liệu).
  final int? subtitleMaxLines;

  /// Dòng xóa, rút đồng ý ở cuối trang: tên màu nguy hiểm.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final horizontal = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
    return ListTile(
      contentPadding: EdgeInsetsDirectional.symmetric(horizontal: horizontal),
      minLeadingWidth: AppSize.iconBadge,
      horizontalTitleGap: AppSize.rowGap,
      minVerticalPadding: AppSpacing.sm,
      // Một hàng có đầu dòng: ô 32 và đệm 8 trên dưới (48); không đầu dòng tối thiểu 40 (theme).
      minTileHeight: leading == null ? null : AppSize.iconBadge + 2 * AppSpacing.sm,
      visualDensity: const VisualDensity(vertical: VisualDensity.minimumDensity),
      enabled: enabled,
      onTap: onTap,
      leading: leading == null
          ? null
          : SizedBox(
              width: AppSize.iconBadge,
              child: Center(child: leading),
            ),
      title: Text(title, style: destructive ? TextStyle(color: ds.danger.text) : null),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              maxLines: subtitleMaxLines,
              overflow: subtitleMaxLines == null ? null : TextOverflow.ellipsis,
            ),
      trailing: trailing,
    );
  }
}

/// Dòng con (thiết kế dai-tu-giao-dien, mục Nhóm, dòng): không đầu dòng, thẳng đầu chữ của dòng cha ([indent]); tên
/// 13/18 đậm 500, giá trị 13/18 số đều bên phải; đệm dọc 8 (cao 34).
class ListSubRow extends StatelessWidget {
  const ListSubRow({super.key, required this.title, this.value, this.indent = GroupCard.iconRowTextInset, this.onTap});

  final String title;
  final String? value;

  /// Lề trái: đầu chữ của dòng cha (56 khi dòng cha có đầu dòng, 28 khi không).
  final double indent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final t = Theme.of(context).textTheme;
    final end = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
    final row = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(indent, AppSpacing.sm, end, AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: t.bodyMedium?.copyWith(color: ds.textPrimary, fontWeight: FontWeight.w500),
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(value!, style: tabularNumberStyle(t.bodyMedium?.copyWith(color: ds.textPrimary))),
          ],
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}
