import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'ds_colors.dart';
import 'icons.dart';
import 'pills.dart';
import 'text_size.dart';
import 'text_styles.dart';
import 'tokens.dart';

/// Thẻ nhóm (thiết kế dai-tu-giao-dien, mục Nhóm, dòng): các dòng của một nhóm trong một thẻ (nền thẻ, bo 20, viền mờ),
/// không đệm; vạch chia 1 px giữa các dòng, từ đầu chữ tới mép phải thẻ. [ListRow] bên trong tự đệm ngang 12.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children, this.dividerInset = iconRowTextInset, this.tone});

  /// Đầu chữ của dòng có đầu dòng (ô biểu tượng, ô chọn): đệm 12, cột 32, khoảng 12.
  static const double iconRowTextInset = AppSpacing.md + AppSize.iconBadge + AppSize.rowGap;

  /// Đầu chữ của dòng không có đầu dòng.
  static const double textRowTextInset = AppSpacing.md;

  final List<Widget> children;

  /// Lề trái của vạch chia: [iconRowTextInset] hoặc [textRowTextInset].
  final double dividerInset;

  /// Thẻ cảnh báo gồm nhiều mục: nền nhạt, viền và vạch chia theo màu mức (như `NoticeCard`); null: thẻ thường.
  final DsTone? tone;

  /// Widget nằm trong một [GroupCard] (dòng đệm 12 thay 16).
  static bool contains(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_InGroupCard>() != null;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final line = tone?.color.withValues(alpha: 0.3) ?? ds.borderSubtle;
    return _InGroupCard(
      child: Material(
        color: tone?.container ?? ds.card,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardRadius,
          side: BorderSide(color: line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, indent: dividerInset, color: line),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Một dòng của thẻ nhóm dựng dần: các dòng xếp liền nhau trong `ListView` trông như một [GroupCard], mà chỉ dựng các
/// dòng đang hiện (danh sách hoạt động, món đã lưu, nhật ký ngày). Tự có lề màn 16 hai bên. Danh sách có sẵn mọi dòng thì
/// dùng [GroupCardSlice.of].
class GroupCardSlice extends StatelessWidget {
  const GroupCardSlice({
    super.key,
    required this.first,
    required this.last,
    this.dividerInset = GroupCard.iconRowTextInset,
    required this.child,
  });

  /// [rows] thành các phần tử liền nhau của danh sách; khóa của dòng chuyển cho phần tử để xóa, thêm dòng không lẫn.
  static List<Widget> of(List<Widget> rows, {double dividerInset = GroupCard.iconRowTextInset}) => [
    for (final (i, row) in rows.indexed)
      GroupCardSlice(
        key: row.key == null ? null : ValueKey(row.key),
        first: i == 0,
        last: i == rows.length - 1,
        dividerInset: dividerInset,
        child: row,
      ),
  ];

  final bool first;
  final bool last;
  final double dividerInset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    const round = Radius.circular(AppRadius.card);
    final radius = BorderRadius.vertical(top: first ? round : Radius.zero, bottom: last ? round : Radius.zero);
    final side = BorderSide(color: ds.borderSubtle);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: _InGroupCard(
        child: Material(
          color: ds.card,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border(
                left: side,
                right: side,
                top: first ? side : BorderSide.none,
                bottom: last ? side : BorderSide.none,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!first) Divider(height: 1, thickness: 1, indent: dividerInset, color: ds.borderSubtle),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Các mục của một [GroupCard] phân cách bằng nền xen kẽ thay vạch chia: mục thứ 1, 3, 5… nền thẻ, mục thứ 2, 4, 6… nền
/// [DsColors.stripe]. Dùng khi mỗi mục là một khối nhiều hàng (tên, thanh, dòng con, phần gập mở), vạch chia không đủ để
/// thấy hàng nào thuộc mục nào. Khóa của mục chuyển cho phần tử để đổi bộ lọc không lẫn trạng thái gập mở.
class StripedRows extends StatelessWidget {
  const StripedRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed)
          ColoredBox(
            key: child.key == null ? null : ValueKey(child.key),
            color: i.isOdd ? ds.stripe : ds.card,
            // Hiệu ứng chạm vẽ trên nền của mục, không bị nền che.
            child: Material(type: MaterialType.transparency, child: child),
          ),
      ],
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
    this.titleSemanticLabel,
    this.titleMaxLines,
    this.tags = const [],
    this.subtitle,
    this.trailing,
    this.trailingOverhang = 0,
    this.onTap,
    this.enabled = true,
    this.subtitleMaxLines = 2,
    this.subtitleStyle,
    this.subtitleIcon,
    this.subtitleWidget,
    this.destructive = false,
    this.tone,
    this.flush = false,
    this.minHeight,
  });

  /// Đệm trên dưới của dòng.
  static const double verticalPadding = AppSpacing.sm;

  /// Kiểu chữ của tên dòng (15/22 đậm 500), cho dòng có bố cục riêng trong thẻ (dòng vi chất, thẻ sản phẩm).
  static TextStyle titleStyle(BuildContext context) =>
      Theme.of(context).listTileTheme.titleTextStyle ?? Theme.of(context).textTheme.bodyLarge!;

  /// Ô biểu tượng (`IconBadge`), ô chọn hay nút radio; đặt giữa cột 32 dp.
  final Widget? leading;
  final String title;

  /// Trình đọc màn hình đọc thay [title] (vd. câu gồm cả dòng phụ và nơi sẽ mở).
  final String? titleSemanticLabel;

  /// null: tên dài thì xuống dòng; đặt số hàng thì phần thừa cắt "…".
  final int? titleMaxLines;

  /// Nhãn trạng thái (`StatusTag`) ngay sau tên; hết chỗ thì xuống dưới tên.
  final List<Widget> tags;
  final String? subtitle;
  final Widget? trailing;

  /// Phần trong suốt ở mép cuối của đuôi (ô chạm lớn hơn hình: [AppSize.iconButtonInset], [AppSize.checkboxInset]): đuôi
  /// lấn vào đệm cuối chừng này để hình thẳng cột với mũi tên của dòng khác.
  final double trailingOverhang;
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

  /// Làm nổi dòng cần người dùng để ý: nền nhạt theo màu mức, dòng phụ cùng màu chữ của mức; null: dòng thường.
  final DsTone? tone;

  /// Không đệm ngang: dòng nằm trong vùng đã có lề (vd. nội dung hộp thoại).
  final bool flush;

  /// Cao tối thiểu khi đuôi dòng cao hơn thường (vd. nút chọn); mặc định 48 khi có đầu dòng, 40 khi không.
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final horizontal = flush ? 0.0 : (GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg);
    final name = Text(
      title,
      semanticsLabel: titleSemanticLabel,
      style: tabularNumberStyle(destructive ? TextStyle(color: ds.danger.text) : null),
      maxLines: titleMaxLines,
      overflow: titleMaxLines == null ? null : TextOverflow.ellipsis,
    );
    return ListTile(
      contentPadding: EdgeInsetsDirectional.only(start: horizontal, end: horizontal - trailingOverhang),
      minLeadingWidth: AppSize.iconBadge,
      horizontalTitleGap: AppSize.rowGap,
      minVerticalPadding: verticalPadding,
      // Một hàng có đầu dòng: ô 32 và đệm 8 trên dưới (48); không đầu dòng tối thiểu 40 (theme).
      minTileHeight: minHeight ?? (leading == null ? null : AppSize.iconBadge + 2 * verticalPadding),
      visualDensity: const VisualDensity(vertical: VisualDensity.minimumDensity),
      enabled: enabled,
      onTap: onTap,
      tileColor: tone?.container,
      leading: leading == null
          ? null
          : SizedBox(
              width: AppSize.iconBadge,
              child: Center(child: leading),
            ),
      title: tags.isEmpty
          ? name
          : Wrap(spacing: AppSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [name, ...tags]),
      subtitle: subtitleWidget ?? (subtitle == null ? null : _subtitle()),
      trailing: trailing,
    );
  }
}

/// Dòng kết quả tìm kiếm gọn nhẹ: giữ mật độ, khoảng đệm và kiểu chữ của [ListRow] trải ngang nhưng không dựng
/// `ListTile`, `AnimatedDefaultTextStyle` hay `Wrap`, để danh sách tìm dài vẫn mượt ở 120 Hz.
class SearchResultRow extends StatelessWidget {
  const SearchResultRow({
    super.key,
    required this.title,
    this.tagLabel,
    this.stackTag = false,
    this.subtitle,
    this.subtitleMaxLines = 2,
    this.trailingText,
    this.trailingIcon = const Chevron(),
    this.titleStyle,
    this.subtitleStyle,
    this.trailingStyle,
    this.tagStyle,
    this.tagBgColor,
    this.onTap,
  });

  final String title;
  final String? tagLabel;

  /// Xếp nhãn xuống dưới tên (chữ lớn ≥ 130%) để tên món không bị bó hẹp.
  final bool stackTag;
  final String? subtitle;
  final int? subtitleMaxLines;
  final String? trailingText;
  final Widget trailingIcon;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;
  final TextStyle? trailingStyle;
  final TextStyle? tagStyle;
  final Color? tagBgColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tag = tagLabel == null
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(color: tagBgColor, borderRadius: AppRadius.pillRadius),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
              child: Text(tagLabel!, style: tagStyle),
            ),
          );
    final Widget titleWidget = tag == null
        ? Text(title, style: titleStyle)
        : stackTag
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: titleStyle),
              const SizedBox(height: AppSpacing.xs),
              tag,
            ],
          )
        : Row(
            children: [
              Flexible(child: Text(title, style: titleStyle)),
              const SizedBox(width: AppSpacing.sm),
              tag,
            ],
          );
    final hasTrailingText = trailingText != null;
    final trailing = hasTrailingText
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(trailingText!, style: trailingStyle),
              const SizedBox(width: AppSpacing.sm),
              trailingIcon,
            ],
          )
        : trailingIcon;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: subtitle == null ? 40 : 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: ListRow.verticalPadding),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: subtitleStyle,
                        maxLines: subtitleMaxLines,
                        overflow: subtitleMaxLines == null ? null : TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSize.rowGap),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

