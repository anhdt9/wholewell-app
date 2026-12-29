// Chuyển màn (đặc tả ui-dong-bo): màn bị phủ phải lùi và mờ đi như mọi trang Material. Màn đứng yên làm thẻ vừa chạm
// còn nguyên dưới màn mới đang hiện dần, ripple trên thẻ chạy tới hết (chủ dự án báo 04/12/2026).
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/routing/root_page.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';
import 'package:wholewell/ui/water/widgets/water_schedule_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_boxes_screen.dart';

import 'helpers/pump_app.dart';

/// Giữa chuyển màn Material (450 ms): trang bị phủ đã mờ hết (một phần tư đầu).
const _midTransition = Duration(milliseconds: 150);

/// Độ rõ thấp nhất trong các `FadeTransition` bọc màn [screen]: 1 là rõ nguyên, 0 là đã mờ hết.
double _opacityOf(WidgetTester tester, Type screen) => tester
    .widgetList<FadeTransition>(
      find.ancestor(
        of: find.byType(screen, skipOffstage: false),
        matching: find.byType(FadeTransition, skipOffstage: false),
      ),
    )
    .fold<double>(1, (lowest, f) => math.min(lowest, f.opacity.value));

Future<AppBootstrap> _pumpHome(WidgetTester tester) async {
  usePhoneViewport(tester);
  final state = testApp();
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await pumpWholeWellApp(tester, state);
  await tester.pumpAndSettle();
  return state;
}

