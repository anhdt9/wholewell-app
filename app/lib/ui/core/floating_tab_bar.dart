/// Thanh tab nổi của màn chính và nút tròn phía trên (thiết kế floating-nav; chủ dự án đổi kiểu 09/12/2026 theo ảnh mẫu:
/// thanh rộng, các mục chia đều, biểu tượng trên chữ; nút tròn ở góc phải, trên thanh).
library;

import 'package:material_ui/material_ui.dart';

import '../design_system/tokens.dart';

/// Một mục của [FloatingTabBar].
class FloatingTabItem {
  const FloatingTabItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Thanh viên thuốc cao [height] dp, cách hai mép 16 dp và cách vùng cử chỉ hệ thống 12 dp. Các mục chia đều bề ngang,
/// biểu tượng trên chữ; mục đang chọn có nền `secondaryContainer` trượt sang mục mới, biểu tượng tô đặc. Đặt vào
/// `Scaffold.bottomNavigationBar` kèm `extendBody: true`: nội dung chạy sau thanh, danh sách chừa đáy bằng
/// `MediaQuery.paddingOf(context).bottom`; nút tròn ([FloatingTabAction]) là `floatingActionButton`, Scaffold đặt nó
/// ở góc phải ngay trên thanh.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({super.key, required this.items, required this.selectedIndex, required this.onSelected});

  static const double height = 64;

  /// Cỡ chữ tối đa của nhãn (so với cỡ chuẩn): giữ biểu tượng và nhãn vừa thanh cao 64 dp.
  static const double maxTextScale = 1.3;

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final animate = !MediaQuery.disableAnimationsOf(context);
    final duration = animate ? Durations.short4 : Duration.zero;
    const curve = Easing.standard;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md + bottom),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxTextScale,
        child: Material(
          color: cs.surfaceContainerHigh,
          elevation: 3,
          shadowColor: cs.shadow,
          shape: const StadiumBorder(),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.all(_pad),
              child: LayoutBuilder(
                builder: (context, c) {
                  final itemWidth = c.maxWidth / items.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: duration,
                        curve: curve,
                        left: itemWidth * selectedIndex,
                        top: 0,
                        bottom: 0,
                        width: itemWidth,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(color: cs.secondaryContainer, shape: const StadiumBorder()),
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
      ),
    );
  }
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
    final color = selected ? cs.onSecondaryContainer : cs.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      // Không gợn sóng, không lớp nhấn khi chạm (chủ dự án thấy thừa, 10/12/2026): chỉ nền viên thuốc trượt sang mục
      // mới. Giữ lớp tô khi có tiêu điểm bàn phím để vẫn thấy đang ở mục nào.
      child: InkWell(
        customBorder: const StadiumBorder(),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused) ? cs.onSurface.withValues(alpha: 0.1) : Colors.transparent,
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, size: 24, fill: selected ? 1 : 0, color: color),
              const SizedBox(height: AppSpacing.xs),
              // Nhãn dài hơn ô (chữ lớn, máy hẹp) thì thu nhỏ, không cắt, không xuống dòng.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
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
