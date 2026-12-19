/// Các biểu đồ và thanh tiến độ trực quan dùng chung trong toàn app WholeWell.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../design_system/tokens.dart';

/// Vòng cung 240 độ hiển thị năng lượng nạp so với mục tiêu giữ cân.
/// Tự ẩn hoàn toàn khi bật `Ẩn số calo`. Vượt mục tiêu: phần vượt vẽ chồng bằng tông cảnh báo (tối đa thêm một
/// vòng) và có dòng "Hơn mục tiêu {x} kcal" dưới vòng (đặc tả today-warnings-and-energy, mục 3).
class EnergyArcGauge extends StatelessWidget {
  final double consumedKcal;
  final double targetKcal;
  final double size;
  final double strokeWidth;
  final bool? hideCaloriesOverride;
  final Widget? centerChild;

  /// Ghi mục tiêu "/ x kcal" trong vòng; false khi mục tiêu đã ghi cạnh vòng (rà soát UX 04/12/2026, mục 23).
  final bool showTarget;

  const EnergyArcGauge({
    super.key,
    required this.consumedKcal,
    required this.targetKcal,
    this.size = 148,
    this.strokeWidth = 8,
    this.hideCaloriesOverride,
    this.centerChild,
    this.showTarget = true,
  });

  @override
  Widget build(BuildContext context) {
    final hide = hideCaloriesOverride ?? false;
    if (hide) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final t = Theme.of(context).textTheme;

    final safeConsumed = consumedKcal.isFinite ? math.max(0.0, consumedKcal) : 0.0;
    final safeTarget = targetKcal.isFinite ? math.max(0.0, targetKcal) : 0.0;
    final rawRatio = safeTarget <= 0 ? 0.0 : (safeConsumed / safeTarget).clamp(0.0, 2.0);
    final overKcal = safeTarget > 0 ? (safeConsumed - safeTarget).round() : 0;
    final l10n = AppLocalizations.of(context);

    final innerContent =
        centerChild ??
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${safeConsumed.round()}', style: tabularNumberStyle(t.displaySmall)),
            Text(
              !showTarget
                  ? l10n.energyConsumedUnit
                  : safeTarget > 0
                  ? '/ ${safeTarget.round()} kcal'
                  : 'kcal',
              style: tabularNumberStyle(t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            ),
          ],
        );

    final gauge = Semantics(
      label: safeTarget <= 0
          ? l10n.energyGaugeLabelNoTarget(safeConsumed.round())
          : overKcal > 0
          ? l10n.energyGaugeLabelOver(safeConsumed.round(), safeTarget.round(), overKcal)
          : l10n.energyGaugeLabel(safeConsumed.round(), safeTarget.round()),
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: rawRatio),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          builder: (context, animatedRatio, child) {
            return CustomPaint(
              painter: _EnergyArcPainter(
                progress: animatedRatio,
                strokeWidth: strokeWidth,
                trackColor: ww.scheme.surfaceContainerHighest,
                activeColor: ww.energy.color,
                overColor: ww.warning,
              ),
              child: child,
            );
          },
          child: Padding(
            padding: EdgeInsets.all(strokeWidth + AppSpacing.sm),
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: innerContent),
            ),
          ),
        ),
      ),
    );
    if (overKcal <= 0) return gauge;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        gauge,
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.warning, size: 14, color: ww.onWarningContainer),
              const SizedBox(width: AppSpacing.xs),
              Text(
                l10n.energyOverTarget(overKcal),
                style: tabularNumberStyle(t.bodySmall?.copyWith(color: ww.onWarningContainer)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EnergyArcPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color activeColor;
  final Color overColor;

  const _EnergyArcPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.activeColor,
    required this.overColor,
  });

  // 150 độ (góc dưới trái) quét theo chiều kim đồng hồ 240 độ tới 30 độ (góc dưới phải).
  static const double _startAngle = 5 * math.pi / 6;
  static const double _sweepTotal = 4 * math.pi / 3;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= strokeWidth) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (side - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, _startAngle, _sweepTotal, false, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, _startAngle, _sweepTotal * clamped, false, activePaint);
    }
    final over = (progress - 1).clamp(0.0, 1.0);
    if (over > 0) {
      final overPaint = Paint()
        ..color = overColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, _startAngle, _sweepTotal * over, false, overPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EnergyArcPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        strokeWidth != oldDelegate.strokeWidth ||
        trackColor != oldDelegate.trackColor ||
        activeColor != oldDelegate.activeColor ||
        overColor != oldDelegate.overColor;
  }
}

