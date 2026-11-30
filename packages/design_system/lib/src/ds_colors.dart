import 'package:material_ui/material_ui.dart';

/// Vai trò màu chung (ThemeExtension). Giá trị do app truyền qua [DsPalette]; package không chứa màu của app.
@immutable
class DsColors extends ThemeExtension<DsColors> {
  const DsColors({
    required this.scaffoldBackground,
    required this.cardSurface,
    required this.subtleSurface,
    required this.outlineSubtle,
    required this.series1,
    required this.series2,
    required this.series3,
    required this.positive,
    required this.muted,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.warningBorder,
    required this.danger,
  });

  final Color scaffoldBackground;
  final Color cardSurface;
  final Color subtleSurface;
  final Color outlineSubtle;

  /// Ba màu chuỗi dữ liệu cho biểu đồ (vd. nguồn thức ăn / bổ sung, tỷ lệ chất).
  final Color series1;
  final Color series2;
  final Color series3;

  /// Trong khoảng mong muốn.
  final Color positive;

  /// Dưới mức, trung tính.
  final Color muted;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color warningBorder;

  /// Đỏ cho dữ liệu vượt giới hạn an toàn (viền, chữ); đủ tương phản trên nền thẻ.
  final Color danger;

  @override
  DsColors copyWith({
    Color? scaffoldBackground,
    Color? cardSurface,
    Color? subtleSurface,
    Color? outlineSubtle,
    Color? series1,
    Color? series2,
    Color? series3,
    Color? positive,
    Color? muted,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? warningBorder,
    Color? danger,
  }) => DsColors(
    scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
    cardSurface: cardSurface ?? this.cardSurface,
    subtleSurface: subtleSurface ?? this.subtleSurface,
    outlineSubtle: outlineSubtle ?? this.outlineSubtle,
    series1: series1 ?? this.series1,
    series2: series2 ?? this.series2,
    series3: series3 ?? this.series3,
    positive: positive ?? this.positive,
    muted: muted ?? this.muted,
    warningContainer: warningContainer ?? this.warningContainer,
    onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    warningBorder: warningBorder ?? this.warningBorder,
    danger: danger ?? this.danger,
  );

  @override
  DsColors lerp(covariant ThemeExtension<DsColors>? other, double t) {
    if (other is! DsColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return DsColors(
      scaffoldBackground: l(scaffoldBackground, other.scaffoldBackground),
      cardSurface: l(cardSurface, other.cardSurface),
      subtleSurface: l(subtleSurface, other.subtleSurface),
      outlineSubtle: l(outlineSubtle, other.outlineSubtle),
      series1: l(series1, other.series1),
      series2: l(series2, other.series2),
      series3: l(series3, other.series3),
      positive: l(positive, other.positive),
      muted: l(muted, other.muted),
      warningContainer: l(warningContainer, other.warningContainer),
      onWarningContainer: l(onWarningContainer, other.onWarningContainer),
      warningBorder: l(warningBorder, other.warningBorder),
      danger: l(danger, other.danger),
    );
  }
}

/// Bảng màu của một app: vai trò màu cho chế độ sáng, tối và màu gốc để sinh [ColorScheme].
@immutable
class DsPalette {
  const DsPalette({required this.light, required this.dark, required this.seedLight, required this.seedDark});

  final DsColors light;
  final DsColors dark;
  final Color seedLight;
  final Color seedDark;

  DsColors of(Brightness b) => b == Brightness.dark ? dark : light;
}

extension DsThemeContext on BuildContext {
  /// Vai trò màu của theme hiện tại; theme không khai [DsColors] thì báo lỗi (dựng theme bằng `buildAppTheme`).
  DsColors get dsColors {
    final c = Theme.of(this).extension<DsColors>();
    if (c == null) throw StateError('Theme không có DsColors: dựng theme bằng buildAppTheme');
    return c;
  }
}
