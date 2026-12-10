import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'pills.dart';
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
    this.subtitleStyle,
    this.subtitleIcon,
    this.subtitleWidget,
    this.destructive = false,
    this.flush = false,
    this.minHeight,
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

  /// Ghép vào kiểu dòng phụ của theme (vd. màu chú ý). Tên dòng và dòng phụ luôn dùng chữ số đều.
  final TextStyle? subtitleStyle;

  /// Biểu tượng nhỏ trước dòng phụ (vd. ⚠ khi cần nhắc).
  final Widget? subtitleIcon;

  /// Dòng phụ tự dựng, thay [subtitle] (vd. giá trị xuống dòng khi chữ lớn, có ngữ nghĩa riêng); vẫn nhận kiểu chữ
  /// dòng phụ của theme.
  final Widget? subtitleWidget;

  /// Dòng xóa, rút đồng ý ở cuối trang: tên màu nguy hiểm.
  final bool destructive;

  /// Không đệm ngang: dòng nằm trong vùng đã có lề (vd. nội dung hộp thoại).
  final bool flush;

  /// Cao tối thiểu khi đuôi dòng cao hơn thường (vd. nút chọn); mặc định 48 khi có đầu dòng, 40 khi không.
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final horizontal = flush ? 0.0 : (GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg);
    return ListTile(
      contentPadding: EdgeInsetsDirectional.symmetric(horizontal: horizontal),
      minLeadingWidth: AppSize.iconBadge,
      horizontalTitleGap: AppSize.rowGap,
      minVerticalPadding: AppSpacing.sm,
      // Một hàng có đầu dòng: ô 32 và đệm 8 trên dưới (48); không đầu dòng tối thiểu 40 (theme).
      minTileHeight: minHeight ?? (leading == null ? null : AppSize.iconBadge + 2 * AppSpacing.sm),
      visualDensity: const VisualDensity(vertical: VisualDensity.minimumDensity),
      enabled: enabled,
      onTap: onTap,
      leading: leading == null
          ? null
          : SizedBox(
              width: AppSize.iconBadge,
              child: Center(child: leading),
            ),
      title: Text(title, style: tabularNumberStyle(destructive ? TextStyle(color: ds.danger.text) : null)),
      subtitle: subtitleWidget ?? (subtitle == null ? null : _subtitle()),
      trailing: trailing,
    );
  }
}

extension on ListRow {
  Widget _subtitle() {
    final text = Text(
      subtitle!,
      style: tabularNumberStyle(subtitleStyle),
      maxLines: subtitleMaxLines,
      overflow: subtitleMaxLines == null ? null : TextOverflow.ellipsis,
    );
    final icon = subtitleIcon;
    if (icon == null) return text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: IconTheme.merge(
            data: IconThemeData(size: 16, color: subtitleStyle?.color),
            child: icon,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: text),
      ],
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

/// Dòng có công tắc ở đuôi (thay `SwitchListTile`): chạm cả dòng là bật tắt; trình đọc màn hình đọc một nút gồm tên,
/// dòng phụ và trạng thái bật tắt.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final bool value;

  /// null: dòng tắt.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final changed = onChanged;
    return MergeSemantics(
      child: ListRow(
        leading: leading,
        title: title,
        subtitle: subtitle,
        subtitleMaxLines: null,
        enabled: changed != null,
        onTap: changed == null ? null : () => changed(!value),
        trailing: Switch(value: value, onChanged: changed),
      ),
    );
  }
}

