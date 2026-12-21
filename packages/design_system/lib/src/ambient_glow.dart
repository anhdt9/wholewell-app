import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';

/// Vầng sắc nhẹ ở vùng đỉnh màn hình trên nền [DsColors.canvas] (thiết kế giao-dien-sinh-dong): giúp màn chính có
/// điểm nhấn dịu mắt mà vẫn giữ nền phẳng bên dưới và đủ độ tương phản chữ. [fill]: phủ cả màn, đậm ở đỉnh, nhạt dần
/// xuống đáy nhưng không về hẳn nền phẳng (tab Hôm nay, Bổ sung; chủ dự án 21/12/2026).
class AmbientTopGlow extends StatelessWidget {
  const AmbientTopGlow({
    super.key,
    required this.child,
    this.color,
    this.height = 260,
    this.opacity = 1,
    this.opacityListenable,
    this.fill = false,
    this.intensity = 1,
  });

  /// Độ mờ gốc của vầng ở tâm (trước [intensity] và [opacity]).
  static double baseAlpha(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.14;

  /// Độ mờ tối đa ở tâm vầng màu [color]: chữ tiêu đề nhóm ([DsColors.sectionTitle]) và chữ phụ
  /// ([DsColors.textSecondary]) đè trên vầng vẫn đạt tương phản 4,5:1 (chừa 0,1).
  static double maxAlpha(BuildContext context, Color color) {
    final ds = context.dsColors;
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
    }

    var alpha = 1.0;
    while (alpha > 0) {
      final bg = Color.alphaBlend(color.withValues(alpha: alpha), ds.canvas);
      if (contrast(ds.sectionTitle, bg) >= 4.6 && contrast(ds.textSecondary, bg) >= 4.6) return alpha;
      alpha -= 0.01;
    }
    return 0;
  }

  /// Độ mờ ở tâm vầng màu [color] với [intensity], [opacity].
  static double peakAlpha(BuildContext context, Color color, {double intensity = 1, double opacity = 1}) =>
      (baseAlpha(context) * intensity).clamp(0.0, maxAlpha(context, color)) * opacity.clamp(0.0, 1.0);

  /// Màu đặc của nền ở đỉnh màn khi có vầng [color] (đã tính [intensity] và độ mờ [opacity]): nền của thanh trên lúc
  /// nội dung cuộn dưới nó, để thanh liền màu với vầng phía sau mà chữ cuộn qua không lộ.
  static Color topTint(BuildContext context, Color color, {double intensity = 1, double opacity = 1}) =>
      Color.alphaBlend(
        color.withValues(
          alpha: peakAlpha(context, color, intensity: intensity, opacity: opacity) * 0.8,
        ),
        context.dsColors.canvas,
      );

  /// Phủ cả màn thay vì chỉ vùng đỉnh cao [height].
  final bool fill;

  /// Hệ số nhân độ đậm (1: như mặc định; 2: gấp đôi).
  final double intensity;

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
    // Mặc định (1 lần) giữ như cũ; đậm hơn thì chặn theo tương phản chữ.
    final base = intensity == 1 ? baseAlpha(context) : peakAlpha(context, glowColor, intensity: intensity);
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
              // Phủ cả màn: ngoài bán kính giữ màu cuối (một phần tư độ đậm), đáy màn vẫn có sắc.
              colors: [
                glowColor.withValues(alpha: alpha),
                glowColor.withValues(alpha: alpha * (fill ? 0.55 : 0.42)),
                glowColor.withValues(alpha: fill ? alpha * 0.25 : 0),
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
            bottom: fill ? 0 : null,
            height: fill ? null : glowHeight,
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
    this.glowFill = false,
    this.glowIntensity = 1,
  });

  /// Xem [AmbientTopGlow.fill].
  final bool glowFill;

  /// Xem [AmbientTopGlow.intensity].
  final double glowIntensity;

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
      fill: glowFill,
      intensity: glowIntensity,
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
