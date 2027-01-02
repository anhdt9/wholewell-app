import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';

/// Vầng sắc nhẹ ở vùng đỉnh màn hình trên nền [DsColors.canvas] (thiết kế giao-dien-sinh-dong): giúp màn chính có
/// điểm nhấn dịu mắt mà vẫn giữ nền phẳng bên dưới và đủ độ tương phản chữ.
class AmbientTopGlow extends StatelessWidget {
  const AmbientTopGlow({
    super.key,
    required this.child,
    this.color,
    this.height = 260,
    this.opacity = 1,
    this.opacityListenable,
  });

  /// Độ mờ gốc của vầng ở tâm (trước [opacity]).
  static double baseAlpha(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.14;

  final Widget child;

  /// Màu của vầng sáng; mặc định lấy [DsColors.brand] `.color`.
  final Color? color;

  /// Chiều cao phần vầng phía dưới thanh trạng thái.
  final double height;

  /// Hệ số mờ tĩnh (0–1).
  final double opacity;

  /// Khi đặt, lắng nghe độ mờ trực tiếp (vd. theo vị trí cuộn) mà không dựng lại [child].
  final ValueListenable<double>? opacityListenable;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final glowColor = color ?? ds.brand.color;
    final base = baseAlpha(context);
    final glowHeight = MediaQuery.paddingOf(context).top + height;

    Widget buildLayer(double factor) {
      final clamped = factor.clamp(0.0, 1.0);
      final alpha = base * clamped;
      if (alpha <= 0 || glowColor.a <= 0) return const SizedBox.shrink();
      return RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.55, -1.0),
              radius: 1.85,
              colors: [
                glowColor.withValues(alpha: alpha),
                glowColor.withValues(alpha: alpha * 0.42),
                glowColor.withValues(alpha: 0),
              ],
              stops: const [0.0, 0.52, 1.0],
            ),
          ),
        ),
      );
    }

    final Widget layer = opacityListenable == null
        ? buildLayer(opacity)
        : ValueListenableBuilder<double>(
            valueListenable: opacityListenable!,
            builder: (context, value, _) => buildLayer(value * opacity),
          );

    return ColoredBox(
      color: ds.canvas,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: glowHeight,
            child: IgnorePointer(child: ExcludeSemantics(child: layer)),
          ),
          child,
        ],
      ),
    );
  }
}

/// Độ mờ vầng sắc đầu trang theo vị trí cuộn dọc `pixels`: đầy ở đầu trang, tan hết về 0 sau 120 dp.
double ambientScrollOpacity(double pixels) => (1 - pixels / 120).clamp(0.0, 1.0);

/// Khung [Scaffold] hỗ trợ đặt [AmbientTopGlow] phía sau cả [appBar] lẫn vùng đầu [body]. Khi [glowVisible] là false,
/// tắt vầng sáng trên nền [DsColors.canvas] phẳng mà vẫn giữ nguyên cây widget để không làm mất trạng thái cuộn. Đặt
/// [fadeOnScroll] thành true cho màn có một vùng cuộn dọc để tự mờ vầng sáng khi cuộn xuống mà không cần controller
/// riêng.
class AmbientScaffold extends StatelessWidget {
  const AmbientScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.extendBody = false,
    this.glowVisible = true,
    this.glowColor,
    this.glowHeight = 260,
    this.glowOpacity = 1,
    this.glowOpacityListenable,
    this.fadeOnScroll = false,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBody;
  final bool glowVisible;
  final Color? glowColor;
  final double glowHeight;
  final double glowOpacity;
  final ValueListenable<double>? glowOpacityListenable;
  final bool fadeOnScroll;

  @override
  Widget build(BuildContext context) {
    if (fadeOnScroll && glowOpacityListenable == null && glowVisible) {
      return _ScrollFadeAmbientScaffold(
        appBar: appBar,
        body: body,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        extendBody: extendBody,
        glowColor: glowColor,
        glowHeight: glowHeight,
        glowOpacity: glowOpacity,
      );
    }
    return AmbientTopGlow(
      color: glowColor,
      height: glowHeight,
      opacity: glowVisible ? glowOpacity : 0,
      opacityListenable: glowOpacityListenable,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: extendBody,
        appBar: appBar,
        body: body,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
      ),
    );
  }
}

class _ScrollFadeAmbientScaffold extends StatefulWidget {
  const _ScrollFadeAmbientScaffold({
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    required this.extendBody,
    this.glowColor,
    required this.glowHeight,
    required this.glowOpacity,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBody;
  final Color? glowColor;
  final double glowHeight;
  final double glowOpacity;

  @override
  State<_ScrollFadeAmbientScaffold> createState() => _ScrollFadeAmbientScaffoldState();
}

class _ScrollFadeAmbientScaffoldState extends State<_ScrollFadeAmbientScaffold> {
  final _opacity = ValueNotifier<double>(1);

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical && n is ScrollUpdateNotification) {
      _opacity.value = ambientScrollOpacity(n.metrics.pixels);
    }
    return false;
  }

  bool _onScrollMetrics(ScrollMetricsNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.maxScrollExtent <= n.metrics.minScrollExtent) {
      _opacity.value = 1;
    }
    return false;
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AmbientTopGlow(
      color: widget.glowColor,
      height: widget.glowHeight,
      opacity: widget.glowOpacity,
      opacityListenable: _opacity,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: widget.extendBody,
        appBar: widget.appBar,
        bottomNavigationBar: widget.bottomNavigationBar,
        floatingActionButton: widget.floatingActionButton,
        body: NotificationListener<ScrollMetricsNotification>(
          onNotification: _onScrollMetrics,
          child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.body),
        ),
      ),
    );
  }
}
