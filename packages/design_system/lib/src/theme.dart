import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'icons.dart';
import 'tokens.dart';

const _transparent = Color(0x00000000);

/// Thang chữ (thiết kế dai-tu-giao-dien, mục Chữ): cỡ / dòng / độ đậm. Dòng cao chừng 1,4 lần chữ vì dấu tiếng Việt
/// chồng nhau cần chỗ. Màu để theme đặt (chữ chính); thành phần tự tô chữ phụ khi cần.
TextStyle _style(double size, double line, FontWeight weight) =>
    TextStyle(fontSize: size, height: line / size, fontWeight: weight, letterSpacing: 0);

final _textTheme = TextTheme(
  displayLarge: _style(36, 44, FontWeight.w700),
  displayMedium: _style(32, 40, FontWeight.w700),
  // Số nổi bật.
  displaySmall: _style(28, 34, FontWeight.w700),
  headlineLarge: _style(26, 32, FontWeight.w700),
  headlineMedium: _style(24, 30, FontWeight.w700),
  // Tiêu đề trang tab.
  headlineSmall: _style(22, 28, FontWeight.w700),
  // Tên trong thân (món, sản phẩm, chất).
  titleLarge: _style(20, 26, FontWeight.w700),
  // Tiêu đề thanh trang con, bảng đáy, hộp thoại.
  titleMedium: _style(17, 24, FontWeight.w600),
  // Tiêu đề thẻ, số trong dòng.
  titleSmall: _style(15, 22, FontWeight.w600),
  // Đoạn văn, chữ trong ô nhập (tên dòng: cùng cỡ, đậm 500, đặt ở theme dòng).
  bodyLarge: _style(15, 22, FontWeight.w400),
  // Dòng phụ, mô tả.
  bodyMedium: _style(13, 18, FontWeight.w400),
  // Chú thích, nguồn, chữ giúp.
  bodySmall: _style(12, 16, FontWeight.w400),
  // Nút.
  labelLarge: _style(14, 20, FontWeight.w600),
  // Tiêu đề nhóm.
  labelMedium: _style(13, 18, FontWeight.w600),
  // Nhãn trạng thái, nhãn tab, chữ trục biểu đồ.
  labelSmall: _style(11, 14, FontWeight.w600),
);

/// Chuyển màn: giữ hiệu ứng mặc định của từng nền tảng, nhưng trên Android không chụp ảnh màn mới.
///
/// Mặc định Material chụp khung hình đầu của màn mới rồi trượt tấm ảnh đó tới hết hiệu ứng (450 ms). Màn nào đọc dữ liệu
/// xong sau khung đầu thì người dùng thấy màn trống gần nửa giây dù dữ liệu đã có sau vài chục ms.
final _pageTransitions = PageTransitionsTheme(
  builders: {
    ...const PageTransitionsTheme().builders,
    TargetPlatform.android: const PredictiveBackPageTransitionsBuilder(allowSnapshotting: false),
  },
);

