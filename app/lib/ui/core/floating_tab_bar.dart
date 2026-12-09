/// Thanh tab nổi dạng viên thuốc và nút tròn bên phải của màn chính (thiết kế floating-nav, duyệt 09/12/2026).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design_system/tokens.dart';

/// Một mục của [FloatingTabBar].
class FloatingTabItem {
  const FloatingTabItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Thanh viên thuốc cao [height] dp, cách mép trái 16 dp, cách vùng cử chỉ hệ thống 12 dp; nút tròn [action] cùng hàng,
/// sát mép phải. Ô của nút luôn chừa sẵn để thanh không xê dịch khi nút ẩn (tab Tôi). Đặt vào
/// `Scaffold.bottomNavigationBar` kèm `extendBody: true`: nội dung chạy sau thanh, danh sách chừa đáy bằng
/// `MediaQuery.paddingOf(context).bottom`.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.action,
  });

  static const double height = 64;

  /// Cỡ chữ tối đa của các mục (so với cỡ chuẩn): ở 200% ba mục không vừa 360 dp.
  static const double maxTextScale = 1.3;

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Nút tròn ([FloatingTabAction]); null thì ẩn (thu nhỏ, mờ đi).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md + bottom),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, c) => Row(
            children: [
              _Pill(
                items: items,
                selectedIndex: selectedIndex,
                onSelected: onSelected,
                maxWidth: c.maxWidth - height - AppSpacing.sm,
              ),
              const Spacer(),
              SizedBox.square(
                dimension: height,
                child: AnimatedSwitcher(
                  duration: animate ? Durations.short3 : Duration.zero,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(scale: a, child: child),
                  ),
                  child: action ?? const SizedBox.shrink(key: ValueKey('no-action')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút tròn 64 dp cạnh thanh: chỉ có biểu tượng; [tooltip] hiện khi nhấn giữ và là nhãn cho trình đọc màn hình.
class FloatingTabAction extends StatelessWidget {
  const FloatingTabAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.heroTag,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
          sizeConstraints: const BoxConstraints.tightFor(width: FloatingTabBar.height, height: FloatingTabBar.height),
          shape: const CircleBorder(),
          elevation: 3,
          focusElevation: 3,
          hoverElevation: 4,
          highlightElevation: 3,
        ),
      ),
      child: FloatingActionButton(heroTag: heroTag, tooltip: tooltip, onPressed: onPressed, child: Icon(icon)),
    );
  }
}

const _pad = AppSpacing.xs;
const _itemPad = AppSpacing.lg;

/// Đệm mỗi bên của mục khi chật (360 dp, chữ 100% vẫn giữ biểu tượng).
const _minItemPad = 10.0;
const _iconSize = 24.0;
const _iconGap = AppSpacing.sm;

