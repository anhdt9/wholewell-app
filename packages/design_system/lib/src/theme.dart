import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';

/// Tạo [ThemeData] Material 3 cho chế độ [brightness] từ màu gốc [palette] của app (ADR 0001, PR 3b).
///
/// Hình dạng, kích thước, kiểu chữ, màu của thành phần theo mặc định Material 3 (đặc tả ui-dong-bo): theme chỉ đặt
/// bảng màu, phông, biểu tượng và chọn biến thể M3 (ô nhập viền, thông báo nhỏ nổi, tiến trình bản mới).
/// [extensions] thêm ThemeExtension riêng của app.
ThemeData buildAppTheme({
  required Brightness brightness,
  required DsPalette palette,
  String? fontFamily,
  Iterable<ThemeExtension<dynamic>> extensions = const [],
}) => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: palette.seed, brightness: brightness),
  fontFamily: fontFamily,
  inputDecorationTheme: const InputDecorationThemeData(border: OutlineInputBorder()),
  snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  // Bản tiến trình mới nhất của Material 3 (cập nhật 12/2023), cờ cũ của Flutter vẫn bật mặc định.
  // ignore: deprecated_member_use
  progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
  segmentedButtonTheme: const SegmentedButtonThemeData(selectedIcon: Icon(Symbols.check)),
  // Nút quay lại, đóng do Flutter tự dựng cũng dùng Material Symbols.
  actionIconTheme: ActionIconThemeData(
    backButtonIconBuilder: (_) => const Icon(Symbols.arrow_back),
    closeButtonIconBuilder: (_) => const Icon(Symbols.close),
  ),
  extensions: [palette.colors(brightness), ...extensions],
);