/// Họa tiết phân biệt đoạn (không chỉ dùng màu): đặc, sọc chéo, chấm.
enum BarPattern { solid, stripes, dots }

/// Một đoạn của [MacroShareBar].
@immutable
class ShareSegment {
  const ShareSegment({required this.fraction, required this.color, required this.pattern});

  /// Phần của cả thanh (0–1).
  final double fraction;
  final Color color;
  final BarPattern pattern;

  // So theo giá trị: bên gọi tạo danh sách mới mỗi lần dựng, nên thanh chỉ vẽ lại khi số liệu đổi (rà soát P2-3).
  @override
  bool operator ==(Object other) =>
      other is ShareSegment && other.fraction == fraction && other.color == color && other.pattern == pattern;

  @override
  int get hashCode => Object.hash(fraction, color, pattern);
}

/// Thanh chồng các phần cộng lại 100% (vd. năng lượng từ đạm, béo, carb); mỗi đoạn có màu và họa tiết riêng.
class MacroShareBar extends StatelessWidget {
  const MacroShareBar({super.key, required this.segments, required this.semanticsLabel, this.height = 6});

  final List<ShareSegment> segments;
  final String semanticsLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ww = context.wwColors;
    return Semantics(
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: AppRadius.pillRadius,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: AnimatedNumericValues(
              values: [for (final s in segments) s.fraction.isFinite ? math.max(0, s.fraction) : 0],
              builder: (context, animated) => CustomPaint(
                painter: _ShareBarPainter(
                  segments: [
                    for (var i = 0; i < segments.length; i++)
                      ShareSegment(fraction: animated[i], color: segments[i].color, pattern: segments[i].pattern),
                  ],
                  trackColor: ww.scheme.surfaceContainerHighest,
                  inkColor: _patternInk(ww.scheme),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ô mẫu màu và họa tiết của một đoạn (chú thích dưới thanh).
class ShareSwatch extends StatelessWidget {
  const ShareSwatch({super.key, required this.color, required this.pattern, this.size = 12});

  final Color color;
  final BarPattern pattern;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ShareBarPainter(
          segments: [ShareSegment(fraction: 1, color: color, pattern: pattern)],
          trackColor: color,
          inkColor: _patternInk(Theme.of(context).colorScheme),
        ),
      ),
    ),
  );
}

/// Màu nét họa tiết (sọc, chấm) trên đoạn màu: màu bóng của bảng màu, độ mờ 35% (như số cũ `0x59000000`).
Color _patternInk(ColorScheme scheme) => scheme.shadow.withValues(alpha: 0x59 / 0xFF);

class _ShareBarPainter extends CustomPainter {
  const _ShareBarPainter({required this.segments, required this.trackColor, required this.inkColor});

  final List<ShareSegment> segments;
  final Color trackColor;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = trackColor);
    final total = segments.fold<double>(0, (s, e) => s + math.max(0, e.fraction));
    if (total <= 0) return;
    var x = 0.0;
    for (final seg in segments) {
      final w = size.width * math.max(0, seg.fraction) / total;
      if (w <= 0) continue;
      final rect = Rect.fromLTWH(x, 0, w, size.height);
      canvas.drawRect(rect, Paint()..color = seg.color);
      final ink = Paint()
        ..color = inkColor
        ..strokeWidth = 1.5;
      canvas
        ..save()
        ..clipRect(rect);
      switch (seg.pattern) {
        case BarPattern.solid:
          break;
        case BarPattern.stripes:
          for (var sx = rect.left - size.height; sx < rect.right; sx += 5) {
            canvas.drawLine(Offset(sx, size.height), Offset(sx + size.height, 0), ink);
          }
        case BarPattern.dots:
          for (var dy = 2.5; dy < size.height; dy += 4.5) {
            for (var dx = rect.left + 2.5; dx < rect.right; dx += 4.5) {
              canvas.drawCircle(Offset(dx, dy), 1, ink);
            }
          }
      }
      canvas.restore();
      x += w;
    }
  }

  @override
  bool shouldRepaint(covariant _ShareBarPainter old) =>
      !listEquals(old.segments, segments) || old.trackColor != trackColor || old.inkColor != inkColor;
}
