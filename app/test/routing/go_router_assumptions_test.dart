// Giả định của go_router (thử ở PR 5b; refactor-plan mục 3.2, ADR 4, 11): giữ làm test canh khi áp dụng ở PR 5c.
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// ViewModel giả: đếm số lần được tạo.
class _Vm extends ChangeNotifier {
  _Vm(this.id) {
    created++;
  }
  static int created = 0;
  final String id;
}

Widget _app(GoRouter router) => MaterialApp.router(
  routerConfig: router,
  locale: const Locale('vi'),
  supportedLocales: const [Locale('vi')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
);

void main() {
  setUp(() => _Vm.created = 0);

  testWidgets('GlobalMaterialLocalizations của material_ui: chữ của bộ chọn ngày bằng tiếng Việt', (tester) async {
    late BuildContext ctx;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) {
            ctx = context;
            return const Scaffold(body: Text('home'));
          },
        ),
      ],
    );
    await tester.pumpWidget(_app(router));
    expect(MaterialLocalizations.of(ctx).cancelButtonLabel, 'Huỷ');
    showDatePicker(
      context: ctx,
      firstDate: DateTime(2026),
      lastDate: DateTime(2027),
      initialDate: DateTime(2026, 11, 29),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chọn ngày'), findsOneWidget);
    expect(find.text('Huỷ'), findsOneWidget);
  });

  testWidgets('builder của route chạy lại (refreshListenable bắn) không tạo ViewModel mới', (tester) async {
    final refresh = ValueNotifier(0);
    addTearDown(refresh.dispose);
    var builds = 0;
    final router = GoRouter(
      refreshListenable: refresh,
      redirect: (_, _) => null,
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) {
            builds++;
            return ChangeNotifierProvider(
              create: (_) => _Vm('home'),
              builder: (context, _) => Text('vm ${context.read<_Vm>().id}'),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router));
    final before = builds;
    refresh.value++;
    await tester.pumpAndSettle();
    // Cùng route, đổi tham số query: go_router chạy lại builder trên cùng trang.
    router.go('/?tab=2');
    await tester.pumpAndSettle();
    // Dựng lại cả app (vd. đổi theme sáng/tối).
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(builds, greaterThan(before), reason: 'builder của route có chạy lại');
    expect(_Vm.created, 1, reason: 'create của provider chỉ chạy một lần');
  });

  for (final withKey in [true, false]) {
    testWidgets('route có tham số ${withKey ? "có" : "không có"} ValueKey: đổi tham số '
        '${withKey ? "tạo" : "KHÔNG tạo"} ViewModel mới', (tester) async {
      final router = GoRouter(
        initialLocation: '/product/1',
        routes: [
          GoRoute(
            path: '/product/:id',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return ChangeNotifierProvider(
                key: withKey ? ValueKey(id) : null,
                create: (_) => _Vm(id),
                builder: (context, _) => Text('vm ${context.read<_Vm>().id}'),
              );
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(router));
      expect(find.text('vm 1'), findsOneWidget);
      router.go('/product/2');
      await tester.pumpAndSettle();
      if (withKey) {
        expect(find.text('vm 2'), findsOneWidget);
        expect(_Vm.created, 2);
      } else {
        expect(find.text('vm 1'), findsOneWidget, reason: 'không có ValueKey thì giữ ViewModel của sản phẩm cũ');
        expect(_Vm.created, 1);
      }
    });
  }

  testWidgets('redirect theo trạng thái phiên: phiên đổi thì router tự chuyển màn', (tester) async {
    final ready = ValueNotifier(false);
    addTearDown(ready.dispose);
    final router = GoRouter(
      refreshListenable: ready,
      redirect: (_, state) {
        final atWelcome = state.matchedLocation == '/welcome';
        if (!ready.value) return atWelcome ? null : '/welcome';
        return atWelcome ? '/' : null;
      },
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('Hôm nay')),
        GoRoute(path: '/welcome', builder: (_, _) => const Text('Chào mừng')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(find.text('Chào mừng'), findsOneWidget);
    ready.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay'), findsOneWidget);
  });
}