extension on ListRow {
  Widget _subtitle() {
    final text = Text(
      subtitle!,
      style: tabularNumberStyle(subtitleStyle ?? (tone == null ? null : TextStyle(color: tone!.onContainer))),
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

/// Hàng nút nhỏ dưới chữ của một dòng (đặt trong `ListRow.subtitleWidget`): cách chữ 4, hai nút cách 8, hết chỗ thì xuống
/// hàng. Mọi nút bên trong nhận kiểu nhỏ ([DsButtonStyles.small]).
class RowActions extends StatelessWidget {
  const RowActions({super.key, required this.children, this.padding = const EdgeInsets.only(top: AppSpacing.xs)});

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = DsButtonStyles.small(context);
    return FilledButtonTheme(
      data: FilledButtonThemeData(style: small.merge(theme.filledButtonTheme.style)),
      child: OutlinedButtonTheme(
        data: OutlinedButtonThemeData(style: small.merge(theme.outlinedButtonTheme.style)),
        child: Padding(
          padding: padding,
          child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: children),
        ),
      ),
    );
  }
}

/// Dòng con (thiết kế dai-tu-giao-dien, mục Nhóm, dòng): không đầu dòng, thẳng đầu chữ của dòng cha ([indent]); tên
/// 13/18 đậm 500, dòng phụ 13/18 chữ phụ, giá trị 13/18 đậm 500 số đều bên phải; đệm dọc 8 (một hàng cao 34). Chữ lớn
/// thì giá trị xuống dưới tên, để tên có cả bề ngang.
class ListSubRow extends StatelessWidget {
  const ListSubRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.indent = GroupCard.iconRowTextInset,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? value;