/// Dòng có ô chọn ở đầu dòng (thay `CheckboxListTile`): ô chọn trong cột 32 dp nên chữ thẳng các dòng có ô biểu tượng;
/// chạm cả dòng là đổi.
class CheckboxRow extends StatelessWidget {
  const CheckboxRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.trailing,
    this.flush = false,
    this.isError = false,
  });

  final String title;
  final String? subtitle;

  /// Không đệm ngang (trong hộp thoại).
  final bool flush;

  /// Thiếu lựa chọn bắt buộc: ô chọn và dòng phụ (câu lỗi) màu nguy hiểm.
  final bool isError;

  /// null: chưa chọn hết (ô chọn ba trạng thái).
  final bool? value;
  final ValueChanged<bool>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final changed = onChanged;
    void toggle() => changed?.call(!(value ?? false));
    return MergeSemantics(
      child: ListRow(
        leading: Checkbox(
          value: value,
          isError: isError,
          tristate: value == null,
          onChanged: changed == null ? null : (_) => toggle(),
        ),
        title: title,
        subtitle: subtitle,
        subtitleStyle: isError ? TextStyle(color: context.dsColors.danger.text) : null,
        subtitleMaxLines: null,
        trailing: trailing,
        flush: flush,
        enabled: changed != null,
        onTap: changed == null ? null : toggle,
      ),
    );
  }
}

/// Dòng có nút radio ở đầu dòng (thay `RadioListTile`), đặt trong `RadioGroup<T>`: chạm cả dòng là chọn [value].
class RadioRow<T> extends StatelessWidget {
  const RadioRow({
    super.key,
    required this.value,
    required this.title,
    this.subtitle,
    this.trailing,
    this.enabled = true,
    this.flush = false,
  });

  final T value;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool enabled;

  /// Không đệm ngang (trong hộp thoại).
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf<T>(context);
    return MergeSemantics(
      child: ListRow(
        leading: Radio<T>(value: value, enabled: enabled),
        title: title,
        subtitle: subtitle,
        subtitleMaxLines: null,
        trailing: trailing,
        flush: flush,
        enabled: enabled,
        onTap: !enabled || group == null ? null : () => group.onChanged(value),
      ),
    );
  }
}

/// Dòng có nút chọn viên thuốc (thiết kế dai-tu-giao-dien): nút chọn cạnh tên, sát mép phải khi đủ chỗ; không đủ (chữ
/// lớn, màn hẹp) thì nút chọn hết bề ngang dưới tên và dòng phụ ghi [selectedLabel].
class PickerRow<T> extends StatelessWidget {
  const PickerRow({
    super.key,
    this.leading,
    required this.title,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.selectedLabel,
  });

  final Widget? leading;
  final String title;
  final List<PillSegment<T>> segments;
  final T? selected;
  final ValueChanged<T>? onChanged;

  /// Giá trị đang chọn, hiện ở dòng phụ khi nút chọn xuống dưới.
  final String? selectedLabel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final theme = Theme.of(context);
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      double width(String text, TextStyle? style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final w = painter.width;
        painter.dispose();
        return w;
      }

      // Bề rộng nút chọn theo từng ô (chữ đo ở độ đậm của ô đang chọn).
      final label = theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600);
      var picker = 0.0;
      for (final s in segments) {
        picker += PillSegmented.cellWidth(
          hasIcon: s.icon != null,
          hasLabel: s.label != null,
          labelWidth: s.label == null ? 0 : width(s.label!, label),
        );
      }
      final pad = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
      final lead = leading == null ? 0.0 : AppSize.iconBadge + AppSize.rowGap;
      final room = box.maxWidth - pad - lead - AppSize.rowGap - picker - pad;
      final titleStyle = theme.listTileTheme.titleTextStyle ?? theme.textTheme.bodyLarge;
      PillSegmented<T> pills({required bool expand}) =>
          PillSegmented<T>(expand: expand, segments: segments, selected: selected, onChanged: onChanged);
      if (width(title, titleStyle) <= room) {
        return ListRow(
          leading: leading,
          title: title,
          trailing: pills(expand: false),
          // Nút chọn 36 cách mép dòng 8.
          minHeight: AppSize.segmented + 2 * AppSpacing.sm,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListRow(leading: leading, title: title, subtitle: selectedLabel),
          Padding(padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.md), child: pills(expand: true)),
        ],
      );
    },
  );
}
