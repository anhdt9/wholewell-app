/// Bảng màu và theme của WholeWell, dựng trên package `design_system` (refactor-plan 3.1, PR 3b).
///
/// Màu của WholeWell chỉ nằm ở [WholeWellPalette]; `design_system` chỉ có vai trò màu chung ([DsColors]).
/// [WholeWellColors] đặt tên miền (nguồn thức ăn, bổ sung, tỷ lệ chất…) lên các vai trò đó.
library;

import 'package:design_system/design_system.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

export 'package:design_system/design_system.dart';
export 'package:lucide_icons_flutter/lucide_icons.dart';

abstract final class WholeWellPalette {
  static const light = DsColors(
    scaffoldBackground: Color(0xFFF7F9F8),
    cardSurface: Color(0xFFFFFFFF),
    subtleSurface: Color(0xFFEFF3F1),
    outlineSubtle: Color(0xFFDCE3DF),
    series1: Color(0xFF1B6B5C),
    series2: Color(0xFF3B67B0),
    series3: Color(0xFFB07B27),
    positive: Color(0xFF1F7A52),
    muted: Color(0xFF6F7C77),
    warningContainer: Color(0xFFFFF4E0),
    onWarningContainer: Color(0xFF5E3A00),
    warningBorder: Color(0xFFE6B86A),
    danger: Color(0xFFC62828),
  );

  static const dark = DsColors(
    scaffoldBackground: Color(0xFF111413),
    cardSurface: Color(0xFF1A1F1D),
    subtleSurface: Color(0xFF222825),
    outlineSubtle: Color(0xFF2D3532),
    series1: Color(0xFF5FD4BE),
    series2: Color(0xFF8AB4F8),
    series3: Color(0xFFE3B463),
    positive: Color(0xFF6CD49E),
    muted: Color(0xFF8E9B96),
    warningContainer: Color(0xFF3A2B12),
    onWarningContainer: Color(0xFFFFDCA8),
    warningBorder: Color(0xFF8A6424),
    danger: Color(0xFFFF5449),
  );

  static const palette = DsPalette(light: light, dark: dark, seedLight: Color(0xFF1B6B5C), seedDark: Color(0xFF5FD4BE));
}

/// Tên vai trò màu riêng của WholeWell trên [DsColors] (giữ nguyên tên dùng trong app).
@immutable
class WholeWellColors {
  const WholeWellColors(this.ds);
  final DsColors ds;

  static const light = WholeWellColors(WholeWellPalette.light);
  static const dark = WholeWellColors(WholeWellPalette.dark);

  Color get scaffoldBackground => ds.scaffoldBackground;
  Color get cardSurface => ds.cardSurface;
  Color get subtleSurface => ds.subtleSurface;
  Color get outlineSubtle => ds.outlineSubtle;
  Color get foodSource => ds.series1;
  Color get supplementSource => ds.series2;
  Color get macroProtein => ds.series1;
  Color get macroFat => ds.series3;
  Color get macroCarb => ds.series2;
  Color get inRange => ds.positive;
  Color get belowTarget => ds.muted;
  Color get warningContainer => ds.warningContainer;
  Color get onWarningContainer => ds.onWarningContainer;
  Color get warningBorder => ds.warningBorder;
  Color get danger => ds.danger;
}

extension WholeWellThemeContext on BuildContext {
  WholeWellColors get wwColors =>
      WholeWellColors(Theme.of(this).extension<DsColors>() ?? WholeWellPalette.palette.of(Theme.of(this).brightness));
}

/// [ThemeData] Material 3 của WholeWell cho chế độ sáng và tối.
ThemeData buildWholeWellTheme(Brightness brightness) =>
    buildAppTheme(brightness: brightness, palette: WholeWellPalette.palette, fontFamily: 'BeVietnamPro');

/// Tên biểu tượng chung tham chiếu từ Lucide (đảm bảo bundle offline).
typedef AppIcons = LucideIcons;
