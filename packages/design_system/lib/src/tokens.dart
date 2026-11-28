import 'package:material_ui/material_ui.dart';

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class AppRadius {
  static const double control = 12;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 999;

  // Alias giữ tương thích ngắn hạn với code cũ dùng AppRadius.md.
  static const double md = control;

  static const BorderRadius controlRadius = BorderRadius.all(Radius.circular(control));
  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(card));
  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(pill));
  static const BorderRadius sheetTopRadius = BorderRadius.vertical(top: Radius.circular(sheet));
}

/// Kiểu chữ số thẳng hàng cho số đo (kcal, mg, %, giờ…).
TextStyle tabularNumberStyle(TextStyle? base) {
  return (base ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