  /// Lề trái: đầu chữ của dòng cha (56 khi dòng cha có đầu dòng, [nestedIndent] khi không).
  final double indent;
  final VoidCallback? onTap;

  /// Lề của dòng con khi dòng cha không có đầu dòng: thụt 16 so với chữ của dòng cha.
  static const double nestedIndent = GroupCard.textRowTextInset + AppSpacing.lg;

  /// Kiểu chữ của tên dòng con (13/18 đậm 500), cho dòng con có bố cục riêng.
  static TextStyle titleStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium!
          .copyWith(color: context.dsColors.textPrimary, fontWeight: FontWeight.w500);

  @override
  Widget build(BuildContext context) {
    final end = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final strong = tabularNumberStyle(titleStyle(context));
    final amount = value == null || value!.isEmpty ? null : Text(value!, style: strong);
    final row = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(indent, AppSpacing.sm, end, AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: strong),
                // Chữ lớn: lượng xuống ngay dưới tên, trước dòng phụ.
                if (large && amount != null) amount,
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!, style: tabularNumberStyle(context.secondaryText)),
              ],
            ),
          ),
          if (!large && amount != null) ...[const SizedBox(width: AppSpacing.sm), amount],
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Dòng gập mở (thiết kế dai-tu-giao-dien, mục Nhóm, dòng; thay `ExpansionTile` đặt trong màn): tên như [ListRow], mũi
/// tên lên xuống ở đuôi; [children] là dòng con ([ListSubRow]) hay đoạn chữ, không có vạch chia. Đang mở thì dòng tên có
/// nền chọn nhạt, để cuộn ngược lên vẫn nhận ra chỗ chạm để gập (chủ dự án yêu cầu 11/12/2026). Tùy chọn: số ở đuôi
/// ([value]; chữ lớn thì xuống dưới tên), nhãn cạnh tên ([tag]).
class ExpandRow extends StatefulWidget {
  const ExpandRow({
    super.key,
    this.leading,
    required this.title,
    this.value,
    this.danger = false,
    this.tag,
    required this.children,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
  });

