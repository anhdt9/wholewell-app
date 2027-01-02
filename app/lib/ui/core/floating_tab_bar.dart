/// Thanh tab nổi của màn chính và nút tròn cùng hàng (thiết kế floating-nav).
///
/// Lịch sử: 09/12/2026 thanh viên thuốc và nút tròn; 11/12/2026 thanh rộng vừa đủ ba mục ở giữa, nút trên thanh. Đổi
/// 12/12/2026 (chủ dự án duyệt): nút tròn xuống cùng hàng, cao bằng thanh; chỉ mục đang chọn có chữ; cuộn xuống thì ẩn
/// cả hàng, cuộn lên thì hiện. Cùng ngày: thanh ở chính giữa màn, nút sát thanh 3 dp; màn hẹp thì thanh lùi vừa đủ.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design_system/tokens.dart';
import 'text_measure.dart';

/// Một mục của [FloatingTabBar].
class FloatingTabItem {
  const FloatingTabItem({required this.icon, required this.selectedIcon, required this.label});

  final IconData icon;

  /// Bản tô đặc của [icon], khi mục đang chọn.
  final IconData selectedIcon;
  final String label;
}

/// Hàng đáy của màn chính: thanh viên thuốc cao [height] dp và nút tròn [action] cùng cao, cách vùng cử chỉ 12 dp.
///
/// - Thanh rộng cố định bằng lúc mục có nhãn dài nhất đang chọn, nằm chính giữa màn; nút cách thanh [actionGap] dp,
///   [actionOnStart] đặt nút bên trái (Tôi → Hiển thị). Màn hẹp (nút sẽ chạm lề 16 dp) thì thanh lùi về phía kia vừa
///   đủ. Vị trí thanh tính như luôn có nút, nên tab không có nút (Tôi) thì thanh không xê dịch.
/// - Mục chưa chọn chỉ có biểu tượng (nhãn là lời nhắc khi nhấn giữ và nhãn trình đọc màn hình); mục đang chọn có
///   biểu tượng tô đặc và chữ nằm ngang trong nền chọn trượt sang mục mới.
/// - [visible] false: cả hàng trượt xuống khỏi màn và mờ đi (màn chính ẩn khi cuộn xuống).
///
/// Đặt vào `Scaffold.bottomNavigationBar` kèm `extendBody: true`: nội dung chạy sau hàng, danh sách chừa đáy bằng
/// `MediaQuery.paddingOf(context).bottom`. Chiều cao hàng không đổi khi ẩn, nên đáy danh sách không nhảy.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.action,
    this.actionOnStart = false,
    this.visible = true,
  });

  /// Chiều cao của thanh và của nút tròn.
  static const double height = 60;

  /// Bề rộng mục chưa chọn; chật thì co tới [minItemWidth] (vẫn đủ vùng chạm).
  static const double itemWidth = 52;
  static const double minItemWidth = 48;

  /// Khoảng cách giữa thanh và nút tròn (chủ dự án 12/12/2026).
  static const double actionGap = 3;

  /// Cỡ chữ tối đa của nhãn (so với cỡ chuẩn): giữ hàng vừa màn 320 dp.
  static const double maxTextScale = 1.3;

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Nút tròn ([FloatingTabAction]); null thì chỗ của nút để trống.
  final Widget? action;
  final bool actionOnStart;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final animate = !MediaQuery.disableAnimationsOf(context);
    final duration = animate ? Durations.short4 : Duration.zero;
    final slot = SizedBox.square(
      dimension: height,
      child: AnimatedSwitcher(
        duration: animate ? Durations.short3 : Duration.zero,
        transitionBuilder: (child, a) => ScaleTransition(
          scale: a,
          child: FadeTransition(opacity: a, child: child),
        ),
        child: action ?? const SizedBox.shrink(key: ValueKey('no-action')),
      ),
    );
    final natural = _barNaturalWidth(context, items);
    final row = Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md + bottom),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth;
            final barWidth = math.max(0, math.min(natural, width - actionGap - height)).toDouble();
            // Khoảng từ mép (phía không có nút) tới thanh: giữa màn nếu nút còn vừa, không thì lùi vừa đủ.
            final inset = math
                .max(0, math.min((width - barWidth) / 2, width - barWidth - actionGap - height))
                .toDouble();
            final bar = SizedBox(
              width: barWidth,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: maxTextScale,
                child: _Bar(items: items, selectedIndex: selectedIndex, onSelected: onSelected, duration: duration),
              ),
            );
            const gap = SizedBox(width: actionGap);
            return Row(
              children: actionOnStart
                  ? [const Spacer(), slot, gap, bar, SizedBox(width: inset)]
                  : [SizedBox(width: inset), bar, gap, slot, const Spacer()],
            );
          },
        ),
      ),
    );
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 1),
          duration: duration,
          curve: Easing.standard,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: duration,
            curve: Easing.standard,
            child: RepaintBoundary(child: row),
          ),
        ),
      ),
    );
  }
}

/// Đệm của nền chọn: trái 12, cách chữ 6, phải 14 (thiết kế 12/12/2026).
const _selPadStart = AppSpacing.md;
const _selGap = 6.0;
const _selPadEnd = 14.0;
const _pad = AppSpacing.xs;

