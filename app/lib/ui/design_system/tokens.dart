/// Màu và theme của WholeWell, dựng trên package `design_system` (thiết kế dai-tu-giao-dien).
///
/// WholeWell chọn bảng màu ([WholeWellPalette]); theme mật độ cao, thang chữ, cỡ, bo góc lấy từ token của
/// `design_system`. [WholeWellColors] đặt tên miền (nguồn thức ăn, bổ sung, tỷ lệ chất, cảnh báo) lên màu của theme.
library;

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

export 'package:design_system/design_system.dart';

/// Bảng màu của WholeWell (thiết kế dai-tu-giao-dien, mục Màu; tương phản tính ngày 10/12/2026). Chế độ sáng: chữ và
/// biểu tượng dùng tông đậm (`text`), thanh và biểu đồ dùng tông thường (`color`); nền nhạt 8% (sáng), 14% (tối).
abstract final class WholeWellPalette {
  static const palette = DsPalette(light: _light, dark: _dark);

  static const _white = Color(0xFFFFFFFF);
  static const _ink = Color(0xFF0B0E0D);

  static const _light = DsColors(
    canvas: Color(0xFFF4F6F5),
    card: _white,
    raised: _white,
    selected: Color(0xFFE0F1EA),
    track: Color(0xFFEDF0EE),
    borderSubtle: Color(0x0F000000),
    fieldBorder: Color(0xFF5E6B66),
    textPrimary: Color(0xFF111815),
    textSecondary: Color(0xFF52605B),
    sectionTitle: Color(0xFF52665E),
    snackBackground: Color(0xFF1E2623),
    snackForeground: Color(0xFFF2F5F3),
    snackAction: Color(0xFF34D399),
    brand: DsTone(
      color: Color(0xFF059669),
      text: Color(0xFF047857),
      onColor: _white,
      container: Color(0xFFEBF7F3),
      onContainer: Color(0xFF047857),
    ),
    // Bổ sung.
    series2: DsTone(
      color: Color(0xFF2563EB),
      text: Color(0xFF2563EB),
      onColor: _white,
      container: Color(0xFFEEF3FD),
      onContainer: Color(0xFF2563EB),
    ),
    // Năng lượng.
    series3: DsTone(
      color: Color(0xFFEA580C),
      text: Color(0xFFC2410C),
      onColor: _white,
      container: Color(0xFFFDF2EC),
      onContainer: Color(0xFFC2410C),
    ),
    // Nước.
    series4: DsTone(
      color: Color(0xFF0284C7),
      text: Color(0xFF0369A1),
      onColor: _white,
      container: Color(0xFFEBF5FB),
      onContainer: Color(0xFF0369A1),
    ),
    // Tập luyện.
    series5: DsTone(
      color: Color(0xFFE11D48),
      text: Color(0xFFBE123C),
      onColor: _white,
      container: Color(0xFFFDEDF0),
      onContainer: Color(0xFFBE123C),
    ),
    positive: DsTone(
      color: Color(0xFF059669),
      text: Color(0xFF047857),
      onColor: _white,
      container: Color(0xFFEBF7F3),
      onContainer: Color(0xFF047857),
    ),
    warning: DsTone(
      color: Color(0xFFD97706),
      text: Color(0xFFB45309),
      onColor: _white,
      container: Color(0xFFFCF4EB),
      onContainer: Color(0xFFB45309),
    ),
    danger: DsTone(
      color: Color(0xFFDC2626),
      text: Color(0xFFB91C1C),
      onColor: _white,
      container: Color(0xFFFCEEEE),
      onContainer: Color(0xFFB91C1C),
    ),
  );

