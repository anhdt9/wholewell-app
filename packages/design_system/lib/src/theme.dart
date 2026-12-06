import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Ô nhập viền của Material 3; lời dẫn và lỗi dài thì xuống dòng thay vì bị cắt (chữ lớn).
const _inputTheme = InputDecorationThemeData(border: OutlineInputBorder(), helperMaxLines: 10, errorMaxLines: 5);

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
  inputDecorationTheme: _inputTheme,
  // DropdownMenu không lấy kiểu ô nhập của theme: đặt riêng cùng kiểu.
  dropdownMenuTheme: const DropdownMenuThemeData(inputDecorationTheme: _inputTheme),
  snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  // Dòng danh sách đệm hai đầu bằng nhau (16). Mặc định M3 là đầu 16, cuối 24; chủ dự án thấy mũi tên và công tắc cuối
  // dòng cách mép phải xa hơn lề trái (06/12/2026), nên chọn 16 hai đầu (lệch spec M3 có chủ ý, ghi ở ui-dong-bo).
  listTileTheme: const ListTileThemeData(
    contentPadding: EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.lg),
  ),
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
