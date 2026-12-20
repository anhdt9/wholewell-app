/// Thành phần nhỏ dùng chung trong các màn kho dùng chung: dấu màu người nhà, dòng cảnh báo lịch.
library;

import 'package:material_ui/material_ui.dart';

import '../../common/common_widgets.dart';

/// Màu của người nhà (chỉ số 0–5) theo bảng màu chuỗi của `design_system`.
DsTone memberTone(BuildContext context, int color) {
  final ds = context.dsColors;
  final tones = [ds.brand, ds.series2, ds.series3, ds.series4, ds.series5, ds.positive];
  return tones[color.clamp(0, tones.length - 1)];
}

/// Đầu dòng của một người nhà: ô biểu tượng mang màu của họ.
class MemberDot extends StatelessWidget {
  const MemberDot({super.key, required this.color});

  final int color;

  @override
  Widget build(BuildContext context) => IconBadge(AppDuotone.profile, tone: memberTone(context, color));
}

/// Dòng "⚠ Lịch vượt giới hạn: …" trong dòng phụ, kiểu dòng cảnh báo của thẻ lịch uống.
class MemberUlLine extends StatelessWidget {
  const MemberUlLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.dsColors.danger.color;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(color: color);
    return Row(
      children: [
        Icon(AppIcons.warning, size: AppSize.chevron, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}
