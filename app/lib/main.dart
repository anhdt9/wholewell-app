import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'config/app_coordinator.dart';
import 'config/app_locale.dart';
import 'config/bootstrap.dart';
import 'config/dependencies.dart';
import 'platform/perf_probe.dart';
import 'routing/app_router.dart';
import 'ui/design_system/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PerfProbe.start();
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

  /// Router cần `SessionRepository` cho redirect; `AppCoordinator` cần router để mở màn (refactor-plan 3.2).
  void _buildRouterAndCoordinator() {
    _router = buildAppRouter(session: widget.app.sessionRepository, navigatorKey: GlobalKey<NavigatorState>());
    _coordinator = AppCoordinator.forApp(widget.app, _router)..start();
  }

  void _disposeRouterAndCoordinator() {
    _coordinator.dispose();
    _router.dispose();
  }

  @override
  void initState() {
    super.initState();
    _buildRouterAndCoordinator();
  }

  @override
  void didUpdateWidget(WholeWellApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.app, widget.app)) return;
    // App thật không đổi `AppBootstrap`; test dựng lại app với phụ thuộc khác.
    _disposeRouterAndCoordinator();
    _buildRouterAndCoordinator();
  }

  @override
  void dispose() {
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
      theme: buildWholeWellTheme(Brightness.light),
      darkTheme: buildWholeWellTheme(Brightness.dark),
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: _router,
    ),
  );
}