  final Widget? leading;
  final String title;

  /// Số ở đuôi, trước mũi tên.
  final String? value;

  /// [value] là mức vượt: chữ đỏ.
  final bool danger;
  final Widget? tag;
  final List<Widget> children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  /// Đoạn chữ bên trong dòng gập mở, thẳng đầu chữ của dòng cha có đầu dòng.
  static const EdgeInsetsGeometry textPadding = EdgeInsetsDirectional.fromSTEB(
    GroupCard.iconRowTextInset,
    0,
    AppSpacing.md,
    AppSpacing.md,
  );

  @override
  State<ExpandRow> createState() => _ExpandRowState();
}

class _ExpandRowState extends State<ExpandRow> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final leading = widget.leading;
    final horizontal = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
    final ds = context.dsColors;
    // Nền của dòng tên đi qua theme của `ListTile` bên trong `ExpansionTile`; dòng con đặt lại nền trong suốt.
    return ListTileTheme.merge(tileColor: _expanded ? ds.selected : null, child: _tile(leading, horizontal, ds));
  }

  Widget _title(DsColors ds) {
    final name = Text(widget.title, style: tabularNumberStyle(_expanded ? TextStyle(color: ds.brand.text) : null));
    final (value, tag) = (widget.value, widget.tag);
    if (value == null && tag == null) return name;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final amount = value == null
        ? null
        : Text(value, style: tabularNumberStyle(TextStyle(color: widget.danger ? ds.danger.text : ds.textPrimary)));
    final head = tag == null
        ? name
        : Wrap(spacing: AppSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [name, tag]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (large || amount == null) ...[
          head,
          ?amount,
        ] else
          Row(
            children: [
              Expanded(child: head),
              const SizedBox(width: AppSpacing.sm),
              amount,
            ],
          ),
      ],
    );
  }

  Widget _tile(Widget? leading, double horizontal, DsColors ds) => ExpansionTile(
    tilePadding: EdgeInsetsDirectional.symmetric(horizontal: horizontal),
    minTileHeight: leading == null ? null : AppSize.iconBadge + 2 * ListRow.verticalPadding,
    visualDensity: const VisualDensity(vertical: VisualDensity.minimumDensity),
    leading: leading == null
        ? null
        : SizedBox(
            width: AppSize.iconBadge,
            child: Center(child: leading),
          ),
    title: _title(ds),
    // Cùng mũi tên với tiêu đề nhóm gập mở (`SectionHeader`), tô màu nhấn khi đang mở đồng bộ với nhóm vi chất.
    trailing: Chevron.expand(expanded: _expanded, color: _expanded ? ds.brand.text : null),
    // Không kẻ đường trên, dưới khi mở: vạch chia do thẻ nhóm kẻ giữa các dòng.
    shape: const Border(),
    collapsedShape: const Border(),
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    initiallyExpanded: widget.initiallyExpanded,
    onExpansionChanged: (expanded) {
      setState(() => _expanded = expanded);
      widget.onExpansionChanged?.call(expanded);
    },
    children: [
      ListTileTheme.merge(
        tileColor: const Color(0x00000000),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
      ),
    ],
  );
}

