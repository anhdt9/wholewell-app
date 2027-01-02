import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Thanh trên của mọi màn (thiết kế dai-tu-giao-dien, K1–K3): nền màn, không đổi màu, không đổ bóng. Nội dung cuộn xuống
/// dưới thanh thì đáy thanh hiện vạch 1 px viền mờ. Trang con, biểu mẫu: cao 52, tiêu đề 17/24. [DsAppBar.tab] cho trang
/// tab: cao 56, tiêu đề 22/28 đậm 700, không nút quay lại.
class DsAppBar extends StatefulWidget implements PreferredSizeWidget {
  const DsAppBar({
    super.key,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.title,
    this.titleSpacing,
    this.actions = const [],
    this.actionsPadding,
    this.transparentWhenAtTop = false,
  }) : tab = false,
       excludeHeaderSemantics = false;

  const DsAppBar.tab({
    super.key,
    this.title,
    this.titleSpacing,
    this.transparentWhenAtTop = false,
    this.excludeHeaderSemantics = false,
  }) : tab = true,
       leading = null,
       automaticallyImplyLeading = false,
       actions = const [],
       actionsPadding = null;

  final bool tab;

  /// Để nền trong suốt khi chưa cuộn (nối liền với `AmbientTopGlow` phía dưới); vừa cuộn xuống thì trở lại nền đặc
  /// kèm vạch viền mờ [DsColors.borderSubtle].
  final bool transparentWhenAtTop;

  final Widget? leading;
  final bool automaticallyImplyLeading;
  final Widget? title;
  final double? titleSpacing;

  /// Tối đa hai nút.
  final List<Widget> actions;

  /// Đệm cuối thanh; mặc định để biểu tượng của nút cuối thẳng lề 16.
  final EdgeInsetsGeometry? actionsPadding;

  /// [title] tự đặt ngữ nghĩa tiêu đề (vd. thanh ngày có cả nút trong tiêu đề).
  final bool excludeHeaderSemantics;

  @override
  Size get preferredSize => Size.fromHeight(tab ? kToolbarHeight : AppSize.appBar);

  @override
  State<DsAppBar> createState() => _DsAppBarState();
}

class _DsAppBarState extends State<DsAppBar> {
  ScrollNotificationObserverState? _observer;
  bool _scrolledUnder = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_onScroll);
    _observer = ScrollNotificationObserver.maybeOf(context)?..addListener(_onScroll);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  /// Chỉ theo vùng cuộn dọc ngoài cùng của màn, như `AppBar`.
  void _onScroll(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification || notification.depth != 0) return;
    if (notification.metrics.axis != Axis.vertical) return;
    final under = notification.metrics.extentBefore > 0;
    if (under != _scrolledUnder) setState(() => _scrolledUnder = under);
  }

  @override
  Widget build(BuildContext context) {
    final ds = context.dsColors;
    return AppBar(
      // Trong suốt nhưng giữ màu nền màn: `AppBar` chọn màu chữ giờ, pin theo độ sáng của nền thanh mà không tính độ
      // trong, nên `Colors.transparent` (đen trong suốt) cho chữ trắng trên nền sáng.
      backgroundColor: widget.transparentWhenAtTop && !_scrolledUnder ? ds.canvas.withValues(alpha: 0) : null,
      toolbarHeight: widget.preferredSize.height,
      leading: widget.leading,
      automaticallyImplyLeading: widget.automaticallyImplyLeading,
      title: widget.title,
      titleSpacing: widget.titleSpacing,
      titleTextStyle: widget.tab ? Theme.of(context).textTheme.headlineSmall?.copyWith(color: ds.textPrimary) : null,
      excludeHeaderSemantics: widget.excludeHeaderSemantics,
      actions: widget.actions,
      actionsPadding: widget.actionsPadding,
      shape: _scrolledUnder ? Border(bottom: BorderSide(color: ds.borderSubtle)) : null,
    );
  }
}
