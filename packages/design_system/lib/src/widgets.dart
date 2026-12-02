/// Widget dùng chung không phụ thuộc trạng thái app (chuyển nguyên văn từ app, PR 3b).
library;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Khung thẻ viền chuẩn (dùng chung thay vì copy-paste `BoxDecoration` bo góc 12).
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.margin,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ww = context.dsColors;
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? ww.cardSurface,
        borderRadius: AppRadius.cardRadius,
        border: Border.all(color: borderColor ?? cs.outlineVariant),
      ),
      child: child,
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    this.icon = LucideIcons.inbox,
    this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: cs.onSurfaceVariant.withValues(alpha: 0.72)),
            const SizedBox(height: AppSpacing.md),
            if (title != null) ...[
              Text(title!, style: t.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              message,
              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const ErrorState({super.key, this.title, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.triangleAlert, size: 44, color: cs.error),
            const SizedBox(height: AppSpacing.md),
            if (title != null) ...[
              Text(title!, style: t.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              message,
              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel ?? 'Thử lại')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Khung xám nhấp nháy nhẹ dùng khi chờ tải danh sách chậm (DSLD / Google Drive).
class LoadingSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadiusGeometry borderRadius;

  const LoadingSkeletonBox({super.key, this.width, required this.height, this.borderRadius = AppRadius.controlRadius});

  @override
  State<LoadingSkeletonBox> createState() => _LoadingSkeletonBoxState();
}

class _LoadingSkeletonBoxState extends State<LoadingSkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations && _animating) {
      _controller.stop();
      _animating = false;
    } else if (!disableAnimations && !_animating) {
      _animating = true;
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ww = context.dsColors;
    // Lớp vẽ riêng: mỗi nhịp đổi màu chỉ vẽ lại ô này, không vẽ lại màn xung quanh.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final color = Color.lerp(ww.subtleSurface, ww.outlineSubtle, _controller.value)!;
          return Container(
            width: widget.width ?? double.infinity,
            height: widget.height,
            decoration: BoxDecoration(color: color, borderRadius: widget.borderRadius),
          );
        },
      ),
    );
  }
}
