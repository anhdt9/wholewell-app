/// Điều hướng gốc bằng `go_router` (ADR 0004, refactor-plan 3.2, PR 5c): màn gốc do trạng thái phiên quyết định
/// (redirect theo `SessionRepository`). Màn con vẫn mở bằng `Navigator.push` tới khi chuyển ở GĐ6; thao tác từ
/// thông báo mở màn qua router ở PR 5d.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories/session_repository.dart';
import '../ui/data_status_screen.dart';
import '../ui/home_screen.dart';
import '../ui/onboarding_flow.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const welcome = '/welcome';
  static const upgradeConsent = '/upgrade-consent';
  static const bodyProfile = '/body-profile';

  /// Màn trạng thái CSDL (đang mở, chờ mở khóa máy, không mở được…): `/status/<DataStatus.name>`.
  static String status(DataStatus s) => '/status/${s.name}';
}

/// Màn gốc theo trạng thái phiên (giữ đúng bảng chọn màn của `main.dart` trước PR 5c).
String rootLocationFor(DataStatus status, SessionStage stage) => switch (status) {
  DataStatus.welcome => AppRoutes.welcome,
  DataStatus.ready => switch (stage) {
    SessionStage.welcome => AppRoutes.welcome,
    SessionStage.upgradeRequired => AppRoutes.upgradeConsent,
    SessionStage.onboardingBodyProfile => AppRoutes.bodyProfile,
    SessionStage.ready => AppRoutes.home,
  },
  final s => AppRoutes.status(s),
};

/// Router của app. Phiên đổi (`refreshListenable`) thì tự chuyển màn gốc.
GoRouter buildAppRouter({required SessionRepository session, GlobalKey<NavigatorState>? navigatorKey}) {
  String target() => rootLocationFor(session.status, session.stage);
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: target(),
    refreshListenable: session,
    redirect: (_, state) {
      final t = target();
      return state.matchedLocation == t ? null : t;
    },
    routes: [
      GoRoute(path: AppRoutes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(path: AppRoutes.welcome, builder: (_, _) => const OnboardingFlow()),
      GoRoute(path: AppRoutes.upgradeConsent, builder: (_, _) => const UpgradeConsentFlow()),
      GoRoute(path: AppRoutes.bodyProfile, builder: (_, _) => const OnboardingBodyProfileScreen()),
      GoRoute(
        path: '/status/:status',
        builder: (_, state) => DataStatusScreen(status: DataStatus.values.byName(state.pathParameters['status']!)),
      ),
    ],
  );
}
