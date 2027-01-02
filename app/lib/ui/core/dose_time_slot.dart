/// Một giờ uống có cột giờ bên trái, dùng chung cho Lần uống hôm nay, Chưa đánh dấu và thời gian biểu uống nước.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/schedule_phase.dart' show DoseSlotStatus;
import '../../l10n/app_localizations.dart';
import '../common/common_widgets.dart';
import 'date_time_format.dart';
import 'text_measure.dart';

/// Giờ uống ở cột trái, các dòng của giờ đó ([children], dòng danh sách) bên phải; đặt trong thẻ nhóm. Có [status] thì
/// dưới giờ là dấu trạng thái; [lineAbove], [lineBelow] nối các giờ thành dòng thời gian.
///
/// Cột giờ rộng theo chữ ở cỡ chữ hệ thống (chữ số rộng bằng nhau nên các giờ thẳng cột) và cao theo các dòng bên phải
/// nhờ [Stack]. Không dùng [IntrinsicHeight]: [ListTile] tính thiếu chiều cao nội tại khi tên xuống dòng, làm hai giờ đè
/// lên nhau.
class DoseTimeSlot extends StatelessWidget {
  const DoseTimeSlot({
    super.key,
    required this.time,
    this.status,
    this.lineAbove = false,
    this.lineBelow = false,
    required this.children,
  });

  /// Phút trong ngày.
  final int time;
  final DoseSlotStatus? status;
  final bool lineAbove;
  final bool lineBelow;
  final List<Widget> children;

  /// Cỡ dấu trạng thái: bằng cao một dòng phụ 13/18.
  static const double _markSize = 18;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    // Giờ 14 sp đậm 600 (vai nút): cột hẹp đủ để "Đánh dấu cả N" một dòng ở chữ 200%, 360 dp.
    final timeStyle = tabularNumberStyle(t.labelLarge);
    final column = math.max(
      _markSize,
      measureTextWidth('00:00', timeStyle, scaler: scaler, direction: Directionality.of(context)).ceilToDouble(),
    );
    final nameStyle = t.bodyLarge!;
    final status = this.status;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: AppSpacing.md + column, bottom: lineBelow ? AppSpacing.sm : 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
        PositionedDirectional(
          start: AppSpacing.md,
          top: 0,
          bottom: 0,
          width: column,
          child: Column(
            children: [
              // Phần cuối của đường nối từ giờ trước, dừng ngay trên giờ này.
              SizedBox(
                height: ListRow.verticalPadding,
                child: lineAbove
                    ? const Padding(
                        padding: EdgeInsets.only(bottom: AppSpacing.xs),
                        child: _Connector(),
                      )
                    : null,
              ),
              // Giờ canh giữa dòng tên đầu tiên; dấu ngay dưới, ngang dòng phụ. Cụm hai thứ vừa đúng hai dòng chữ nên
              // nằm giữa dòng danh sách (chủ dự án yêu cầu 04/12/2026).
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: scaler.scale(nameStyle.fontSize!) * nameStyle.height!),
                child: Center(
                  child: Semantics(header: true, child: Text(formatMinutesHhMm(time), style: timeStyle)),
                ),
              ),
              // Chỉ để nhìn: trạng thái từng lần đã có chữ hoặc nút ở dòng.
              if (status != null) ExcludeSemantics(child: _StatusMark(status)),
              if (lineBelow)
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xs),
                    child: _Connector(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Đường nối các giờ trên dòng thời gian.
class _Connector extends StatelessWidget {
  const _Connector();

  @override
  Widget build(BuildContext context) => const VerticalDivider(width: 2, thickness: 2);
}

/// Dấu trạng thái của một giờ uống: ✓ đã uống hết, đồng hồ cần uống (hổ phách khi quá giờ chưa đánh dấu), — đã xong có lần bỏ qua, vòng viền chưa tới giờ.
class _StatusMark extends StatelessWidget {
  const _StatusMark(this.status);

  final DoseSlotStatus status;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final (Color? fill, IconData? icon, Color? ink) = switch (status) {
      DoseSlotStatus.taken => (ds.brand.text, AppIcons.markDone, ds.brand.onColor),
      DoseSlotStatus.overdue => (ds.warning.container, AppIcons.markDue, ds.warning.onContainer),
      DoseSlotStatus.due => (ds.selected, AppIcons.markDue, ds.brand.text),
      DoseSlotStatus.settled => (ds.track, AppIcons.markSkipped, ds.textSecondary),
      DoseSlotStatus.upcoming => (null, null, null),
    };
    return Container(
      width: DoseTimeSlot._markSize,
      height: DoseTimeSlot._markSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: fill == null ? Border.all(color: ds.fieldBorder, width: 2) : null,
      ),
      child: icon == null ? null : Icon(icon, size: 14, color: ink),
    );
  }
}

/// Nhãn hổ phách "Chưa đánh dấu" của lần đã quá giờ, để người dùng để ý mà đánh dấu (chủ dự án yêu cầu 02/01/2027).
class UnmarkedTag extends StatelessWidget {
  const UnmarkedTag({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: StatusTag(AppLocalizations.of(context).doseNotMarked, tone: NoticeTone.warning),
  );
}
