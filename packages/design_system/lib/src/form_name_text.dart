import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'text_styles.dart';

/// Một tên dạng chất trên nhãn; [highlight]: tên thuộc danh sách được làm nổi bật.
@immutable
class FormNameSpan {
  const FormNameSpan(this.text, {this.highlight = false});

  final String text;
  final bool highlight;
}

/// Tên dạng chất trên nhãn (vd. "Methylcobalamin"), nối bằng " · ", kèm lượng ở cuối nếu có. Tên được làm nổi bật có
/// chữ đậm hơn và màu nhấn của theme; tên khác giữ kiểu chữ phụ. Không gạch chân, không nền, để dòng vẫn gọn. Màu không
/// phải cách duy nhất: chữ đậm khác, và màn đặt [semanticsLabel] đọc thêm "dạng hoạt động" hay "dạng được làm nổi bật".
class FormNameText extends StatelessWidget {
  const FormNameText({
    super.key,
    required this.names,
    this.trailing,
    this.style,
    this.maxLines = 2,
    this.semanticsLabel,
  });

  final List<FormNameSpan> names;

  /// Chữ thường đặt sau các tên (vd. lượng "300 µg").
  final String? trailing;

  /// Kiểu chữ nền; mặc định chữ phụ ([DsTextStyles.secondaryText]).
  final TextStyle? style;

  /// Số dòng tối đa, quá thì cắt "…".
  final int maxLines;
  final String? semanticsLabel;

  /// Chuỗi nối các tên.
  static const separator = ' · ';

  /// Kiểu chữ của tên được làm nổi bật trên nền [base]: đậm hơn và màu nhấn (tương phản AA như mọi chữ màu nhấn).
  static TextStyle highlightStyle(BuildContext context, TextStyle base) => base.copyWith(
    fontWeight: (base.fontWeight?.value ?? 400) >= 600 ? FontWeight.w700 : FontWeight.w600,
    color: context.dsColors.brand.text,
  );

  /// Các đoạn chữ của [names] trên nền [base], nối bằng [join], để ghép vào một dòng chữ khác (vd. dòng phụ của dòng
  /// đóng góp).
  static List<TextSpan> spans(
    BuildContext context,
    List<FormNameSpan> names,
    TextStyle base, {
    String join = separator,
  }) => [
    for (final (i, n) in names.indexed) ...[
      if (i > 0) TextSpan(text: join),
      TextSpan(text: n.text, style: n.highlight ? highlightStyle(context, base) : null),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final base = style ?? context.secondaryText ?? const TextStyle();
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          ...spans(context, names, base),
          if (trailing != null && trailing!.isNotEmpty) TextSpan(text: ' $trailing'),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      semanticsLabel: semanticsLabel,
    );
  }
}
