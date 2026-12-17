import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'config/app_coordinator.dart';
import 'config/app_locale.dart';
import 'config/bootstrap.dart';
import 'config/dependencies.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/table_cache.dart';
import 'data/services/error_log.dart';
import 'domain/models/app_theme_mode.dart';
import 'platform/perf_probe.dart';
import 'routing/app_router.dart';
import 'ui/design_system/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PerfProbe.start();
  // Lỗi Dart ghi vào tệp log trên máy, app chạy tiếp (rà soát Flutter 08/12/2026, mục 1).
  await installAppErrorLog();
  final app = await bootstrap();
  PerfProbe.mark('run_app');
  runApp(WholeWellApp(app: app));
  unawaited(app.start());
}

/// Điểm vào không giao diện: Android chạy khi bấm "Đã uống" trên thông báo lúc app đã đóng (ADR 0016).
@pragma('vm:entry-point')
Future<void> reminderLogMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await installAppErrorLog();
  await runBackgroundReminderLog();
}

class WholeWellApp extends StatefulWidget {
  final AppBootstrap app;
  const WholeWellApp({super.key, required this.app});

  @override
  State<WholeWellApp> createState() => _WholeWellAppState();
}

class _WholeWellAppState extends State<WholeWellApp> {
  late GoRouter _router;
  late AppCoordinator _coordinator;

  /// Thông báo nổi của app; dữ liệu bị thay (khôi phục, xóa) thì xóa các thông báo cũ.
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  void _clearSnackBars() => _messenger.currentState?.clearSnackBars();

  /// Giao diện người dùng chọn (Tôi → Hiển thị); đổi thì dựng lại app, các cài đặt khác không làm gì.
  late CacheHandle<SettingsData> _settings;
  late ThemeMode _themeMode;

  ThemeMode _readThemeMode() => switch (AppThemeMode.fromStored(_settings.value.uiState[UiStateKeys.themeMode])) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };

  void _onSettings() {
    final mode = _readThemeMode();
    if (mounted && mode != _themeMode) setState(() => _themeMode = mode);
  }

  void _watchSettings() {
    // Bộ nhớ đệm có thể báo ngay trong `watch`, lúc `_settings` chưa gán: bỏ qua, rồi đọc một lần sau đó.
    var ready = false;
    _settings = widget.app.settingsRepository.watch(() {
      if (ready) _onSettings();
    });
    ready = true;
    _themeMode = _readThemeMode();
  }

  /// Router cần `SessionRepository` cho redirect; `AppCoordinator` cần router để mở màn (refactor-plan 3.2).
  void _buildRouterAndCoordinator() {
    _router = buildAppRouter(session: widget.app.sessionRepository, navigatorKey: GlobalKey<NavigatorState>());
    _coordinator = AppCoordinator.forApp(widget.app, _router)..start();
    _coordinator.journalReplaced.addListener(_clearSnackBars);
  }

  void _disposeRouterAndCoordinator() {
    _coordinator.journalReplaced.removeListener(_clearSnackBars);
    _coordinator.dispose();
    _router.dispose();
  }

  @override
  void initState() {
    super.initState();
    _buildRouterAndCoordinator();
    _watchSettings();
  }

  @override
  void didUpdateWidget(WholeWellApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.app, widget.app)) return;
    // App thật không đổi `AppBootstrap`; test dựng lại app với phụ thuộc khác.
    _disposeRouterAndCoordinator();
    _buildRouterAndCoordinator();
    _settings.cancel();
    _watchSettings();
  }

  @override
  void dispose() {
    _settings.cancel();
    _disposeRouterAndCoordinator();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDependencies(
    app: widget.app,
    coordinator: _coordinator,
    child: MaterialApp.router(
      title: 'WholeWell',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      theme: buildWholeWellTheme(Brightness.light),
      darkTheme: buildWholeWellTheme(Brightness.dark),
      themeMode: _themeMode,
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: _router,
      // Màn rộng (máy tính bảng, xoay ngang): app nằm giữa, rộng tối đa 600 dp (đặc tả wide-screen).
      builder: (context, child) => ContentWidthLimit(child: child ?? const SizedBox.shrink()),
    ),
  );
}
