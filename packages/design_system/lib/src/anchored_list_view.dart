import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Danh sách ngắn dựng đủ mọi dòng, giữ [anchor] đứng yên trên màn khi cỡ chữ đổi: các dòng phía trên cao lên hay thấp đi
/// thì vị trí cuộn bù đúng chừng đó, ngay trong khung hình ấy. Dùng khi nút đổi cỡ chữ nằm giữa danh sách.
class AnchoredListView extends StatelessWidget {
  const AnchoredListView({super.key, required this.anchor, this.padding = EdgeInsets.zero, required this.children});

  /// Khóa của dòng giữ yên, nằm trong [children].
  final GlobalKey anchor;
  final EdgeInsetsGeometry padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      _AnchorSliver(
        anchor: anchor,
        textScaler: MediaQuery.textScalerOf(context),
        child: Padding(
          padding: padding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    ],
  );
}

class _AnchorSliver extends SingleChildRenderObjectWidget {
  const _AnchorSliver({required this.anchor, required this.textScaler, required super.child});

  final GlobalKey anchor;
  final TextScaler textScaler;

  @override
  _RenderAnchorSliver createRenderObject(BuildContext context) => _RenderAnchorSliver(anchor, textScaler);

  @override
  void updateRenderObject(BuildContext context, _RenderAnchorSliver renderObject) => renderObject
    ..anchor = anchor
    ..textScaler = textScaler;
}

class _RenderAnchorSliver extends RenderSliverToBoxAdapter {
  _RenderAnchorSliver(this.anchor, this._textScaler);

  GlobalKey anchor;
  TextScaler _textScaler;

  /// Cỡ chữ vừa đổi: lần bố cục tới bù vị trí cuộn.
  bool _hold = false;
  double? _top;

  TextScaler get textScaler => _textScaler;
  set textScaler(TextScaler value) {
    if (value == _textScaler) return;
    _textScaler = value;
    _hold = true;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    final box = anchor.currentContext?.findRenderObject();
    final before = _top;
    final top = box is RenderBox && box.attached ? box.localToGlobal(Offset.zero, ancestor: child).dy : null;
    _top = top;
    if (!_hold) return;
    _hold = false;
    if (top == null || before == null) return;
    // Không cuộn quá đầu danh sách.
    final shift = math.max(top - before, -constraints.scrollOffset);
    if (shift.abs() > precisionErrorTolerance) geometry = SliverGeometry(scrollOffsetCorrection: shift);
  }
}