/// Bề rộng mục đang chọn: biểu tượng, chữ và đệm (cỡ chữ đã giới hạn [FloatingTabBar.maxTextScale]).
double _selectedWidth(BuildContext context, String label) {
  final style = Theme.of(context).textTheme.labelMedium;
  final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: FloatingTabBar.maxTextScale);
  final width = measureTextWidth(label, style, scaler: scaler, direction: Directionality.of(context));
  return _selPadStart + AppSize.barIcon + _selGap + width.ceilToDouble() + _selPadEnd;
}

/// Bề rộng thanh lúc mục có nhãn dài nhất đang chọn, các mục khác rộng [FloatingTabBar.itemWidth].
double _barNaturalWidth(BuildContext context, List<FloatingTabItem> items) =>
    2 * _pad +
    (items.length - 1) * FloatingTabBar.itemWidth +
    items.map((i) => _selectedWidth(context, i.label)).reduce(math.max);

class _Bar extends StatelessWidget {
  const _Bar({required this.items, required this.selectedIndex, required this.onSelected, required this.duration});

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final others = items.length - 1;
    final natural = _barNaturalWidth(context, items);
    return LayoutBuilder(
      builder: (context, c) {
        final inner = math.min(c.maxWidth, natural) - 2 * _pad;
        // Mục đang chọn rộng vừa nội dung, chật thì nhường để mục khác còn ít nhất 48 dp (chữ thu nhỏ trong ô).
        final sel = math.min(
          _selectedWidth(context, items[selectedIndex].label),
          inner - others * FloatingTabBar.minItemWidth,
        );
        final other = others == 0 ? 0.0 : (inner - sel) / others;
        final widths = [for (var i = 0; i < items.length; i++) i == selectedIndex ? sel : other];
        final left = widths.take(selectedIndex).fold(0.0, (a, b) => a + b);
        return Center(
          child: Material(
            color: ds.raised,
            shape: StadiumBorder(side: BorderSide(color: ds.borderSubtle)),
            child: SizedBox(
              width: inner + 2 * _pad,
              height: FloatingTabBar.height,
              child: Padding(
                padding: const EdgeInsets.all(_pad),
                child: Stack(
                  // Thanh đổi bề rộng (đổi cỡ chữ, xoay màn) thì dựng lại ở cỡ mới: các ô còn đang co thì tràn khỏi thanh.
                  key: ValueKey(inner),
                  children: [
                    AnimatedPositionedDirectional(
                      duration: duration,
                      curve: Easing.standard,
                      start: left,
                      top: 0,
                      bottom: 0,
                      width: sel,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(color: ds.selected, shape: const StadiumBorder()),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          AnimatedContainer(
                            duration: duration,
                            curve: Easing.standard,
                            width: widths[i],
                            child: _Item(
                              item: items[i],
                              selected: i == selectedIndex,
                              duration: duration,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.item, required this.selected, required this.duration, required this.onTap});

  final FloatingTabItem item;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final ds = context.dsColors;
    final color = selected ? ds.brand.text : ds.textSecondary;
    final icon = Icon(selected ? item.selectedIcon : item.icon, size: AppSize.barIcon, color: color);
    final tile = Semantics(
      button: true,
      selected: selected,
      label: item.label,
      // Không gợn sóng, không lớp nhấn khi chạm (chủ dự án thấy thừa, 10/12/2026): chỉ nền chọn trượt sang mục mới.
      // Giữ lớp tô khi có tiêu điểm bàn phím để vẫn thấy đang ở mục nào.
      child: InkWell(
        customBorder: const StadiumBorder(),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => cs.onSurface.withValues(alpha: states.contains(WidgetState.focused) ? 0.1 : 0),
        ),
        onTap: onTap,
        child: ExcludeSemantics(
          child: SizedBox.expand(
            child: selected
                ? LayoutBuilder(
                    builder: (context, c) {
                      // Đang trượt từ ô hẹp ra: chưa đủ chỗ thì chỉ biểu tượng, đủ thì thêm chữ (hiện dần).
                      if (c.maxWidth < _selPadStart + AppSize.barIcon + _selGap + _selPadEnd + AppSpacing.sm) {
                        return Center(child: icon);
                      }
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(start: _selPadStart, end: _selPadEnd),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            icon,
                            const SizedBox(width: _selGap),
                            // Nhãn dài hơn ô (chữ lớn, máy hẹp) thì thu nhỏ, không cắt, không xuống dòng.
                            Flexible(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: 1),
                                duration: duration,
                                builder: (context, t, child) => Opacity(opacity: t, child: child),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    style: theme.textTheme.labelMedium?.copyWith(color: color),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  )
                : Center(child: icon),
          ),
        ),
      ),
    );
    // Mục chưa chọn không có chữ: nhấn giữ hiện tên mục.
    return selected ? tile : Tooltip(message: item.label, excludeFromSemantics: true, child: tile);
  }
}

/// Nút tròn cùng hàng với thanh tab, cao bằng thanh ([FloatingTabBar.height]): chỉ có biểu tượng; [tooltip] hiện khi
/// nhấn giữ và là nhãn cho trình đọc màn hình. Truyền vào [FloatingTabBar.action].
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
        ),
      ),
      child: FloatingActionButton(
        heroTag: heroTag,
        tooltip: tooltip,
        shape: const CircleBorder(),
        onPressed: onPressed,
        child: Icon(icon),
      ),
    );
  }
}
