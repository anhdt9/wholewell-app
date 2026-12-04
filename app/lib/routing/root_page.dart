/// Trang gốc của router (màn chính, màn trạng thái dữ liệu).
library;

import 'package:material_ui/material_ui.dart';

/// Vào không hiệu ứng (từ màn đang tải, đặc tả audit-ux-2026-12, mục C), nhưng khi màn khác mở lên thì lùi và mờ đi
/// như mọi trang Material. Trang đứng yên (`NoTransitionPage`) làm thẻ vừa chạm còn nguyên dưới màn mới đang hiện dần,
/// ripple trên thẻ chạy tới hết (chủ dự án báo 04/12/2026).
class RootPage extends Page<void> {
  const RootPage({required this.child, super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _RootPageRoute(this);
}

class _RootPageRoute extends PageRoute<void> with MaterialRouteTransitionMixin<void> {
  _RootPageRoute(RootPage page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as RootPage).child;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  /// Chỉ bỏ hiệu ứng của chính trang này; hiệu ứng khi trang khác phủ lên giữ theo theme.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions(context, kAlwaysCompleteAnimation, secondaryAnimation, child);
}