/// Công tắc đúng cỡ hình 52 × 32: `Switch` của Flutter rộng 60, thừa 4 trong suốt mỗi bên, nên để nguyên thì không thẳng
/// cột đuôi của dòng khác và chiếm chỗ của tên dòng.
class DsSwitch extends StatelessWidget {
  const DsSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Align(
    widthFactor: 52 / 60,
    heightFactor: 1,
    child: Switch(value: value, onChanged: onChanged),
  );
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
        trailing: DsSwitch(value: value, onChanged: changed),
      ),
    );
  }
}

/// Dòng có ô chọn ở đầu dòng (thay `CheckboxListTile`): ô chọn trong cột 32 dp nên chữ thẳng các dòng có ô biểu tượng;
/// chạm cả dòng là đổi. [atEnd]: ô chọn ở đuôi, cạnh ngoài thẳng cột biểu tượng đuôi của dòng khác, chữ vẫn thẳng cột
/// chữ; dùng khi ô chọn là tùy chọn của dòng trên nó, không phải một mục trong danh sách.
class CheckboxRow extends StatelessWidget {
  const CheckboxRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.trailing,
    this.atEnd = false,
    this.flush = false,
    this.isError = false,
  }) : assert(!atEnd || trailing == null, 'the checkbox takes the trailing slot');

  final String title;
  final String? subtitle;
  final bool atEnd;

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
    final checkbox = Checkbox(
      value: value,
      isError: isError,
      tristate: value == null,
      onChanged: changed == null ? null : (_) => toggle(),
    );
    return MergeSemantics(
      child: ListRow(
        leading: atEnd ? const SizedBox.shrink() : checkbox,
        title: title,
        subtitle: subtitle,
        subtitleStyle: isError ? TextStyle(color: context.dsColors.danger.text) : null,
        subtitleMaxLines: null,
        trailing: atEnd ? checkbox : trailing,
        trailingOverhang: atEnd ? AppSize.checkboxInset : 0,
        flush: flush,
        enabled: changed != null,
        onTap: changed == null ? null : toggle,
      ),
    );
  }
}

