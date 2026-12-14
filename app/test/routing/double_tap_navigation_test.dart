// Chạm nhanh hai lần chỉ mở một màn.
// (Tách từ `audit_flow_perf_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/core/push_once.dart';

void main() {
  testWidgets('T4: chạm nhanh hai lần chỉ mở một màn', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(onPressed: () => unawaited(context.pushOnce<void>('/next')), child: const Text('Mở')),
          ),
        ),
        GoRoute(
          path: '/next',
          builder: (_, _) => const Scaffold(body: Text('Màn mới')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Mở'));
    await tester.tap(find.text('Mở'), warnIfMissed: false);
    await tester.pumpAndSettle();
    // Chạm thêm vào màn dưới khi màn mới đã mở cũng không mở thêm.
    final below = tester.element(find.text('Mở', skipOffstage: false));
    unawaited(below.pushOnce<void>('/next'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.matches, hasLength(2));
    expect(find.text('Màn mới'), findsOneWidget);
  });
}
