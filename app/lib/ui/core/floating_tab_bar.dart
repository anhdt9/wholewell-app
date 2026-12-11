/// Thanh tab nổi của màn chính và nút tròn phía trên (thiết kế floating-nav; chủ dự án đổi kiểu 09/12/2026 theo ảnh mẫu:
/// các mục chia đều, biểu tượng trên chữ; nút tròn ở góc phải hoặc trái, trên thanh). Từ 11/12/2026 thanh rộng vừa đủ
/// ba mục, nằm giữa màn (chủ dự án duyệt).
library;

import 'package:material_ui/material_ui.dart';

import '../design_system/tokens.dart';

/// Một mục của [FloatingTabBar].
class FloatingTabItem {
  const FloatingTabItem({required this.icon, required this.selectedIcon, required this.label});

  final IconData icon;

  /// Bản tô đặc của [icon], khi mục đang chọn.
  final IconData selectedIcon;
  final String label;
}

/// Thanh viên thuốc cao [height] dp, rộng vừa đủ các mục (mỗi mục [itemWidth] dp), nằm giữa màn, cách vùng cử chỉ hệ
/// thống 12 dp; màn hẹp thì co lại, luôn cách hai mép ít nhất 16 dp. Biểu tượng trên chữ; mục đang chọn có nền chọn trượt sang mục mới, biểu tượng tô đặc, chữ thương hiệu. Đặt vào
/// `Scaffold.bottomNavigationBar` kèm `extendBody: true`: nội dung chạy sau thanh, danh sách chừa đáy bằng
/// `MediaQuery.paddingOf(context).bottom`; nút tròn ([FloatingTabAction]) là `floatingActionButton`, Scaffold đặt nó
/// ở góc phải ngay trên thanh.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({super.key, required this.items, required this.selectedIndex, required this.onSelected});

  static const double height = 60;

  /// Bề rộng một mục (chủ dự án duyệt ảnh mẫu 11/12/2026: ba mục, thanh khoảng 236 dp).
  static const double itemWidth = 76;

  /// Cỡ chữ tối đa của nhãn (so với cỡ chuẩn): giữ biểu tượng và nhãn vừa thanh.
  static const double maxTextScale = 1.3;

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final animate = !MediaQuery.disableAnimationsOf(context);
    final duration = animate ? Durations.short4 : Duration.zero;
    const curve = Easing.standard;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md + bottom),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 2 * _pad + items.length * itemWidth),
          child: _bar(ds, duration, curve),
        ),
      ),
    );
  }

  Widget _bar(DsColors ds, Duration duration, Curve curve) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: maxTextScale,
    child: Material(
      color: ds.raised,
      shape: StadiumBorder(side: BorderSide(color: ds.borderSubtle)),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.all(_pad),
          child: LayoutBuilder(
            builder: (context, c) {
              final cell = c.maxWidth / items.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: duration,
                    curve: curve,
                    left: cell * selectedIndex,
                    top: 0,
                    bottom: 0,
                    width: cell,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(color: ds.selected, shape: const StadiumBorder()),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _Item(item: items[i], selected: i == selectedIndex, onTap: () => onSelected(i)),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

const _pad = AppSpacing.xs;

class _Item extends StatelessWidget {
  const _Item({required this.item, required this.selected, required this.onTap});

  final FloatingTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final color = selected ? context.dsColors.brand.text : context.dsColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      // Không gợn sóng, không lớp nhấn khi chạm (chủ dự án thấy thừa, 10/12/2026): chỉ nền viên thuốc trượt sang mục
      // mới. Giữ lớp tô khi có tiêu điểm bàn phím để vẫn thấy đang ở mục nào.
      child: InkWell(
        customBorder: const StadiumBorder(),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => cs.onSurface.withValues(alpha: states.contains(WidgetState.focused) ? 0.1 : 0),
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? item.selectedIcon : item.icon, size: AppSize.barIcon, color: color),
              const SizedBox(height: AppSpacing.xs),
              // Nhãn dài hơn ô (chữ lớn, máy hẹp) thì thu nhỏ, không cắt, không xuống dòng.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label, maxLines: 1, style: theme.textTheme.labelSmall?.copyWith(color: color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút tròn 56 dp ở góc phải, trên thanh tab: chỉ có biểu tượng; [tooltip] hiện khi nhấn giữ và là nhãn cho trình đọc
/// màn hình. Đặt làm `Scaffold.floatingActionButton`.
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
  Widget build(BuildContext context) => FloatingActionButton(
    heroTag: heroTag,
    tooltip: tooltip,
    shape: const CircleBorder(),
    onPressed: onPressed,
    child: Icon(icon),
  );
}
