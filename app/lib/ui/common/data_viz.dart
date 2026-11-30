/// Các biểu đồ và thanh tiến độ trực quan dùng chung trong toàn app WholeWell.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../design_system/tokens.dart';

/// Vòng cung 240 độ hiển thị năng lượng nạp so với mục tiêu giữ cân.
/// Tự ẩn hoàn toàn khi bật `Ẩn số calo`.
class EnergyArcGauge extends StatelessWidget {
  final double consumedKcal;
  final double targetKcal;
  final double size;
  final double strokeWidth;
  final bool? hideCaloriesOverride;
  final Widget? centerChild;

  const EnergyArcGauge({
    super.key,
    required this.consumedKcal,
    required this.targetKcal,
    this.size = 148,
    this.strokeWidth = 10,
    this.hideCaloriesOverride,
    this.centerChild,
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
    final rawRatio = safeTarget <= 0 ? 0.0 : (safeConsumed / safeTarget).clamp(0.0, 1.0);

    final innerContent =
        centerChild ??
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${safeConsumed.round()}',
              style: tabularNumberStyle(
                t.headlineMedium?.copyWith(fontSize: 28, fontWeight: FontWeight.w600, height: 1.1, color: cs.onSurface),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              safeTarget > 0 ? '/ ${safeTarget.round()} kcal' : 'kcal',
              style: tabularNumberStyle(
                t.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: cs.onSurfaceVariant),
              ),
            ),
          ],
        );

    return Semantics(
      label: safeTarget > 0
          ? AppLocalizations.of(context).energyGaugeLabel(safeConsumed.round(), safeTarget.round())
          : AppLocalizations.of(context).energyGaugeLabelNoTarget(safeConsumed.round()),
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
                trackColor: ww.subtleSurface,
                activeColor: cs.primary,
              ),
              child: child,
            );
          },
          child: Padding(
            padding: EdgeInsets.all(strokeWidth + AppSpacing.md),
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: innerContent),
            ),
          ),
        ),
      ),
    );
  }
}

class _EnergyArcPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color activeColor;

  const _EnergyArcPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.activeColor,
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
  }

  @override
  bool shouldRepaint(covariant _EnergyArcPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        strokeWidth != oldDelegate.strokeWidth ||
        trackColor != oldDelegate.trackColor ||
        activeColor != oldDelegate.activeColor;
  }
}
