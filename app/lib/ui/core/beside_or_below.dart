/// Hai phần cùng hàng khi đủ chỗ, không thì phần sau xuống dưới (thiết kế nutrient-picker-inline: tiêu đề "Vi chất" và
/// nút chọn "Hôm nay · 7 ngày"). Đo bề rộng tự nhiên của chính hai phần, không đặt ngưỡng theo bề rộng màn.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        ContainerBoxParentData,
        ContainerRenderObjectMixin,
        PaintingContext,
        RenderBox,
        RenderBoxContainerDefaultsMixin;
import 'package:material_ui/material_ui.dart';

import '../design_system/tokens.dart';

/// Phần đầu (`leading`) một dòng, khoảng [gap], rồi phần sau (`trailing`), ở bề rộng tự nhiên của từng phần, mà vừa bề
/// ngang thì cùng hàng: phần đầu sát lề đầu, phần sau sát lề cuối, cả hai căn giữa theo chiều dọc. Không vừa thì phần sau
/// nằm dưới phần đầu, cách [gap], giãn hết bề ngang.
class BesideOrBelow extends MultiChildRenderObjectWidget {
  BesideOrBelow({super.key, required Widget leading, required Widget trailing, this.gap = AppSpacing.sm})
    : super(children: [leading, trailing]);

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderBesideOrBelow(gap: gap, textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderBesideOrBelow renderObject) {
    renderObject
      ..gap = gap
      ..textDirection = Directionality.of(context);
  }
}

class _BesideOrBelowParentData extends ContainerBoxParentData<RenderBox>;

/// Phần vẽ của [BesideOrBelow]. [beside] cho biết lần dựng gần nhất hai phần có cùng hàng không.
class RenderBesideOrBelow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BesideOrBelowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BesideOrBelowParentData> {
  RenderBesideOrBelow({required double gap, required TextDirection textDirection})
    : _gap = gap,
      _textDirection = textDirection;

  double get gap => _gap;
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  bool get beside => _beside;
  bool _beside = false;

  RenderBox get _leading => firstChild!;
  RenderBox get _trailing => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BesideOrBelowParentData) child.parentData = _BesideOrBelowParentData();
  }

  /// Bề rộng của [_trailing] khi cùng hàng trong bề ngang [width]; null khi không vừa.
  double? _besideWidth(double width) {
    final trailing = _trailing.getMaxIntrinsicWidth(double.infinity);
    return _leading.getMaxIntrinsicWidth(double.infinity) + gap + trailing <= width ? trailing : null;
  }

  @override
  void performLayout() {
    // Cần bề ngang hữu hạn để so hai phần với chỗ có (vd. trong danh sách dọc).
    assert(constraints.hasBoundedWidth, 'BesideOrBelow needs a bounded width');
    final width = constraints.maxWidth;
    final leading = _leading;
    final trailing = _trailing;
    final ltr = textDirection == TextDirection.ltr;
    final besideWidth = _besideWidth(width);
    _beside = besideWidth != null;
    final double height;
    if (besideWidth != null) {
      trailing.layout(BoxConstraints.tightFor(width: besideWidth), parentUsesSize: true);
      leading.layout(BoxConstraints(maxWidth: width - besideWidth - gap), parentUsesSize: true);
      height = math.max(leading.size.height, trailing.size.height);
      _place(leading, ltr ? 0 : width - leading.size.width, (height - leading.size.height) / 2);
      _place(trailing, ltr ? width - besideWidth : 0, (height - trailing.size.height) / 2);
    } else {
      leading.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
      trailing.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      _place(leading, ltr ? 0 : width - leading.size.width, 0);
      _place(trailing, 0, leading.size.height + gap);
      height = leading.size.height + gap + trailing.size.height;
    }
    size = constraints.constrain(Size(width, height));
  }

  static void _place(RenderBox child, double dx, double dy) =>
      (child.parentData! as _BesideOrBelowParentData).offset = Offset(dx, dy);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(_leading.getMinIntrinsicWidth(double.infinity), _trailing.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _leading.getMaxIntrinsicWidth(double.infinity) + gap + _trailing.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  double _heightFor(double width) {
    final besideWidth = _besideWidth(width);
    if (besideWidth != null) {
      return math.max(
        _leading.getMaxIntrinsicHeight(width - besideWidth - gap),
        _trailing.getMaxIntrinsicHeight(besideWidth),
      );
    }
    return _leading.getMaxIntrinsicHeight(width) + gap + _trailing.getMaxIntrinsicHeight(width);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
