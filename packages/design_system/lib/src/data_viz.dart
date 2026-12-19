/// Biểu đồ nhỏ dùng chung và chú giải của chúng; màu theo [DsColors].
library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Dấu của một mục chú giải: chấm tròn (phần của thanh), gạch (vạch mức trên biểu đồ), cột (phần tô trong cột).
enum LegendMark { dot, dash, column }

/// Một mục chú giải dưới thanh, biểu đồ: dấu màu, cách 8, chữ 12/16 chữ phụ, chữ số đều. Nhiều mục xếp bằng [Legend].
class LegendItem extends StatelessWidget {
  const LegendItem({super.key, required this.color, required this.text, this.mark = LegendMark.dot});

  final Color color;
  final String text;
  final LegendMark mark;

  @override
  Widget build(BuildContext context) {
    final (double width, double height) = switch (mark) {
      LegendMark.dot => (8, 8),
      LegendMark.dash => (14, 2),
      LegendMark.column => (8, 12),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(mark == LegendMark.dot ? 4 : 1)),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            text,
            style: tabularNumberStyle(
              Theme.of(context).textTheme.bodySmall?.copyWith(color: context.dsColors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }
}

/// Các mục chú giải trên một hàng, cách 16; hết chỗ thì xuống hàng.
class Legend extends StatelessWidget {
  const Legend({super.key, required this.items});

  final List<LegendItem> items;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpacing.lg, runSpacing: AppSpacing.xs, children: items);
}

/// Nội suy danh sách số [values] khi cập nhật; giữ nguyên ở lần dựng đầu và nhảy tức thì khi hệ thống tắt hiệu ứng
/// động (`MediaQuery.disableAnimationsOf`). Dùng chung cho thanh tiến độ trong `design_system` và `app`.
class AnimatedNumericValues extends StatefulWidget {
  const AnimatedNumericValues({
    super.key,
    required this.values,
    required this.builder,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutCubic,
  });

  final List<double> values;
  final Duration duration;
  final Curve curve;
  final Widget Function(BuildContext context, List<double> values) builder;

