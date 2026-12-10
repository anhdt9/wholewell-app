import 'package:material_ui/material_ui.dart';

/// Bề rộng của [text] trên một dòng, theo cỡ chữ hệ thống và hướng chữ của [context].
double dsTextWidth(BuildContext context, String text, TextStyle? style) =>
    dsSpanSize(context, TextSpan(text: text, style: style)).width;

/// Cỡ của đoạn chữ [span] trên một dòng, theo cỡ chữ hệ thống và hướng chữ của [context].
Size dsSpanSize(BuildContext context, InlineSpan span) {
  final painter = TextPainter(
    text: span,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}