/// Tạo [ThemeData] mật độ cao cho chế độ [brightness] từ bảng màu [palette] của app (thiết kế dai-tu-giao-dien; bỏ
/// khuôn Material 3 theo quyết định chủ dự án 10/12/2026).
///
/// Màu, thang chữ, cỡ và bo góc của mọi thành phần Flutter lấy từ token ([AppSpacing], [AppRadius], [AppSize]): vùng
/// chạm không đệm lên 48 dp, nút cao 40, ô nhập 44, dòng danh sách gọn (một hàng 40, hai hàng 56), thẻ bo 20 có viền
/// mờ, không đổ bóng, không phủ màu theo độ nổi. [extensions] thêm ThemeExtension riêng của app.
ThemeData buildAppTheme({
  required Brightness brightness,
  required DsPalette palette,
  String? fontFamily,
  Iterable<ThemeExtension<dynamic>> extensions = const [],
}) {
  final ds = palette.colors(brightness);
  final cs = ds.scheme(brightness);
  final base = ThemeData(
    colorScheme: cs,
    fontFamily: fontFamily,
    textTheme: _textTheme,
    scaffoldBackgroundColor: ds.canvas,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: _pageTransitions,
    extensions: [ds, ...extensions],
  );
  final t = base.textTheme;

  // Ô nhập cao [AppSize.field]: đệm dọc lấy phần còn lại sau một dòng chữ.
  final fieldLine = (t.bodyLarge?.fontSize ?? 15) * (t.bodyLarge?.height ?? 22 / 15);
  final fieldPadding = EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: (AppSize.field - fieldLine) / 2);
  OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: AppRadius.fieldRadius,
    borderSide: BorderSide(color: color, width: width),
  );
  final inputTheme = InputDecorationThemeData(
    filled: true,
    fillColor: ds.card,
    isDense: true,
    contentPadding: fieldPadding,
    border: outline(ds.fieldBorder),
    enabledBorder: outline(ds.fieldBorder),
    disabledBorder: outline(ds.fieldBorder.withValues(alpha: 0.38)),
    focusedBorder: outline(cs.primary, 2),
    errorBorder: outline(cs.error, 2),
    focusedErrorBorder: outline(cs.error, 2),
    // Mặc định 48 làm ô có biểu tượng ở đuôi (danh sách thả, xóa chữ) cao hơn ô thường.
    prefixIconConstraints: const BoxConstraints(minWidth: AppSize.iconButton, minHeight: AppSize.iconButton),
    suffixIconConstraints: const BoxConstraints(minWidth: AppSize.iconButton, minHeight: AppSize.iconButton),
    // Lời dẫn và lỗi dài thì xuống dòng thay vì bị cắt (chữ lớn).
    helperMaxLines: 10,
    errorMaxLines: 5,
  );

  final outlineSide = WidgetStateProperty.resolveWith<BorderSide>(
    (states) => BorderSide(
      color: states.contains(WidgetState.disabled) ? ds.fieldBorder.withValues(alpha: 0.38) : ds.fieldBorder,
    ),
  );

  // Biểu tượng ở thanh trên lớn hơn trong thân một bậc.
  final barIcons = IconThemeData(size: AppSize.barIcon, color: ds.textPrimary);

  return base.copyWith(
    iconTheme: IconThemeData(size: AppSize.icon, color: ds.textPrimary),
    appBarTheme: AppBarTheme(
      // Không đổi màu, không đổ bóng khi cuộn: `DsAppBar` hiện vạch 1 px ở đáy thanh.
      backgroundColor: ds.canvas,
      foregroundColor: ds.textPrimary,
      surfaceTintColor: _transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: AppSize.appBar,
      iconTheme: barIcons,
      actionsIconTheme: barIcons,
      // Biểu tượng của nút cuối thanh thẳng lề 16.
      actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.lg - AppSize.barIconInset),
      titleTextStyle: t.titleMedium?.copyWith(color: ds.textPrimary),
    ),
    cardTheme: CardThemeData(
      color: ds.card,
      surfaceTintColor: _transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardRadius,
        side: BorderSide(color: ds.borderSubtle),
      ),
    ),
    // Dòng danh sách gọn: hai hàng cao 56 (Material 3: 72), một hàng tối thiểu 40; đệm hai đầu 16 như lề màn.
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.lg),
      horizontalTitleGap: AppSize.rowGap,
      minVerticalPadding: AppSpacing.sm,
      visualDensity: const VisualDensity(vertical: VisualDensity.minimumDensity),
      titleTextStyle: t.bodyLarge?.copyWith(fontWeight: FontWeight.w500, color: ds.textPrimary),
      subtitleTextStyle: t.bodyMedium?.copyWith(color: ds.textSecondary),
      // Đuôi dòng mặc định là giá trị phụ (13/18 chữ phụ): hai dòng (giờ, kcal) vừa dòng hai hàng.
      leadingAndTrailingTextStyle: t.bodyMedium?.copyWith(color: ds.textSecondary),
      iconColor: ds.textSecondary,
    ),
    dividerTheme: DividerThemeData(color: ds.borderSubtle, thickness: 1),
    // Nút không đặt đệm ngang: giữ đệm tự thu theo cỡ chữ của Flutter (24 ở chữ 100%, 12 ở 200%; nút chữ 12 → 8), để
    // nhãn không xuống dòng ở chữ 200%.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, AppSize.button),
        shape: const StadiumBorder(),
        textStyle: t.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, AppSize.button),
        shape: const StadiumBorder(),
        foregroundColor: ds.textPrimary,
        textStyle: t.labelLarge,
      ).copyWith(side: outlineSide),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, AppSize.textButton),
        shape: const StadiumBorder(),
        textStyle: t.labelLarge,
      ),
    ),
    // Nút biểu tượng 36 dp, vùng chạm bằng phần nhìn thấy; đệm nhỏ để biểu tượng 20 hay 22 thì nút vẫn 36.
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        iconSize: AppSize.icon,
        minimumSize: const Size.square(AppSize.iconButton),
        padding: const EdgeInsets.all(AppSpacing.xs),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.primary,
      foregroundColor: cs.onPrimary,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      // Nút có chữ cũng tròn hết như mọi nút.
      shape: const StadiumBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      selectedIcon: const Icon(AppIcons.check),
      style: SegmentedButton.styleFrom(visualDensity: const VisualDensity(vertical: -1), textStyle: t.labelMedium),
    ),
    chipTheme: ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: ds.borderSubtle)),
      labelStyle: t.labelMedium,
    ),
    checkboxTheme: const CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppSpacing.xs))),
    ),
    inputDecorationTheme: inputTheme,
    // DropdownMenu không lấy kiểu ô nhập của theme: đặt riêng cùng kiểu.
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: inputTheme,
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(ds.raised),
        surfaceTintColor: const WidgetStatePropertyAll(_transparent),
        shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadius.fieldRadius)),
      ),
    ),
    // Dòng menu cao 40 (danh sách thả, menu ba chấm).
    menuButtonTheme: MenuButtonThemeData(
      style: MenuItemButton.styleFrom(
        minimumSize: const Size(48, AppSize.row),
        textStyle: t.bodyLarge,
        foregroundColor: ds.textPrimary,
        iconColor: ds.textSecondary,
        iconSize: AppSize.icon,
        visualDensity: VisualDensity.standard,
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(ds.raised),
        surfaceTintColor: const WidgetStatePropertyAll(_transparent),
        shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadius.fieldRadius)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: ds.raised,
      surfaceTintColor: _transparent,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.fieldRadius),
    ),
    searchBarTheme: SearchBarThemeData(
      backgroundColor: WidgetStatePropertyAll(ds.card),
      surfaceTintColor: const WidgetStatePropertyAll(_transparent),
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(StadiumBorder(side: BorderSide(color: ds.borderSubtle))),
      constraints: const BoxConstraints(minHeight: AppSize.field),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppSpacing.md)),
      textStyle: WidgetStatePropertyAll(t.bodyLarge?.copyWith(color: ds.textPrimary)),
      hintStyle: WidgetStatePropertyAll(t.bodyLarge?.copyWith(color: ds.textSecondary)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ds.raised,
      surfaceTintColor: _transparent,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetRadius),
      titleTextStyle: t.titleMedium?.copyWith(color: ds.textPrimary),
      contentTextStyle: t.bodyLarge?.copyWith(color: ds.textSecondary),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: ds.raised,
      modalBackgroundColor: ds.raised,
      surfaceTintColor: _transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      dragHandleColor: ds.textSecondary,
      dragHandleSize: const Size(AppSpacing.xxl, AppSpacing.xs),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ds.snackBackground,
      contentTextStyle: t.labelLarge?.copyWith(fontWeight: FontWeight.w400, color: ds.snackForeground),
      actionTextColor: ds.snackAction,
      closeIconColor: ds.snackForeground,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.fieldRadius),
      // Lề 16, cách thanh tab hay nút ghim đáy 8.
      insetPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.sm),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: ds.raised,
      surfaceTintColor: _transparent,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetRadius),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: ds.raised,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetRadius),
    ),
    // Vòng quay 24, nét 3 (thiết kế dai-tu-giao-dien).
    progressIndicatorTheme: ProgressIndicatorThemeData(
      // Kiểu tiến trình mới; cờ cũ của Flutter vẫn bật mặc định.
      // ignore: deprecated_member_use
      year2023: false,
      linearTrackColor: ds.track,
      strokeWidth: 3,
      constraints: const BoxConstraints.tightFor(width: AppSize.spinner, height: AppSize.spinner),
      circularTrackPadding: EdgeInsets.zero,
    ),
    // Nút quay lại, đóng do Flutter tự dựng cũng dùng biểu tượng của app.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(AppIcons.back),
      closeButtonIconBuilder: (_) => const Icon(AppIcons.close),
    ),
  );
}
