import 'package:material_ui/material_ui.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Tạo [ThemeData] Material 3 cho chế độ [brightness] từ bảng màu [palette] của app (ADR 0001, PR 3b).
/// [extensions] thêm ThemeExtension riêng của app.
ThemeData buildAppTheme({
  required Brightness brightness,
  required DsPalette palette,
  String? fontFamily,
  Iterable<ThemeExtension<dynamic>> extensions = const [],
}) {
  final isDark = brightness == Brightness.dark;
  final ww = palette.of(brightness);
  final seed = isDark ? palette.seedDark : palette.seedLight;

  final baseScheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  final colorScheme = baseScheme.copyWith(
    surface: ww.cardSurface,
    surfaceContainerLowest: ww.cardSurface,
    surfaceContainerLow: ww.scaffoldBackground,
    surfaceContainer: ww.subtleSurface,
    outlineVariant: ww.outlineSubtle,
  );

  final baseTheme = ThemeData(
    colorScheme: colorScheme,
    brightness: brightness,
    useMaterial3: true,
    fontFamily: fontFamily,
  );

  return baseTheme.copyWith(
    scaffoldBackgroundColor: ww.scaffoldBackground,
    appBarTheme: AppBarTheme(
      backgroundColor: ww.scaffoldBackground,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: baseTheme.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: ww.cardSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardRadius,
        side: BorderSide(color: ww.outlineSubtle),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.controlRadius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        side: BorderSide(color: ww.outlineSubtle),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.controlRadius),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? ww.subtleSurface : ww.cardSurface,
      border: OutlineInputBorder(
        borderRadius: AppRadius.controlRadius,
        borderSide: BorderSide(color: ww.outlineSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.controlRadius,
        borderSide: BorderSide(color: ww.outlineSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.controlRadius,
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),
    chipTheme: baseTheme.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: ww.outlineSubtle),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: ww.cardSurface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTopRadius),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: ww.cardSurface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colorScheme.primaryContainer,
      elevation: 0,
    ),
    dividerTheme: DividerThemeData(color: ww.outlineSubtle, thickness: 1, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    iconTheme: IconThemeData(color: colorScheme.onSurfaceVariant, size: 20),
    extensions: [ww, ...extensions],
  );
}
