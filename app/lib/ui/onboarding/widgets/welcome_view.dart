import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';

/// Màn Chào mừng: giới thiệu, ba cam kết, bắt đầu hoặc khôi phục từ bản sao lưu.
class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key, required this.onStart, this.onRestore, this.pendingDeleteCard});

  final VoidCallback onStart;

  /// null: máy không khôi phục được (chưa có kho khóa).
  final VoidCallback? onRestore;

  /// Thẻ chờ xóa bản trên Drive (sau khi rút đồng ý mà chưa xóa được).
  final Widget? pendingDeleteCard;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ww = context.wwColors;
    final pending = pendingDeleteCard;

    final commitments = [
      (icon: AppDuotone.consent, text: l10n.onbCommitReference),
      (icon: AppDuotone.device, text: l10n.onbCommitOnDevice),
      (icon: AppDuotone.offline, text: l10n.onbCommitOffline),
    ];

    return StepScaffold(
      ambientGlow: true,
      primaryLabel: l10n.onbStart,
      onPrimary: onStart,
      secondaryLabel: onRestore == null ? null : l10n.restoreDataAction,
      onSecondary: onRestore,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gutter(
            top: AppSpacing.md,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: 88,
                height: 72,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _WelcomeEmblemPainter(
                      dropColor: cs.primaryContainer,
                      leafColor: ww.foodSource,
                      accentColor: cs.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Gutter(
            top: AppSpacing.lg,
            child: Text(l10n.onbAppName, style: t.headlineMedium),
          ),
          Gutter(
            top: AppSpacing.sm,
            child: Text(l10n.onbTagline, style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
          ),
          Gutter(
            top: AppSpacing.lg,
            child: GroupCard(
              children: [
                for (final c in commitments)
                  ListRow(
                    leading: IconBadge(c.icon, tone: context.dsColors.brand),
                    title: c.text,
                  ),
              ],
            ),
          ),
          if (pending != null) Gutter(top: AppSpacing.lg, child: pending),
        ],
      ),
    );
  }
}

class _WelcomeEmblemPainter extends CustomPainter {
  final Color dropColor;
  final Color leafColor;
  final Color accentColor;

  const _WelcomeEmblemPainter({required this.dropColor, required this.leafColor, required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final badge = math.min(size.width * 0.72, size.height * 0.88);
    final h = badge;
    final w = badge;

    // Quầng hào quang vector nhẹ và vài điểm nhấn quanh biểu trưng chính.
    final haloCenter = Offset(size.width * 0.50, size.height * 0.50);
    canvas
      ..drawCircle(haloCenter, badge * 0.56, Paint()..color = dropColor.withValues(alpha: 0.42))
      ..drawCircle(
        haloCenter,
        badge * 0.62,
        Paint()
          ..color = accentColor.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      )
      ..drawCircle(
        Offset(size.width * 0.86, size.height * 0.22),
        3.2,
        Paint()..color = accentColor.withValues(alpha: 0.28),
      )
      ..drawCircle(
        Offset(size.width * 0.90, size.height * 0.72),
        2.4,
        Paint()..color = leafColor.withValues(alpha: 0.35),
      )
      ..drawCircle(Offset(size.width * 0.74, size.height * 0.12), 2.0, Paint()..color = dropColor);

    final bgPaint = Paint()..color = dropColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, (size.height - badge) / 2, w, h), const Radius.circular(18)),
      bgPaint,
    );

    canvas.save();
    canvas.translate(0, (size.height - badge) / 2);

    // Hình giọt mềm phía trái.
    final dropPath = Path()
      ..moveTo(w * 0.42, h * 0.20)
      ..cubicTo(w * 0.24, h * 0.44, w * 0.22, h * 0.62, w * 0.34, h * 0.74)
      ..cubicTo(w * 0.42, h * 0.82, w * 0.56, h * 0.80, w * 0.60, h * 0.68)
      ..cubicTo(w * 0.64, h * 0.54, w * 0.52, h * 0.34, w * 0.42, h * 0.20)
      ..close();
    canvas.drawPath(dropPath, Paint()..color = accentColor.withValues(alpha: 0.26));

    // Chiếc lá sage teal vươn lên bên phải.
    final leafPath = Path()
      ..moveTo(w * 0.44, h * 0.74)
      ..cubicTo(w * 0.42, h * 0.48, w * 0.56, h * 0.28, w * 0.78, h * 0.24)
      ..cubicTo(w * 0.76, h * 0.50, w * 0.66, h * 0.70, w * 0.44, h * 0.74)
      ..close();
    canvas.drawPath(leafPath, Paint()..color = leafColor);

    final veinPaint = Paint()
      ..color = dropColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.46, h * 0.70)
        ..quadraticBezierTo(w * 0.58, h * 0.50, w * 0.72, h * 0.32),
      veinPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WelcomeEmblemPainter oldDelegate) =>
      dropColor != oldDelegate.dropColor ||
      leafColor != oldDelegate.leafColor ||
      accentColor != oldDelegate.accentColor;
}