  @override
  State<AnimatedNumericValues> createState() => _AnimatedNumericValuesState();
}

class _AnimatedNumericValuesState extends State<AnimatedNumericValues> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);
  late List<double> _from = List<double>.of(widget.values);
  late List<double> _to = List<double>.of(widget.values);

  @override
  void initState() {
    super.initState();
    _controller.value = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((MediaQuery.maybeDisableAnimationsOf(context) ?? false) && _controller.isAnimating) {
      _from = List<double>.of(_to);
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(AnimatedNumericValues oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) _controller.duration = widget.duration;
    if (listEquals(_to, widget.values)) return;
    final current = _current();
    _from = [for (var i = 0; i < widget.values.length; i++) i < current.length ? current[i] : 0.0];
    _to = List<double>.of(widget.values);
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disabled || widget.duration <= Duration.zero) {
      _from = List<double>.of(_to);
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  List<double> _current() {
    if (!_controller.isAnimating) return _to;
    final t = widget.curve.transform(_controller.value);
    return [for (var i = 0; i < _to.length; i++) lerpDouble(_from[i], _to[i], t) ?? _to[i]];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _controller, builder: (context, _) => widget.builder(context, _current()));
}

/// Thanh tiến độ hai đoạn (Thực phẩm vs Bổ sung) vẽ bằng [CustomPainter]. Hai đoạn liền nhau, chỉ đổi màu; khi tổng
/// vượt [targetAmount], vạch mốc 100% nhô lên và xuống [markerOverhang] để không lẫn với chỗ đổi màu (đặc tả
/// ui-fixes-batch-1, mục 2).
class TwoSegmentProgressBar extends StatelessWidget {
  final double foodAmount;
  final double supplementAmount;
  final double targetAmount;
  final bool overLimit;
  final double height;
  final String? semanticsLabel;

  /// Phần vạch mốc nhô ra ngoài thanh, mỗi bên; widget cao [height] + 2 × [markerOverhang].
  static const double markerOverhang = 3;

  const TwoSegmentProgressBar({
    super.key,
    required this.foodAmount,
    required this.supplementAmount,
    required this.targetAmount,
    this.overLimit = false,
    this.height = 8,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ds = context.dsColors;
    final safeFood = foodAmount.isFinite ? math.max(0.0, foodAmount) : 0.0;
    final safeSupp = supplementAmount.isFinite ? math.max(0.0, supplementAmount) : 0.0;
    final safeTarget = targetAmount.isFinite ? math.max(0.0, targetAmount) : 0.0;
    final bar = SizedBox(
      width: double.infinity,
      height: height + 2 * markerOverhang,
      child: AnimatedNumericValues(
        values: [safeFood, safeSupp],
        builder: (context, values) => CustomPaint(
          painter: _TwoSegmentPainter(
            foodAmount: values[0],
            supplementAmount: values[1],
            targetAmount: safeTarget,
            overLimit: overLimit,
            trackColor: cs.surfaceContainerHighest,
            foodColor: ds.brand.color,
            supplementColor: ds.series2.color,
            // Vạch mốc: màu chữ trên nền, viền màu nền để tách khỏi đoạn tô ở cả sáng và tối.
            markerColor: cs.onSurface,
            markerOutlineColor: cs.surface,
            overLimitBorderColor: cs.error,
            outlineColor: cs.outlineVariant,
          ),
        ),
      ),
    );
    if (semanticsLabel == null) return bar;
    return Semantics(label: semanticsLabel, child: bar);
  }
}

class _TwoSegmentPainter extends CustomPainter {
  final double foodAmount;
  final double supplementAmount;
  final double targetAmount;
  final bool overLimit;
  final Color trackColor;
  final Color foodColor;
  final Color supplementColor;
  final Color markerColor;

  /// Viền mảnh quanh vạch mốc (chế độ sáng: vạch trắng nhô ra trên nền thẻ trắng vẫn thấy).
  final Color? markerOutlineColor;
  final Color overLimitBorderColor;
  final Color outlineColor;

  const _TwoSegmentPainter({
    required this.foodAmount,
    required this.supplementAmount,
    required this.targetAmount,
    required this.overLimit,
    required this.trackColor,
    required this.foodColor,
    required this.supplementColor,
    required this.markerColor,
    required this.markerOutlineColor,
    required this.overLimitBorderColor,
    required this.outlineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const overhang = TwoSegmentProgressBar.markerOverhang;
    final barHeight = size.height - 2 * overhang;
    if (size.width <= 0 || barHeight <= 0) return;

    final radius = Radius.circular(barHeight / 2);
    final trackRect = Rect.fromLTWH(0, overhang, size.width, barHeight);
    final trackRRect = RRect.fromRectAndRadius(trackRect, radius);

    canvas.drawRRect(trackRRect, Paint()..color = trackColor);

    final total = foodAmount + supplementAmount;
    final scaleMax = targetAmount > 0 ? math.max(targetAmount, total) : total;

    if (total > 0 && scaleMax > 0) {
      final filledW = (size.width * (total / scaleMax)).clamp(0.0, size.width);
      final foodW = filledW * (foodAmount / total);
      final suppW = filledW - foodW;

      canvas.save();
      canvas.clipRRect(trackRRect);

      if (foodW > 0) {
        canvas.drawRect(Rect.fromLTWH(0, overhang, foodW, barHeight), Paint()..color = foodColor);
      }
      if (suppW > 0) {
        canvas.drawRect(Rect.fromLTWH(foodW, overhang, suppW, barHeight), Paint()..color = supplementColor);
      }

      canvas.restore();
    }

    // Tổng vượt mức khuyến nghị/tham chiếu (> 0): vạch 2 px tại mốc 100%, cao hết widget (nhô ra ngoài thanh).
    if (targetAmount > 0 && total > targetAmount) {
      final targetX = (size.width * (targetAmount / scaleMax)).clamp(2.0, size.width - 2.0);
      final marker = RRect.fromRectAndRadius(Rect.fromLTWH(targetX - 1, 0, 2, size.height), const Radius.circular(1));
      canvas.drawRRect(marker, Paint()..color = markerColor);
      final outline = markerOutlineColor;
      if (outline != null) {
        canvas.drawRRect(
          marker.inflate(0.5),
          Paint()
            ..color = outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }

    if (overLimit) {
      final borderPaint = Paint()
        ..color = overLimitBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRRect(trackRRect.deflate(0.75), borderPaint);
    } else if (total == 0) {
      final subtleStroke = Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5;
      canvas.drawRRect(trackRRect.deflate(0.25), subtleStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _TwoSegmentPainter oldDelegate) {
    return foodAmount != oldDelegate.foodAmount ||
        supplementAmount != oldDelegate.supplementAmount ||
        targetAmount != oldDelegate.targetAmount ||
        overLimit != oldDelegate.overLimit ||
        trackColor != oldDelegate.trackColor ||
        foodColor != oldDelegate.foodColor ||
        supplementColor != oldDelegate.supplementColor ||
        markerColor != oldDelegate.markerColor ||
        overLimitBorderColor != oldDelegate.overLimitBorderColor ||
        markerOutlineColor != oldDelegate.markerOutlineColor ||
        outlineColor != oldDelegate.outlineColor;
  }
}

/// Thanh hiển thị tỷ lệ % đa lượng kèm vùng khoảng khuyến nghị (`minPercent`–`maxPercent`)
/// và chấm đánh dấu vị trí hiện tại.
class TargetRangeBar extends StatelessWidget {
  final double percent;
  final double minPercent;
  final double maxPercent;
  final Color? activeColor;
  final double height;
  final String? semanticsLabel;

  const TargetRangeBar({
    super.key,
    required this.percent,
    required this.minPercent,
    required this.maxPercent,
    this.activeColor,
    this.height = 16,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ds = context.dsColors;
    final safePct = percent.isFinite ? percent.clamp(0.0, 100.0) : 0.0;
    final safeMin = minPercent.isFinite ? minPercent.clamp(0.0, 100.0) : 0.0;
    final safeMax = maxPercent.isFinite ? math.max(safeMin, maxPercent.clamp(0.0, 100.0)) : safeMin;
    final inRange = safePct >= safeMin && safePct <= safeMax;

    final baseAccent = activeColor ?? ds.positive.color;
    final dotColor = inRange ? baseAccent : (safePct > safeMax ? ds.warning.text : cs.onSurfaceVariant);

    final bar = SizedBox(
      width: double.infinity,
      height: height,
      child: AnimatedNumericValues(
        values: [safePct, safeMin, safeMax],
        builder: (context, values) => CustomPaint(
          painter: _TargetRangePainter(
            percent: values[0],
            minPercent: values[1],
            maxPercent: values[2],
            trackColor: cs.surfaceContainerHighest,
            bandColor: baseAccent.withValues(alpha: 0.24),
            bandTickColor: baseAccent.withValues(alpha: 0.7),
            dotColor: dotColor,
            dotHaloColor: cs.surface,
          ),
        ),
      ),
    );

    final label =
        semanticsLabel ?? '${safePct.round()}%, khoảng khuyến nghị ${safeMin.round()} đến ${safeMax.round()}%';
    return Semantics(label: label, child: bar);
  }
}

class _TargetRangePainter extends CustomPainter {
  final double percent;
  final double minPercent;
  final double maxPercent;
  final Color trackColor;
  final Color bandColor;
  final Color bandTickColor;
  final Color dotColor;
  final Color dotHaloColor;

  const _TargetRangePainter({
    required this.percent,
    required this.minPercent,
    required this.maxPercent,
    required this.trackColor,
    required this.bandColor,
    required this.bandTickColor,
    required this.dotColor,
    required this.dotHaloColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const trackHeight = 6.0;
    final cy = size.height / 2;
    final trackTop = cy - trackHeight / 2;
    final trackRect = Rect.fromLTWH(0, trackTop, size.width, trackHeight);
    final trackRRect = RRect.fromRectAndRadius(trackRect, const Radius.circular(trackHeight / 2));

    canvas.drawRRect(trackRRect, Paint()..color = trackColor);

    final dotRadius = math.min(5.0, size.height / 2 - 1);
    final usableWidth = math.max(1.0, size.width - dotRadius * 2);

    double xFor(double pct) => dotRadius + usableWidth * (pct.clamp(0.0, 100.0) / 100.0);

    final minX = xFor(minPercent);
    final maxX = xFor(maxPercent);

    if (maxX > minX) {
      final bandRect = Rect.fromLTRB(minX, trackTop - 1, maxX, trackTop + trackHeight + 1);
      canvas.drawRRect(RRect.fromRectAndRadius(bandRect, const Radius.circular(3)), Paint()..color = bandColor);
      final tickPaint = Paint()
        ..color = bandTickColor
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(minX, trackTop - 2), Offset(minX, trackTop + trackHeight + 2), tickPaint);
      canvas.drawLine(Offset(maxX, trackTop - 2), Offset(maxX, trackTop + trackHeight + 2), tickPaint);
    }

    final dotX = xFor(percent);
    canvas.drawCircle(Offset(dotX, cy), dotRadius + 1.5, Paint()..color = dotHaloColor);
    canvas.drawCircle(Offset(dotX, cy), dotRadius, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(covariant _TargetRangePainter oldDelegate) {
    return percent != oldDelegate.percent ||
        minPercent != oldDelegate.minPercent ||
        maxPercent != oldDelegate.maxPercent ||
        trackColor != oldDelegate.trackColor ||
        bandColor != oldDelegate.bandColor ||
        bandTickColor != oldDelegate.bandTickColor ||
        dotColor != oldDelegate.dotColor ||
        dotHaloColor != oldDelegate.dotHaloColor;
  }
}

/// Một cột của [DailyBarChart]. [primary] null: ngày không ghi, không vẽ cột (khác ngày có ghi mà bằng 0).
class DailyBar {
  const DailyBar({required this.primary, this.secondary = 0, this.flagged = false, required this.semanticsLabel});

  /// Phần dưới của cột (vd. thực phẩm); null khi ngày không ghi.
  final double? primary;

  /// Phần trên của cột (vd. bổ sung).
  final double secondary;

  /// Có dấu cảnh báo ở đỉnh cột (vd. ngày vượt giới hạn); không chỉ dựa vào màu.
  final bool flagged;

  /// Chữ trình đọc màn hình đọc cho cột này.
  final String semanticsLabel;

  bool get present => primary != null;
  double get total => (primary ?? 0) + secondary;
}

/// Biểu đồ cột theo ngày (đặc tả nutrient-history-30d): mỗi cột hai phần ([DailyBar.primary] màu thương hiệu,
/// [DailyBar.secondary] màu chuỗi thứ hai; [singleSeries] thì một màu), vạch mức [targetValue] (liền) và [limitValue]
/// (gạch đứt, màu nguy hiểm). Thang đo theo mức lớn nhất trong hai vạch, nhiều nhất gấp 3 lần mức đó: cột cao hơn bị cắt
/// ở đỉnh và có vạch ngắt. Chạm một cột (cả chiều cao, chạm lệch thì chọn cột gần nhất) gọi [onSelected]; cột đang chọn
/// có viền. Nhãn trục dưới chỉ ở các vị trí trong [axisLabels].
class DailyBarChart extends StatelessWidget {
  const DailyBarChart({
    super.key,
    required this.bars,
    this.targetValue,
    this.limitValue,
    this.selectedIndex,
    this.onSelected,
    this.axisLabels = const {},
    this.height = defaultHeight,
    this.singleSeries = false,
    this.semanticsSummary,
  });

  /// Chiều cao mặc định của vùng vẽ.
  static const double defaultHeight = 160;

  final List<DailyBar> bars;
  final double? targetValue;
  final double? limitValue;
  final int? selectedIndex;
  final ValueChanged<int>? onSelected;
  final Map<int, String> axisLabels;
  final double height;
  final bool singleSeries;

  /// Tóm tắt dạng chữ cho trình đọc màn hình (đọc trước các cột).
  final String? semanticsSummary;

  /// Đỉnh thang đo của [bars] với hai vạch mức.
  static double scaleMaxOf(List<DailyBar> bars, double? target, double? limit) {
    final maxTotal = bars.fold<double>(0, (m, b) => math.max(m, b.total));
    final ref = math.max(target ?? 0, limit ?? 0);
    if (ref <= 0) return maxTotal <= 0 ? 1 : maxTotal * 1.1;
    return math.max(ref * 1.25, math.min(maxTotal * 1.05, ref * 3));
  }

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final scaleMax = scaleMaxOf(bars, targetValue, limitValue);
    final chart = SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _DailyBarPainter(
                bars: bars,
                scaleMax: scaleMax,
                targetValue: targetValue,
                limitValue: limitValue,
                selectedIndex: selectedIndex,
                primaryColor: ds.brand.color,
                secondaryColor: singleSeries ? ds.brand.color : ds.series2.color,
                gridColor: ds.borderSubtle,
                targetColor: ds.textSecondary,
                limitColor: ds.danger.color,
                flagColor: ds.danger.color,
                flagOnColor: ds.danger.onColor,
                selectedColor: ds.textPrimary,
                breakColor: ds.card,
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (var i = 0; i < bars.length; i++)
                  Expanded(
                    child: Semantics(
                      button: onSelected != null,
                      selected: selectedIndex == i,
                      label: bars[i].semanticsLabel,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onSelected == null ? null : () => onSelected!(i),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final style = tabularNumberStyle(Theme.of(context).textTheme.labelSmall?.copyWith(color: ds.textSecondary));
    final n = bars.length;
    final axis = ExcludeSemantics(
      child: Stack(
        children: [
          for (final MapEntry(key: i, value: text) in axisLabels.entries)
            if (i >= 0 && i < n)
              Align(
                alignment: Alignment(n <= 1 ? 0 : -1 + 2 * i / (n - 1), 0),
                child: Text(text, style: style, softWrap: false),
              ),
        ],
      ),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chart,
        if (axisLabels.isNotEmpty) ...[const SizedBox(height: AppSpacing.xs), axis],
      ],
    );
    if (semanticsSummary == null) return body;
    return Semantics(container: true, label: semanticsSummary, child: body);
  }
}

class _DailyBarPainter extends CustomPainter {
  const _DailyBarPainter({
    required this.bars,
    required this.scaleMax,
    required this.targetValue,
    required this.limitValue,
    required this.selectedIndex,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gridColor,
    required this.targetColor,
    required this.limitColor,
    required this.flagColor,
    required this.flagOnColor,
    required this.selectedColor,
    required this.breakColor,
  });

  final List<DailyBar> bars;
  final double scaleMax;
  final double? targetValue;
  final double? limitValue;
  final int? selectedIndex;
  final Color primaryColor;
  final Color secondaryColor;
  final Color gridColor;
  final Color targetColor;
  final Color limitColor;
  final Color flagColor;
  final Color flagOnColor;
  final Color selectedColor;
  final Color breakColor;

  /// Chỗ trên đỉnh cho dấu cảnh báo.
  static const double _flagRoom = 14;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty || size.width <= 0 || size.height <= _flagRoom) return;
    final base = size.height;
    final plotH = size.height - _flagRoom;
    double yOf(double v) => base - plotH * (v / scaleMax).clamp(0.0, 1.0);

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, base - 0.5), Offset(size.width, base - 0.5), grid);

    final slotW = size.width / bars.length;
    final barW = math.max(2.0, math.min(20.0, slotW * 0.64));
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final cx = slotW * i + slotW / 2;
      final left = cx - barW / 2;
      if (b.present) {
        final total = b.total;
        final clipped = total > scaleMax;
        final pTop = total <= 0 ? base - 2 : yOf(b.primary!);
        canvas.drawRect(
          Rect.fromLTRB(left, total <= 0 ? base - 2 : pTop, left + barW, base),
          Paint()..color = primaryColor,
        );
        if (b.secondary > 0) {
          final sTop = yOf(total);
          canvas.drawRect(Rect.fromLTRB(left, sTop, left + barW, pTop), Paint()..color = secondaryColor);
        }
        final top = total <= 0 ? base - 2 : yOf(total);
        if (clipped) {
          // Vạch ngắt: cột vượt thang đo.
          final y = top + 6;
          canvas.drawLine(
            Offset(left - 1, y + 2),
            Offset(left + barW + 1, y - 2),
            Paint()
              ..color = breakColor
              ..strokeWidth = 2.5,
          );
        }
        if (b.flagged) _drawFlag(canvas, Offset(cx, top - 2));
        if (selectedIndex == i) {
          canvas.drawRect(
            Rect.fromLTRB(left - 2, top - 2, left + barW + 2, base),
            Paint()
              ..color = selectedColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      } else if (selectedIndex == i) {
        canvas.drawRect(
          Rect.fromLTRB(left - 2, base - 6, left + barW + 2, base),
          Paint()
            ..color = selectedColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }

    final target = targetValue;
    if (target != null && target > 0) {
      canvas.drawLine(
        Offset(0, yOf(target)),
        Offset(size.width, yOf(target)),
        Paint()
          ..color = targetColor
          ..strokeWidth = 1.5,
      );
    }
    final limit = limitValue;
    if (limit != null && limit > 0) {
      final y = yOf(limit);
      final p = Paint()
        ..color = limitColor
        ..strokeWidth = 1.5;
      for (var x = 0.0; x < size.width; x += 9) {
        canvas.drawLine(Offset(x, y), Offset(math.min(size.width, x + 5), y), p);
      }
    }
  }

  /// Tam giác cảnh báo nhỏ có dấu chấm than, đáy ở [bottom].
  void _drawFlag(Canvas canvas, Offset bottom) {
    const w = 10.0;
    const h = 9.0;
    final path = Path()
      ..moveTo(bottom.dx, bottom.dy - h)
      ..lineTo(bottom.dx + w / 2, bottom.dy)
      ..lineTo(bottom.dx - w / 2, bottom.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = flagColor);
    final mark = Paint()
      ..color = flagOnColor
      ..strokeWidth = 1.2;
    canvas
      ..drawLine(Offset(bottom.dx, bottom.dy - h + 3), Offset(bottom.dx, bottom.dy - 3.2), mark)
      ..drawCircle(Offset(bottom.dx, bottom.dy - 1.6), 0.7, mark);
  }

  @override
  bool shouldRepaint(covariant _DailyBarPainter old) =>
      !identical(bars, old.bars) ||
      scaleMax != old.scaleMax ||
      targetValue != old.targetValue ||
      limitValue != old.limitValue ||
      selectedIndex != old.selectedIndex ||
      primaryColor != old.primaryColor ||
      secondaryColor != old.secondaryColor ||
      gridColor != old.gridColor ||
      targetColor != old.targetColor ||
      limitColor != old.limitColor ||
      flagColor != old.flagColor ||
      selectedColor != old.selectedColor ||
      breakColor != old.breakColor;
}

/// Thanh tiến độ có hai vạch mức (đặc tả activity-weekly): phần đã đạt tô màu thương hiệu từ 0 tới [value], hai vạch ở
/// [low] và [high]. Thang đo tới [high] × [scaleFactor]; vượt thang thì thanh đầy. Không đổi màu theo kết quả (dưới
/// mức hay quá mức đều cùng màu). [labels] là nhãn dưới thanh (đầu thanh, vạch dưới, vạch trên); chữ to không đủ chỗ
/// thì không hiện nhãn, nên số phải có trong [semanticsLabel] và chữ quanh thanh.
class RangeProgressBar extends StatelessWidget {
  const RangeProgressBar({
    super.key,
    required this.value,
    required this.low,
    required this.high,
    required this.semanticsLabel,
    this.labels,
    this.height = 8,
  });

  final double value;
  final double low;
  final double high;
  final String semanticsLabel;
  final (String, String, String)? labels;
  final double height;

  /// Thang đo bằng mức trên nhân hệ số này.
  static const scaleFactor = 1.2;

  /// Vị trí (0–1) của [v] trên thang của mức trên [high].
  static double fractionOf(double v, double high) {
    if (!v.isFinite || !high.isFinite || high <= 0) return 0;
    return (v / (high * scaleFactor)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ds = context.dsColors;
    final lowF = fractionOf(low, high);
    final highF = fractionOf(high, high);
    final bar = SizedBox(
      width: double.infinity,
      height: height + 2 * _overhang,
      child: AnimatedNumericValues(
        values: [fractionOf(value, high)],
        builder: (context, values) => CustomPaint(
          painter: _RangeProgressPainter(
            fraction: values[0],
            lowMark: lowF,
            highMark: highF,
            barHeight: height,
            trackColor: cs.surfaceContainerHighest,
            fillColor: ds.brand.color,
            markColor: cs.onSurface,
            markOutlineColor: cs.surface,
          ),
        ),
      ),
    );
    final labels = this.labels;
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: labels == null
          ? bar
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bar,
                _RangeLabels(texts: [labels.$1, labels.$2, labels.$3], fractions: [0, lowF, highF]),
              ],
            ),
    );
  }

  static const _overhang = 3.0;
}

/// Nhãn số dưới thanh: nhãn đầu canh trái, các nhãn khác canh giữa vạch; chồng nhau hay tràn thì không vẽ nhãn nào.
class _RangeLabels extends StatelessWidget {
  const _RangeLabels({required this.texts, required this.fractions});

  final List<String> texts;
  final List<double> fractions;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final style = tabularNumberStyle(Theme.of(context).textTheme.labelSmall?.copyWith(color: ds.textSecondary));
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final sizes = [
          for (final t in texts)
            (TextPainter(
              text: TextSpan(text: t, style: style),
              textDirection: direction,
              textScaler: scaler,
              maxLines: 1,
            )..layout()).size,
        ];
        final lefts = <double>[];
        for (var i = 0; i < texts.length; i++) {
          final x = i == 0 ? 0.0 : width * fractions[i] - sizes[i].width / 2;
          lefts.add(x);
        }
        var fits = true;
        for (var i = 0; i < texts.length; i++) {
          final right = lefts[i] + sizes[i].width;
          if (lefts[i] < 0 || right > width) fits = false;
          if (i > 0 && lefts[i] < lefts[i - 1] + sizes[i - 1].width + AppSpacing.xs) fits = false;
        }
        if (!fits) return const SizedBox.shrink();
        final height = sizes.fold<double>(0, (h, s) => math.max(h, s.height));
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              for (var i = 0; i < texts.length; i++)
                PositionedDirectional(
                  start: lefts[i],
                  top: 0,
                  child: Text(texts[i], style: style, maxLines: 1),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RangeProgressPainter extends CustomPainter {
  const _RangeProgressPainter({
    required this.fraction,
    required this.lowMark,
    required this.highMark,
    required this.barHeight,
    required this.trackColor,
    required this.fillColor,
    required this.markColor,
    required this.markOutlineColor,
  });

  final double fraction;
  final double lowMark;
  final double highMark;
  final double barHeight;
  final Color trackColor;
  final Color fillColor;
  final Color markColor;
  final Color markOutlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final top = (size.height - barHeight) / 2;
    final track = Rect.fromLTWH(0, top, size.width, barHeight);
    final radius = Radius.circular(barHeight / 2);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(track, radius))
      ..drawRect(track, Paint()..color = trackColor);
    if (fraction > 0) {
      canvas.drawRect(Rect.fromLTWH(0, top, size.width * fraction, barHeight), Paint()..color = fillColor);
    }
    canvas.restore();
    for (final m in [lowMark, highMark]) {
      final x = (size.width * m).clamp(1.0, size.width - 1);
      canvas
        ..drawLine(
          Offset(x, 0),
          Offset(x, size.height),
          Paint()
            ..color = markOutlineColor
            ..strokeWidth = 4,
        )
        ..drawLine(
          Offset(x, 0),
          Offset(x, size.height),
          Paint()
            ..color = markColor
            ..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _RangeProgressPainter old) =>
      fraction != old.fraction ||
      lowMark != old.lowMark ||
      highMark != old.highMark ||
      barHeight != old.barHeight ||
      trackColor != old.trackColor ||
      fillColor != old.fillColor ||
      markColor != old.markColor ||
      markOutlineColor != old.markOutlineColor;
}
