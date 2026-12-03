import 'package:material_ui/material_ui.dart';

/// Bộ bốn vai của một màu riêng, sinh từ màu gốc theo cách "custom color" của Material 3: cùng cách sinh vai chính từ
/// màu hạt ([ColorScheme.fromSeed]), nên tự đạt tương phản ở sáng và tối.
@immutable
class CustomColorRoles {
  const CustomColorRoles({
    required this.color,
    required this.onColor,
    required this.container,
    required this.onContainer,
  });

  factory CustomColorRoles.fromSource(Color source, Brightness brightness) {
    final s = ColorScheme.fromSeed(seedColor: source, brightness: brightness);
    return CustomColorRoles(
      color: s.primary,
      onColor: s.onPrimary,
      container: s.primaryContainer,
      onContainer: s.onPrimaryContainer,
    );
  }

  /// Màu chính: biểu tượng, đồ họa, chữ trên nền thường.
  final Color color;

  /// Chữ trên [color].
  final Color onColor;

  /// Nền tô nhạt.
  final Color container;

  /// Chữ trên [container].
  final Color onContainer;

  static CustomColorRoles lerp(CustomColorRoles a, CustomColorRoles b, double t) => CustomColorRoles(
    color: Color.lerp(a.color, b.color, t)!,
    onColor: Color.lerp(a.onColor, b.onColor, t)!,
    container: Color.lerp(a.container, b.container, t)!,
    onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is CustomColorRoles &&
      other.color == color &&
      other.onColor == onColor &&
      other.container == container &&
      other.onContainer == onContainer;

  @override
  int get hashCode => Object.hash(color, onColor, container, onContainer);
}

/// Màu riêng của app trên theme (ThemeExtension). Mọi màu còn lại lấy từ [ColorScheme] của Material 3. Package không
/// chứa màu của app: app truyền màu gốc qua [DsPalette].
@immutable
class DsColors extends ThemeExtension<DsColors> {
  const DsColors({required this.series2, required this.series3, required this.positive, required this.warning});

  /// Chuỗi dữ liệu thứ hai (chuỗi thứ nhất là `ColorScheme.primary`).
  final CustomColorRoles series2;

  /// Chuỗi dữ liệu thứ ba.
  final CustomColorRoles series3;

  /// Trong khoảng mong muốn.
  final CustomColorRoles positive;

  /// Cảnh báo (đỏ cho vượt giới hạn là `ColorScheme.error`).
  final CustomColorRoles warning;

  @override
  DsColors copyWith({
    CustomColorRoles? series2,
    CustomColorRoles? series3,
    CustomColorRoles? positive,
    CustomColorRoles? warning,
  }) => DsColors(
    series2: series2 ?? this.series2,
    series3: series3 ?? this.series3,
    positive: positive ?? this.positive,
    warning: warning ?? this.warning,
  );

  @override
  DsColors lerp(covariant ThemeExtension<DsColors>? other, double t) {
    if (other is! DsColors) return this;
    return DsColors(
      series2: CustomColorRoles.lerp(series2, other.series2, t),
      series3: CustomColorRoles.lerp(series3, other.series3, t),
      positive: CustomColorRoles.lerp(positive, other.positive, t),
      warning: CustomColorRoles.lerp(warning, other.warning, t),
    );
  }
}

/// Màu gốc của một app: hạt sinh [ColorScheme] (một hạt cho cả sáng và tối) và màu gốc của các màu riêng.
@immutable
class DsPalette {
  const DsPalette({
    required this.seed,
    required this.series2,
    required this.series3,
    required this.positive,
    required this.warning,
  });

  final Color seed;
  final Color series2;
  final Color series3;
  final Color positive;
  final Color warning;

  DsColors colors(Brightness b) => DsColors(
    series2: CustomColorRoles.fromSource(series2, b),
    series3: CustomColorRoles.fromSource(series3, b),
    positive: CustomColorRoles.fromSource(positive, b),
    warning: CustomColorRoles.fromSource(warning, b),
  );
}

extension DsThemeContext on BuildContext {
  /// Màu riêng của theme hiện tại; theme không khai [DsColors] thì báo lỗi (dựng theme bằng `buildAppTheme`).
  DsColors get dsColors {
    final c = Theme.of(this).extension<DsColors>();
    if (c == null) throw StateError('Theme không có DsColors: dựng theme bằng buildAppTheme');
    return c;
  }
}
