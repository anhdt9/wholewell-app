/// Màu và theme của WholeWell, dựng trên package `design_system` (đặc tả ui-dong-bo).
///
/// WholeWell chỉ chọn màu gốc ([WholeWellPalette]); bảng màu, hình dạng, kích thước, kiểu chữ theo Material 3.
/// [WholeWellColors] đặt tên miền (nguồn thức ăn, bổ sung, tỷ lệ chất, cảnh báo) lên vai trò màu của theme.
library;

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

export 'package:design_system/design_system.dart';
export 'package:material_symbols_icons/symbols.dart';

/// Màu gốc của WholeWell: một hạt teal cho cả bảng Material 3; màu riêng cho nguồn, chuỗi dữ liệu và trạng thái.
abstract final class WholeWellPalette {
  static const palette = DsPalette(
    seed: Color(0xFF1B6B5C),
    series2: Color(0xFF3B67B0),
    series3: Color(0xFF9A6A1C),
    positive: Color(0xFF1F7A52),
    warning: Color(0xFFB26A00),
  );
}

/// Tên màu theo miền của WholeWell trên vai trò màu của theme. Vượt giới hạn, xóa dùng `ColorScheme.error`.
@immutable
class WholeWellColors {
  const WholeWellColors(this.scheme, this.ds);
  final ColorScheme scheme;
  final DsColors ds;

  Color get foodSource => scheme.primary;
  Color get supplementSource => ds.series2.color;
  Color get macroProtein => scheme.primary;
  Color get macroFat => ds.series3.color;
  Color get macroCarb => ds.series2.color;
  Color get inRange => ds.positive.color;
  Color get onInRange => ds.positive.onColor;
  Color get belowTarget => scheme.onSurfaceVariant;

  /// Cảnh báo (hổ phách): biểu tượng, mũi tên, vạch giới hạn, thanh "sắp hết"; chữ trên màu đó.
  Color get warning => ds.warning.color;
  Color get onWarning => ds.warning.onColor;

  /// Nền thẻ cảnh báo và chữ trên nền đó.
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

/// [ThemeData] Material 3 của WholeWell cho chế độ sáng và tối.
ThemeData buildWholeWellTheme(Brightness brightness) =>
    buildAppTheme(brightness: brightness, palette: WholeWellPalette.palette, fontFamily: 'BeVietnamPro');