void main() {
  testWidgets('chạm thẻ Nước ở Hôm nay: Hôm nay lùi và mờ đi ngay, không đứng yên dưới màn mới', (tester) async {
    await _pumpHome(tester);
    final card = find.text('Chưa ghi');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, HomeScreen), 1);

    await tester.tap(card);
    await tester.pump();
    await tester.pump(_midTransition);
    // Chạm thẻ Nước mở thời gian biểu uống nước (đặc tả water-schedule, chủ dự án duyệt 10/12/2026).
    expect(find.byType(WaterScheduleScreen), findsOneWidget);
    expect(_opacityOf(tester, HomeScreen), lessThan(0.05));
    await tester.pumpAndSettle();
  });

  // Chuyển màn Material trượt bằng ảnh chụp khung hình đầu: khung đó còn đang đọc dữ liệu thì người dùng thấy màn
  // trống tới hết hiệu ứng, tưởng màn mở chậm (chủ dự án báo 04/12/2026).
  testWidgets('chạm thẻ Nước: thời gian biểu uống nước có nội dung ngay khung hình đầu', (tester) async {
    await _pumpHome(tester);
    final card = find.text('Chưa ghi');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();

    await tester.tap(card);
    final screen = find.byType(WaterScheduleScreen, skipOffstage: false);
    for (var i = 0; i < 5 && screen.evaluate().isEmpty; i++) {
      await tester.pump();
    }
    expect(screen, findsOneWidget);
    expect(find.byType(DelayedProgress, skipOffstage: false), findsNothing);
    expect(find.text('Tạo nhanh', skipOffstage: false), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('＋ → Nước: Ghi nước có ô nhập ngay khung hình đầu, điền sẵn 50 ml (đặc tả water-quick-add)', (
    tester,
  ) async {
    final state = await _pumpHome(tester);
    await state.journalDayRepository.addWater(clock.now(), 150);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ghi'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nước').last);
    // Khung đầu tiên có màn mới (còn offstage để đo trước khi chạy hiệu ứng); router có thể cần vài lượt mới tới đó.
    final screen = find.byType(WaterLogScreen, skipOffstage: false);
    for (var i = 0; i < 5 && screen.evaluate().isEmpty; i++) {
      await tester.pump();
    }
    expect(screen, findsOneWidget);
    expect(find.byType(DelayedProgress, skipOffstage: false), findsNothing);
    final chip = find.widgetWithText(PillChip, '50', skipOffstage: false);
    expect(tester.widget<PillChip>(chip).selected, isTrue);
    expect(tester.widget<PillChip>(find.widgetWithText(PillChip, '150', skipOffstage: false)).selected, isFalse);
    await tester.pumpAndSettle();
  });

  // Chi tiết sản phẩm đọc CSDL sau khung đầu: hiệu ứng phải vẽ nội dung ngay khi có, không trượt tấm ảnh chụp lúc còn
  // trống tới hết 450 ms (chủ dự án báo nhiều màn mở chậm 30/12/2026).
  testWidgets('màn đọc xong dữ liệu giữa hiệu ứng thì vẽ ngay, không chờ hết hiệu ứng', (tester) async {
    final state = await _pumpHome(tester);
    final id = await state.createProductWithIngredientsAndBox(
      name: 'Vitamin D3',
      countUnit: CountUnit.softgel,
      unitsPerServing: 1,
      ingredients: const [],
      initialBoxRemaining: 10,
    );
    await tester.pumpAndSettle();
    unawaited(GoRouter.of(tester.element(find.byType(HomeScreen))).push<void>(AppRoutes.product(id)));
    await tester.pump();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final name = find.text('Vitamin D3');
    expect(name, findsOneWidget);
    expect(ModalRoute.of(tester.element(name))!.animation!.isAnimating, isTrue, reason: 'hiệu ứng còn đang chạy');
    final snapshots = tester.widgetList<SnapshotWidget>(find.ancestor(of: name, matching: find.byType(SnapshotWidget)));
    expect(snapshots.where((s) => s.controller.allowSnapshotting), isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('mở biểu mẫu toàn màn (Thêm hộp): màn Quản lý hộp cũng lùi và mờ đi', (tester) async {
    final state = await _pumpHome(tester);
    final id = await state.createProductWithIngredientsAndBox(
      name: 'Vitamin D3',
      countUnit: CountUnit.softgel,
      unitsPerServing: 1,
      ingredients: const [],
      initialBoxRemaining: 10,
    );
    unawaited(GoRouter.of(tester.element(find.byType(HomeScreen))).push<void>(AppRoutes.productBoxes(id)));
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, ProductBoxesScreen), 1);

    await tester.tap(find.text('Thêm hộp'));
    await tester.pump();
    await tester.pump(_midTransition);
    expect(_opacityOf(tester, ProductBoxesScreen), lessThan(0.05));
    await tester.pumpAndSettle();
  });

  testWidgets('từ màn đang tải vào màn gốc: không có hiệu ứng (đặc tả audit-ux-2026-12, mục C)', (tester) async {
    final router = GoRouter(
      initialLocation: '/loading',
      routes: [
        GoRoute(
          path: '/loading',
          pageBuilder: (_, s) => RootPage(
            key: s.pageKey,
            child: const Scaffold(body: Text('Đang tải')),
          ),
        ),
        GoRoute(
          path: '/',
          pageBuilder: (_, s) => RootPage(key: s.pageKey, child: const _Root()),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: buildWholeWellTheme(Brightness.light), routerConfig: router));
    await tester.pumpAndSettle();

    router.go('/');
    await tester.pump();
    expect(_opacityOf(tester, _Root), 1);
    expect(tester.getTopLeft(find.byType(_Root)), Offset.zero);
    await tester.pumpAndSettle();
    expect(find.text('Đang tải'), findsNothing);
  });

  // `fullscreenDialog` làm màn bên dưới đứng yên khi chuyển; biểu mẫu toàn màn đã có nút ✕ riêng (`FormDialog`).
  test('không màn nào mở kiểu fullscreenDialog', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && f.readAsStringSync().contains('fullscreenDialog: true'))
        .map((f) => f.path)
        .toList();
    expect(offenders, isEmpty);
  });

  testWidgets('đường dẫn sản phẩm có mã không phải số: về màn chính, không ném lỗi (rà soát sâu 09/12/2026, P2-9)', (
    tester,
  ) async {
    await _pumpHome(tester);
    for (final path in ['/product/abc', '/product/abc/boxes']) {
      unawaited(GoRouter.of(tester.element(find.byType(HomeScreen))).push<void>(path));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ProductBoxesScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    }
  });
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('Màn gốc'));
}
