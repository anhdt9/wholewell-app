import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _readyState(ReferencePack pack, {JournalRepository? repo}) async {
  final state = testApp(pack: pack, repo: repo ?? InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.lowActive),
  );
  return state;
}

/// Giờ cố định cho test phụ thuộc ngày (đổi ở đây để thử gần nửa đêm).
final _testNow = DateTime(2026, 11, 27, 12);

void main() {
  late ReferencePack pack;

  setUpAll(() {
    pack = ReferencePack.fromJsonString(
      File('../packages/health_engine/assets/reference_pack.json').readAsStringSync(),
    );
  });

  testWidgets('P0: tạo sản phẩm mới từ stack sâu xong bấm Back về thẳng màn gốc', (tester) async {
    final state = await _readyState(pack);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Màn quét'))));
    await tester.pumpAndSettle();
    nav.push(MaterialPageRoute<void>(builder: (_) => testProductInfoScreen(state, name: 'Canxi Test')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.text('Canxi Test'), findsOneWidget);

    await pageBack(tester);
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Màn quét'), findsNothing);
    expect(find.byType(ProductInfoScreen), findsNothing);
  });

  testWidgets('P1: chạm lại tab Hôm nay và onResume nền > 5 phút đưa ngày đang xem về hôm nay', (tester) async {
    // Cố định đồng hồ (clock.now()) giữa trưa: nếu dùng giờ thật, chạy trong khoảng 23:54–23:59 thì +6 phút
    // sang ngày mới và test hỏng (CI 28/11/2026 lúc 23:57 UTC).
    var now = _testNow;
    await withClock(Clock(() => now), () async {
      final state = await _readyState(pack);
      final yesterday = clock.now().subtract(const Duration(days: 1));
      await state.setDay(yesterday);
      expect(state.isViewingToday, isFalse);

      await pumpApp(tester, state, testHomeScreen(state));

      // Chạm lại tab Hôm nay -> tự về hôm nay.
      await tester.tap(find.text('Hôm nay').last);
      await tester.pumpAndSettle();
      expect(state.isViewingToday, isTrue);

      // Chuyển lại hôm qua và giả lập ở nền 6 phút ở màn ghi (không ở màn gốc) -> giữ nguyên.
      var atRoot = false;
      final coordinator = startTestCoordinator(state, atRootScreen: () => atRoot);
      await state.setDay(yesterday);
      final baseTime = clock.now();
      coordinator.markBackgrounded();
      now = baseTime.add(const Duration(minutes: 6));
      await coordinator.resume();
      expect(state.isViewingToday, isFalse);

      // Quay lại sau nền > 5 phút khi ở màn gốc -> tự về hôm nay.
      atRoot = true;
      now = baseTime;
      coordinator.markBackgrounded();
      now = baseTime.add(const Duration(minutes: 6));
      await coordinator.resume();
      expect(state.isViewingToday, isTrue);
      coordinator.dispose(); // hủy hẹn giờ 0 giờ trước khi testWidgets kiểm Timer còn chờ
    });
  });

  testWidgets('P1: chạm để sửa buổi tập và vuốt xóa có hộp thoại xác nhận trong Nhật ký', (tester) async {
    final state = await _readyState(pack);
    await state.addWorkout(WorkoutEntry(activityCode: pack.activities.keys.first, minutes: 30));

    // Cả app (go_router): chạm buổi tập mở route Sửa buổi tập.
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhật ký'));
    await tester.pumpAndSettle();

    expect(find.text('30 phút'), findsOneWidget);

    // Chạm buổi tập -> mở màn Sửa buổi tập và cập nhật phút.
    await tester.tap(find.text('30 phút'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa buổi tập'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '45');
    await tester.pump();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect((await state.todayWorkouts()).single.minutes, 45);
    expect(find.text('45 phút'), findsOneWidget);

    // Vuốt xóa: xóa ngay, có Hoàn tác 3 giây (đặc tả audit-decisions-2026-12, T2; trước đây hỏi xác nhận).
    await tester.drag(find.byType(Dismissible).first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('45 phút'), findsNothing);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('45 phút'), findsOneWidget);
    expect((await state.todayWorkouts()).length, 1);

    await tester.drag(find.byType(Dismissible).first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(await state.todayWorkouts(), isEmpty);
  });

  testWidgets('P1: xóa dữ liệu ở Hồ sơ dùng hộp thoại xác nhận gõ XÓA', (tester) async {
    final state = await _readyState(pack);
    await pumpApp(tester, state, testProfileScreen(state));

    await tester.scrollUntilVisible(find.text('Xóa toàn bộ dữ liệu'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Xóa toàn bộ dữ liệu'));
    await tester.pumpAndSettle();

    expect(find.text('Gõ XÓA để xác nhận.'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
  });

  testWidgets('P2: TodayScreen dựng ổn định ở Dark Mode và cỡ chữ 200%', (tester) async {
    final state = await _readyState(pack);
    await state.addItem(
      const IntakeItem(
        label: 'Cơm test',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {'energyKcal': 500, 'protein_g': 30, 'fat_g': 15, 'carb_g': 60},
      ),
    );

    await pumpApp(tester, state, testTodayScreen(state), brightness: Brightness.dark, textScale: 2.0);

    // Thẻ Đường và muối ở trên (đặc tả nutrient-groups): chữ 200% thì thẻ Năng lượng nằm dưới màn đầu.
    await tester.scrollUntilVisible(find.text('Năng lượng đến từ'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Năng lượng'), findsOneWidget);
    expect(find.text('Năng lượng đến từ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
