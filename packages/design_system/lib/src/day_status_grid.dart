import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'icons.dart';
import 'tokens.dart';

/// Trạng thái của một ngày trong [DayStatusGrid] (thiết kế dose-adherence): phân biệt bằng hình, màu chỉ phụ.
enum DayStatusKind {
  /// Đã làm (●, màu chính).
  done,

  /// Bỏ qua (✕).
  skipped,

  /// Chưa đánh dấu (○).
  open,

  /// Không đến hạn (·).
  notDue,
}

/// Một ô của [DayStatusGrid]: trạng thái, nhãn cho trình đọc màn hình (ngày và trạng thái), chạm (null: không chạm được).
class DayStatusCell {
  const DayStatusCell({required this.kind, required this.semanticsLabel, this.onTap});

  final DayStatusKind kind;
  final String semanticsLabel;
  final VoidCallback? onTap;
}

/// Hình của một trạng thái ngày (cũng dùng ở chú giải [DayStatusLegend]).
class DayStatusMark extends StatelessWidget {
  const DayStatusMark(this.kind, {super.key, this.tappable = false});

  final DayStatusKind kind;

  /// Ô chưa đánh dấu chạm được: viền dày hơn ô chỉ để xem. Cả hai màu hổ phách để dễ thấy chỗ quên.
  final bool tappable;

  /// Cỡ hình tròn đã làm, chưa đánh dấu.
  static const double size = 12;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final muted = ds.textSecondary;
    return SizedBox.square(
      dimension: AppSize.chevron,
      child: Center(
        child: switch (kind) {
          DayStatusKind.done => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: ds.brand.color, shape: BoxShape.circle),
          ),
          DayStatusKind.skipped => Icon(AppIcons.close, size: AppSize.chevron, color: muted),
          DayStatusKind.open => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ds.warning.container,
              border: Border.all(color: ds.warning.text, width: tappable ? 2 : 1.5),
            ),
          ),
          DayStatusKind.notDue => Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(color: muted, shape: BoxShape.circle),
          ),
        },
      ),
    );
  }
}

/// Lưới ngày theo cột thứ (thiết kế dose-adherence): hàng đầu là nhãn cột ([columnLabels], 7 nhãn), sau đó mỗi hàng 7
/// ô. [cells] xếp theo hàng, độ dài là bội của 7; null là ô trống (trước ngày đầu, sau ngày cuối). Ô chạm được có vùng
/// chạm cao [cellHeight] và là nút cho trình đọc màn hình.
class DayStatusGrid extends StatelessWidget {
  const DayStatusGrid({super.key, required this.columnLabels, required this.cells})
    : assert(columnLabels.length == 7, 'Cần đúng 7 nhãn cột'),
      assert(cells.length % 7 == 0, 'Số ô phải là bội của 7');

  final List<String> columnLabels;
  final List<DayStatusCell?> cells;

  /// Chiều cao một hàng ô (vùng chạm tối thiểu 32).
  static const double cellHeight = 32;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = context.dsColors.textSecondary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (final label in columnLabels)
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: t.labelSmall?.copyWith(color: muted),
                  ),
                ),
            ],
          ),
        ),
        for (var r = 0; r < cells.length; r += 7)
          Row(children: [for (var c = 0; c < 7; c++) Expanded(child: _cell(cells[r + c]))]),
      ],
    );
  }

  Widget _cell(DayStatusCell? cell) {
    if (cell == null) return const SizedBox(height: cellHeight);
    final mark = SizedBox(
      height: cellHeight,
      child: Center(
        child: ExcludeSemantics(child: DayStatusMark(cell.kind, tappable: cell.onTap != null)),
      ),
    );
    final tap = cell.onTap;
    return Semantics(
      label: cell.semanticsLabel,
      button: tap != null,
      container: true,
      child: tap == null ? mark : InkWell(onTap: tap, customBorder: const CircleBorder(), child: mark),
    );
  }
}

/// Chú giải của [DayStatusGrid]: mỗi trạng thái một hình kèm chữ ([labels] theo thứ tự [DayStatusKind.values]).
class DayStatusLegend extends StatelessWidget {
  const DayStatusLegend({super.key, required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        for (final (i, kind) in DayStatusKind.values.indexed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: DayStatusMark(kind)),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(labels[i], style: t.labelMedium?.copyWith(color: context.dsColors.textSecondary)),
              ),
            ],
          ),
      ],
    );
  }
}
