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

    final commitments = [
      (icon: Symbols.verified_user, text: l10n.onbCommitReference),
      (icon: Symbols.smartphone, text: l10n.onbCommitOnDevice),
      (icon: Symbols.wifi_off, text: l10n.onbCommitOffline),
    ];

    return StepScaffold(
      primaryLabel: l10n.onbStart,
      onPrimary: onStart,
      secondaryLabel: onRestore == null ? null : l10n.restoreTitle,
      onSecondary: onRestore,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: 64,
            height: 64,
            child: CustomPaint(
              painter: _WelcomeEmblemPainter(
                dropColor: cs.primaryContainer,
                leafColor: ww.foodSource,
                accentColor: cs.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.onbAppName, style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.onbTagline, style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.lg),
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < commitments.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: ww.scheme.surfaceContainerHighest, shape: BoxShape.circle),
                        child: Icon(commitments[i].icon, size: 16, color: cs.primary),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(commitments[i].text, style: t.bodyMedium),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (pendingDeleteCard != null) ...[const SizedBox(height: AppSpacing.lg), pendingDeleteCard!],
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
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()..color = dropColor;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(18)), bgPaint);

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
  }

  @override
  bool shouldRepaint(covariant _WelcomeEmblemPainter oldDelegate) =>
      dropColor != oldDelegate.dropColor ||
      leafColor != oldDelegate.leafColor ||
      accentColor != oldDelegate.accentColor;
}