/// Viên thuốc chứa các mục. Mục đang chọn có biểu tượng tô đặc và nền `secondaryContainer`; nền trượt sang mục mới cùng
/// lúc mục đó giãn ra (cùng thời gian, cùng đường cong nên luôn khớp). Thiếu chỗ (chữ lớn) thì bỏ biểu tượng; vẫn thiếu thì
/// thu nhỏ chữ cho vừa, không cắt chữ, giữ mục cao 56 dp để vùng chạm luôn đủ 48 dp. Đệm hai bên mỗi mục 16 dp, chật
/// thì co tới 10 dp trước khi bỏ biểu tượng.
class _Pill extends StatelessWidget {
  const _Pill({required this.items, required this.selectedIndex, required this.onSelected, required this.maxWidth});

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final style = (theme.textTheme.labelLarge ?? const TextStyle()).copyWith(color: cs.onSurfaceVariant);
    final direction = Directionality.of(context);
    List<double> measure(TextScaler scaler) => [
      for (final item in items)
        (TextPainter(
          text: TextSpan(text: item.label, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout()).width,
    ];
    // Cỡ chữ: theo máy, tối đa [FloatingTabBar.maxTextScale]; không vừa cả khi bỏ biểu tượng thì thu nhỏ cho vừa.
    final fontSize = style.fontSize ?? 14;
    final userScale = MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
    final wantScale = userScale.clamp(0.0, FloatingTabBar.maxTextScale);
    final baseText = measure(TextScaler.noScaling).fold(0.0, (a, b) => a + b);
    final pads = 2 * items.length;
    final minFixed = 2 * _pad + pads * _minItemPad;
    const iconWidth = _iconSize + _iconGap;
    final showIcon = minFixed + iconWidth + baseText * wantScale <= maxWidth;
    final scale = showIcon || baseText <= 0
        ? wantScale
        : math.min(wantScale, math.max(0.0, maxWidth - minFixed) / baseText);
    final scaler = TextScaler.linear(scale);
    final textWidths = measure(scaler);
    final content = textWidths.fold(0.0, (a, b) => a + b) + (showIcon ? iconWidth : 0);
    final itemPad = ((maxWidth - 2 * _pad - content) / pads).clamp(_minItemPad, _itemPad);
    // Mỗi mục rộng ít nhất 48 dp (vùng chạm), kể cả "Tôi" khi đệm co còn 10 dp.
    double itemWidth(int i) => math.max(
      kMinInteractiveDimension,
      2 * itemPad + textWidths[i] + (showIcon && i == selectedIndex ? iconWidth : 0),
    );
    var left = _pad;
    for (var i = 0; i < selectedIndex; i++) {
      left += itemWidth(i);
    }

    final animate = !MediaQuery.disableAnimationsOf(context);
    final duration = animate ? Durations.short4 : Duration.zero;
    const curve = Easing.standard;

    final pill = Material(
      color: cs.surfaceContainerHigh,
      elevation: 3,
      shadowColor: cs.shadow,
      shape: const StadiumBorder(),
      child: DefaultTextStyle(
        style: style,
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: duration,
              curve: curve,
              left: left,
              top: _pad,
              bottom: _pad,
              width: itemWidth(selectedIndex),
              child: DecoratedBox(
                decoration: ShapeDecoration(color: cs.secondaryContainer, shape: const StadiumBorder()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(_pad),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < items.length; i++)
                    _PillItem(
                      item: items[i],
                      selected: i == selectedIndex,
                      showIcon: showIcon && i == selectedIndex,
                      iconAllowed: showIcon,
                      padding: itemPad,
                      duration: duration,
                      curve: curve,
                      onTap: () => onSelected(i),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: pill,
    );
  }
}

class _PillItem extends StatelessWidget {
  const _PillItem({
    required this.item,
    required this.selected,
    required this.showIcon,
    required this.iconAllowed,
    required this.padding,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final FloatingTabItem item;
  final bool selected;
  final bool showIcon;

  /// Thanh còn chỗ cho biểu tượng. Đổi (chữ máy đổi cỡ) thì dựng lại ô biểu tượng không chuyển động, tránh tràn trong lúc
  /// ô co dần.
  final bool iconAllowed;

  /// Đệm mỗi bên của mục (10–16 dp, theo bề ngang còn trống).
  final double padding;
  final Duration duration;
  final Curve curve;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = selected ? cs.onSecondaryContainer : cs.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints.tightFor(height: FloatingTabBar.height - 2 * _pad)
              .copyWith(minWidth: kMinInteractiveDimension),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSize(
                  key: ValueKey(iconAllowed),
                  duration: duration,
                  curve: curve,
                  child: showIcon
                      ? Padding(
                          padding: const EdgeInsetsDirectional.only(end: _iconGap),
                          child: Icon(item.icon, size: _iconSize, fill: 1, color: color),
                        )
                      : const SizedBox(height: _iconSize),
                ),
                Text(item.label, maxLines: 1, style: TextStyle(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