/// Dòng một lần theo giờ trong danh sách đánh dấu (lịch sử uống): giờ ở cột đầu thẳng hàng chữ tên, rộng bằng "00:00"
/// cho mọi dòng cùng cột (giờ rỗng vẫn giữ chỗ); dòng phụ dưới tên; ô chọn ở cuối, thẳng cột mũi tên của dòng khác.
/// Đặt trong [GroupCard] với `dividerInset: GroupCard.textRowTextInset`. [onChanged] null: ô tắt, chữ mờ (vd. lần chưa
/// tới giờ). Chạm cả dòng là đổi.
class TimedCheckRow extends StatelessWidget {
  const TimedCheckRow({
    super.key,
    required this.time,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String time;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final theme = Theme.of(context);
    final changed = onChanged;
    final enabled = changed != null;
    void toggle() => changed?.call(!value);
    final horizontal = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
    final titleStyle = tabularNumberStyle(
      ListRow.titleStyle(context).copyWith(color: enabled ? null : ds.textSecondary),
    );
    final subtitleStyle = tabularNumberStyle(
      (theme.listTileTheme.subtitleTextStyle ?? theme.textTheme.bodyMedium)?.copyWith(color: ds.textSecondary),
    );
    final timeCell = Stack(
      children: [
        ExcludeSemantics(
          child: Opacity(opacity: 0, child: Text('00:00', style: titleStyle)),
        ),
        Text(time, style: titleStyle),
      ],
    );
    return MergeSemantics(
      child: InkWell(
        onTap: enabled ? toggle : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.iconBadge + 2 * ListRow.verticalPadding),
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: horizontal,
              end: horizontal - AppSize.checkboxInset,
              top: ListRow.verticalPadding,
              bottom: ListRow.verticalPadding,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      timeCell,
                      const SizedBox(width: AppSize.rowGap),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: titleStyle),
                            if (subtitle != null) Text(subtitle!, style: subtitleStyle),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Checkbox(value: value, onChanged: enabled ? (_) => toggle() : null),
              ],
            ),
          ),
        ),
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
    this.action,
    this.enabled = true,
    this.flush = false,
  });

  final T value;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Nút việc riêng của dòng (vd. "Ghi" ghi nhanh): nằm ngoài phần gộp trợ năng của dòng, nên trình đọc màn hình đọc
  /// ô chọn và nút thành hai mục. Bên phải dòng; chữ từ 130% thì xuống dưới tên.
  final Widget? action;
  final bool enabled;

  /// Không đệm ngang (trong hộp thoại).
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf<T>(context);
    final row = MergeSemantics(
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
    final action = this.action;
    if (action == null) return row;
    final edge = flush ? 0.0 : AppSpacing.md;
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: edge + AppSize.iconBadge + AppSize.rowGap,
              end: edge,
              bottom: AppSpacing.sm,
            ),
            child: Align(alignment: AlignmentDirectional.centerStart, child: action),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: row),
        Padding(
          padding: EdgeInsetsDirectional.only(end: edge),
          child: action,
        ),
      ],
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
      // Bề rộng nút chọn theo từng ô (chữ đo ở độ đậm của ô đang chọn).
      final label = theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600);
      var picker = 0.0;
      for (final s in segments) {
        picker += PillSegmented.cellWidth(
          hasIcon: s.icon != null,
          hasLabel: s.label != null,
          labelWidth: s.label == null ? 0 : dsTextWidth(context, s.label!, label).ceilToDouble(),
        );
      }
      final pad = GroupCard.contains(context) ? AppSpacing.md : AppSpacing.lg;
      final lead = leading == null ? 0.0 : AppSize.iconBadge + AppSize.rowGap;
      final room = box.maxWidth - pad - lead - AppSize.rowGap - picker - pad;
      PillSegmented<T> pills({required bool expand}) =>
          PillSegmented<T>(expand: expand, segments: segments, selected: selected, onChanged: onChanged);
      if (dsTextWidth(context, title, ListRow.titleStyle(context)) <= room) {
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