  static const _dark = DsColors(
    canvas: _ink,
    card: Color(0xFF151B19),
    raised: Color(0xFF1E2623),
    selected: Color(0xFF1F4236),
    track: Color(0xFF262C2A),
    borderSubtle: Color(0x12FFFFFF),
    fieldBorder: Color(0xFF8E9B95),
    textPrimary: Color(0xFFF2F5F3),
    textSecondary: Color(0xFF96A39D),
    sectionTitle: Color(0xFF8FA89E),
    snackBackground: Color(0xFFF2F5F3),
    snackForeground: Color(0xFF111815),
    snackAction: Color(0xFF047857),
    brand: DsTone(
      color: Color(0xFF34D399),
      text: Color(0xFF34D399),
      onColor: _ink,
      container: Color(0xFF19352B),
      onContainer: Color(0xFF34D399),
    ),
    series2: DsTone(
      color: Color(0xFF60A5FA),
      text: Color(0xFF60A5FA),
      onColor: _ink,
      container: Color(0xFF202E38),
      onContainer: Color(0xFF60A5FA),
    ),
    series3: DsTone(
      color: Color(0xFFFB923C),
      text: Color(0xFFFB923C),
      onColor: _ink,
      container: Color(0xFF352C1E),
      onContainer: Color(0xFFFB923C),
    ),
    series4: DsTone(
      color: Color(0xFF38BDF8),
      text: Color(0xFF38BDF8),
      onColor: _ink,
      container: Color(0xFF1A3238),
      onContainer: Color(0xFF38BDF8),
    ),
    series5: DsTone(
      color: Color(0xFFFB7185),
      text: Color(0xFFFB7185),
      onColor: _ink,
      container: Color(0xFF352728),
      onContainer: Color(0xFFFB7185),
    ),
    positive: DsTone(
      color: Color(0xFF34D399),
      text: Color(0xFF34D399),
      onColor: _ink,
      container: Color(0xFF19352B),
      onContainer: Color(0xFF34D399),
    ),
    warning: DsTone(
      color: Color(0xFFFBBF24),
      text: Color(0xFFFBBF24),
      onColor: _ink,
      container: Color(0xFF35321B),
      onContainer: Color(0xFFFBBF24),
    ),
    danger: DsTone(
      color: Color(0xFFF87171),
      text: Color(0xFFF87171),
      onColor: _ink,
      container: Color(0xFF352725),
      onContainer: Color(0xFFF87171),
    ),
  );
}

/// Tên màu theo miền của WholeWell trên màu của theme. Vượt giới hạn, xóa dùng `ColorScheme.error`.
@immutable
class WholeWellColors {
  const WholeWellColors(this.scheme, this.ds);
  final ColorScheme scheme;
  final DsColors ds;

  /// Phần thực phẩm của thanh, biểu đồ.
  Color get foodSource => ds.brand.color;

  /// Phần bổ sung của thanh, biểu đồ.
  Color get supplementSource => ds.series2.color;
  Color get macroProtein => ds.brand.color;
  Color get macroFat => ds.series3.color;
  Color get macroCarb => ds.series2.color;

  /// Phần cồn của thanh năng lượng: xám trung tính, không phải màu cảnh báo.
  Color get macroAlcohol => ds.textSecondary;

  /// Nước, năng lượng, tập luyện (ô biểu tượng, thẻ, biểu đồ theo trụ cột).
  DsTone get water => ds.series4;
  DsTone get energy => ds.series3;
  DsTone get exercise => ds.series5;

  /// Trong khoảng: biểu tượng, chữ.
  Color get inRange => ds.positive.text;

  /// Chú ý (hổ phách): biểu tượng, mũi tên, vạch, thanh "sắp hết", chữ; chữ trên nền màu đó.
  Color get warning => ds.warning.text;
  Color get onWarning => ds.warning.onColor;

  /// Nền thẻ chú ý và chữ trên nền đó.
  Color get warningContainer => ds.warning.container;
  Color get onWarningContainer => ds.warning.onContainer;
}

extension WholeWellThemeContext on BuildContext {
  WholeWellColors get wwColors {
    final theme = Theme.of(this);
    return WholeWellColors(
      theme.colorScheme,
      theme.extension<DsColors>() ?? WholeWellPalette.palette.colors(theme.brightness),
    );
  }
}

/// [ThemeData] mật độ cao của WholeWell cho chế độ sáng và tối.
ThemeData buildWholeWellTheme(Brightness brightness) =>
    buildAppTheme(brightness: brightness, palette: WholeWellPalette.palette, fontFamily: 'BeVietnamPro');
