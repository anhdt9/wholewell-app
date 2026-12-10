/// Biểu đồ nhỏ dùng chung và chú giải của chúng; màu theo [DsColors].
library;

import 'dart:math' as math;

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
    final bar = SizedBox(
      width: double.infinity,
      height: height + 2 * markerOverhang,
      child: CustomPaint(
        painter: _TwoSegmentPainter(
          foodAmount: foodAmount.isFinite ? math.max(0, foodAmount) : 0,
          supplementAmount: supplementAmount.isFinite ? math.max(0, supplementAmount) : 0,
          targetAmount: targetAmount.isFinite ? math.max(0, targetAmount) : 0,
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
      child: CustomPaint(
        painter: _TargetRangePainter(
          percent: safePct,
          minPercent: safeMin,
          maxPercent: safeMax,
          trackColor: cs.surfaceContainerHighest,
          bandColor: baseAccent.withValues(alpha: 0.24),
          bandTickColor: baseAccent.withValues(alpha: 0.7),
          dotColor: dotColor,
          dotHaloColor: cs.surface,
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
