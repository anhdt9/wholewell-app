import 'package:material_ui/material_ui.dart';

/// Một màu theo nghĩa (trụ cột hoặc trạng thái) ở một chế độ sáng hay tối (thiết kế dai-tu-giao-dien, mục Màu).
@immutable
class DsTone {
  const DsTone({
    required this.color,
    required this.text,
    required this.onColor,
    required this.container,
    required this.onContainer,
  });

  /// Màu hình: thanh tiến độ, biểu đồ, chấm chú giải.
  final Color color;

  /// Màu chữ và biểu tượng trên nền thường (chế độ sáng đậm hơn [color] để đạt 4,5:1).
  final Color text;

  /// Chữ trên nền đặc màu [text].
  final Color onColor;

  /// Nền nhạt của thẻ lưu ý, nhãn trạng thái.
  final Color container;

  /// Chữ và biểu tượng trên [container].
  final Color onContainer;

  static DsTone lerp(DsTone a, DsTone b, double t) => DsTone(
    color: Color.lerp(a.color, b.color, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    onColor: Color.lerp(a.onColor, b.onColor, t)!,
    container: Color.lerp(a.container, b.container, t)!,
    onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is DsTone &&
      other.color == color &&
      other.text == text &&
      other.onColor == onColor &&
      other.container == container &&
      other.onContainer == onContainer;

  @override
  int get hashCode => Object.hash(color, text, onColor, container, onContainer);
}

/// Toàn bộ màu của một chế độ (ThemeExtension). App truyền giá trị qua [DsPalette]; package không chứa màu của app.
/// `buildAppTheme` dựng `ColorScheme` từ đây, nên thành phần Flutter và widget dùng chung cùng một bảng màu.
@immutable
class DsColors extends ThemeExtension<DsColors> {
  const DsColors({
    required this.canvas,
    required this.card,
    required this.raised,
    required this.selected,
    required this.track,
    required this.borderSubtle,
    required this.fieldBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.sectionTitle,
    required this.snackBackground,
    required this.snackForeground,
    required this.snackAction,
    required this.brand,
    required this.series2,
    required this.series3,
    required this.series4,
    required this.series5,
    required this.positive,
    required this.warning,
    required this.danger,
  });

  /// Nền màn.
  final Color canvas;

  /// Nền thẻ, ô nhập.
  final Color card;

  /// Nền nổi: thanh tab nổi, bảng đáy, hộp thoại, menu.
  final Color raised;

  /// Nền phần đang chọn: mục tab, ô của nút chọn, thẻ lọc, nút phụ.
  final Color selected;

  /// Rãnh: khung nút chọn, rãnh thanh tiến độ, nhãn trung tính.
  final Color track;

  /// Viền thẻ, vạch chia.
  final Color borderSubtle;

  /// Viền ô nhập, nút viền (đạt 3:1).
  final Color fieldBorder;

  final Color textPrimary;
  final Color textSecondary;

  /// Chữ tiêu đề nhóm.
  final Color sectionTitle;

  /// Thông báo nhỏ: nền, chữ, nút (màu ngược chế độ).
  final Color snackBackground;
  final Color snackForeground;
  final Color snackAction;

  /// Thương hiệu, thực phẩm (chuỗi dữ liệu thứ nhất).
  final DsTone brand;

  /// Chuỗi dữ liệu thứ hai đến thứ năm (app đặt nghĩa, vd. bổ sung, năng lượng, nước, tập luyện).
  final DsTone series2;
  final DsTone series3;
  final DsTone series4;
  final DsTone series5;

  /// Trong khoảng mong muốn.
  final DsTone positive;

  /// Chú ý (hổ phách).
  final DsTone warning;

  /// Nguy hiểm: vượt giới hạn, lỗi, xóa (cùng giá trị với `ColorScheme.error`).
  final DsTone danger;

  /// Nền xen kẽ của `StripedRows`: nửa đường từ nền thẻ tới nền đang chọn, đủ thấy ranh giới mà mục đang mở
  /// (nền [selected]) vẫn khác.
  Color get stripe => Color.lerp(card, selected, 0.5)!;

  /// Viền của phần chưa đạt (ô rỗng, rãnh của thanh) để thấy được trên mọi nền: nền thẻ, [stripe], [selected].
  Color get trackOutline => fieldBorder.withValues(alpha: 0.55);

  @override
  DsColors copyWith({
    Color? canvas,
    Color? card,
    Color? raised,
    Color? selected,
    Color? track,
    Color? borderSubtle,
    Color? fieldBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? sectionTitle,
    Color? snackBackground,
    Color? snackForeground,
    Color? snackAction,
    DsTone? brand,
    DsTone? series2,
    DsTone? series3,
    DsTone? series4,
    DsTone? series5,
    DsTone? positive,
    DsTone? warning,
    DsTone? danger,
  }) => DsColors(
    canvas: canvas ?? this.canvas,
    card: card ?? this.card,
    raised: raised ?? this.raised,
    selected: selected ?? this.selected,
    track: track ?? this.track,
    borderSubtle: borderSubtle ?? this.borderSubtle,
    fieldBorder: fieldBorder ?? this.fieldBorder,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    sectionTitle: sectionTitle ?? this.sectionTitle,
    snackBackground: snackBackground ?? this.snackBackground,
    snackForeground: snackForeground ?? this.snackForeground,
    snackAction: snackAction ?? this.snackAction,
    brand: brand ?? this.brand,
    series2: series2 ?? this.series2,
    series3: series3 ?? this.series3,
    series4: series4 ?? this.series4,
    series5: series5 ?? this.series5,
    positive: positive ?? this.positive,
    warning: warning ?? this.warning,
    danger: danger ?? this.danger,
  );

  @override
  DsColors lerp(covariant ThemeExtension<DsColors>? other, double t) {
    if (other is! DsColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return DsColors(
      canvas: c(canvas, other.canvas),
      card: c(card, other.card),
      raised: c(raised, other.raised),
      selected: c(selected, other.selected),
      track: c(track, other.track),
      borderSubtle: c(borderSubtle, other.borderSubtle),
      fieldBorder: c(fieldBorder, other.fieldBorder),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      sectionTitle: c(sectionTitle, other.sectionTitle),
      snackBackground: c(snackBackground, other.snackBackground),
      snackForeground: c(snackForeground, other.snackForeground),
      snackAction: c(snackAction, other.snackAction),
      brand: DsTone.lerp(brand, other.brand, t),
      series2: DsTone.lerp(series2, other.series2, t),
      series3: DsTone.lerp(series3, other.series3, t),
      series4: DsTone.lerp(series4, other.series4, t),
      series5: DsTone.lerp(series5, other.series5, t),
      positive: DsTone.lerp(positive, other.positive, t),
      warning: DsTone.lerp(warning, other.warning, t),
      danger: DsTone.lerp(danger, other.danger, t),
    );
  }

  /// `ColorScheme` của Flutter dựng từ các màu trên: nền màn là `surface`, thẻ là `surfaceContainerLow`, nền nổi là
  /// `surfaceContainer`/`surfaceContainerHigh`, rãnh là `surfaceContainerHighest`; không phủ màu theo độ nổi.
  ColorScheme scheme(Brightness brightness) => ColorScheme(
    brightness: brightness,
    primary: brand.text,
    onPrimary: brand.onColor,
    primaryContainer: selected,
    onPrimaryContainer: brand.text,
    secondary: brand.text,
    onSecondary: brand.onColor,
    secondaryContainer: selected,
    onSecondaryContainer: brand.text,
    tertiary: series2.text,
    onTertiary: series2.onColor,
    tertiaryContainer: series2.container,
    onTertiaryContainer: series2.onContainer,
    error: danger.text,
    onError: danger.onColor,
    errorContainer: danger.container,
    onErrorContainer: danger.onContainer,
    surface: canvas,
    onSurface: textPrimary,
    onSurfaceVariant: textSecondary,
    surfaceDim: canvas,
    surfaceBright: raised,
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: raised,
    surfaceContainerHigh: raised,
    surfaceContainerHighest: track,
    outline: fieldBorder,
    outlineVariant: borderSubtle,
    inverseSurface: snackBackground,
    onInverseSurface: snackForeground,
    inversePrimary: snackAction,
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
    surfaceTint: const Color(0x00000000),
  );
}

/// Bảng màu của một app cho hai chế độ.
@immutable
class DsPalette {
  const DsPalette({required this.light, required this.dark});

  final DsColors light;
  final DsColors dark;

  DsColors colors(Brightness b) => b == Brightness.dark ? dark : light;
}

extension DsThemeContext on BuildContext {
  /// Màu riêng của theme hiện tại; theme không khai [DsColors] thì báo lỗi (dựng theme bằng `buildAppTheme`).
  DsColors get dsColors {
    final c = Theme.of(this).extension<DsColors>();
    if (c == null) throw StateError('Theme không có DsColors: dựng theme bằng buildAppTheme');
    return c;
  }
}
