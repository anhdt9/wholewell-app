import 'package:material_ui/material_ui.dart';

/// Lưới 4 dp. Lề màn [lg]; giữa các nhóm [xl]; giữa các thẻ [md]; trong thẻ [lg].
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Đáy chừa cho danh sách dưới nút nổi mở rộng (nút 56 dp, lề 16 dp).
  static const double fabClearance = 88;
}

/// Góc của thang hình dạng Material 3, cho phần tự vẽ (thành phần Flutter dùng mặc định của nó).
abstract final class AppRadius {
  static const double small = 8;
  static const double medium = 12;

  static const BorderRadius smallRadius = BorderRadius.all(Radius.circular(small));
  static const BorderRadius mediumRadius = BorderRadius.all(Radius.circular(medium));
  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(999));
}

/// Kiểu chữ số thẳng hàng cho số đo (kcal, mg, %, giờ…).
TextStyle tabularNumberStyle(TextStyle? base) {
  return (base ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
