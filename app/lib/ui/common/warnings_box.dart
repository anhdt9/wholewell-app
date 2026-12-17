/// Khung tóm tắt cảnh báo ở đầu màn (đặc tả ul-card-unify, mục 2): khung "Cảnh báo hôm nay" ở Hôm nay và khung "Lịch hôm
/// nay vượt giới hạn an toàn" ở Lần uống hôm nay.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'common_widgets.dart';

/// Một thẻ nhóm nền nhạt, mỗi cảnh báo một dòng; hàng đầu có biểu tượng và [title], ✕ đóng cả khung khi có [onClose]. Có
/// chất vượt giới hạn an toàn ([danger]) thì màu nguy hiểm, không thì màu chú ý.
class WarningsBox extends StatelessWidget {
  const WarningsBox({
    super.key,
    required this.title,
    required this.danger,
    required this.children,
    this.onClose,
    this.footer,
  });

  final String title;
  final bool danger;
  final List<Widget> children;

  /// Đóng cả khung; null: không có ✕.
  final VoidCallback? onClose;

  /// Câu khuyên chung ở cuối khung; null: không có.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ds = context.dsColors;
    final tone = danger ? ds.danger : ds.warning;
    final titleStyle = t.titleSmall?.copyWith(color: tone.onContainer);
    final close = onClose;
    return GroupCard(
      tone: tone,
      dividerInset: GroupCard.textRowTextInset,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            close == null ? AppSpacing.md : AppSpacing.xs,
            close == null ? AppSpacing.md : AppSpacing.md - AppSize.iconButtonInset,
            close == null ? AppSpacing.sm : AppSpacing.xs,
          ),
          child: Row(
            children: [
              // Tiêu đề xuống dòng (chữ lớn, máy hẹp): biểu tượng ngang dòng đầu, không nằm giữa các dòng.
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: _lineHeight(context, titleStyle),
                      child: Center(
                        child: ExcludeSemantics(
                          child: DuotoneIcon(AppDuotone.warning, size: 20, color: tone.onContainer),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Semantics(header: true, child: Text(title, style: titleStyle)),
                    ),
                  ],
                ),
              ),
              if (close != null)
                IconButton(
                  tooltip: l10n.todayAlertHideTooltip,
                  icon: const Icon(AppIcons.close),
                  color: tone.onContainer,
                  onPressed: close,
                ),
            ],
          ),
        ),
        ...children,
        if (footer case final text?)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(text, style: t.bodySmall),
          ),
      ],
    );
  }

  /// Chiều cao một dòng của [style] theo cỡ chữ người dùng chọn (kiểu chữ của theme luôn đặt `height`).
  static double _lineHeight(BuildContext context, TextStyle? style) =>
      MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 14) * (style?.height ?? 1.43);
}

/// Bố cục một mục trong khung cảnh báo: tên và lượng cùng hàng (chữ lớn thì lượng xuống dưới), các câu bên dưới rộng hết
/// thẻ; mũi tên ở đuôi khi mục mở được.
class WarningLines extends StatelessWidget {
  const WarningLines({
    super.key,
    required this.title,
    required this.amount,
    required this.amountColor,
    required this.details,
    this.chevron = false,
  });

  final String title;
  final String amount;
  final Color amountColor;
  final List<Widget> details;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              style: tabularNumberStyle(t.bodyMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ResponsiveStatRow(
                    leading: Text(title, style: ListRow.titleStyle(context)),
                    trailing: Text(amount, style: tabularNumberStyle(t.titleSmall?.copyWith(color: amountColor))),
                  ),
                  ...details,
                ],
              ),
            ),
          ),
          if (chevron) ...[const SizedBox(width: AppSpacing.sm), const Chevron()],
        ],
      ),
    );
  }
}
