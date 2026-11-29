import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/state/app_state.dart';
import 'package:wholewell/ui/diary_screen.dart';
import 'package:wholewell/ui/home_screen.dart';
import 'package:wholewell/ui/product_detail_screen.dart';
import 'package:wholewell/ui/profile_screen.dart';
import 'package:wholewell/ui/today_screen.dart';

import 'helpers/pump_app.dart';

Future<AppState> _readyState(ReferencePack pack, {JournalRepository? repo}) async {
  final state = testAppState(pack: pack, repo: repo ?? InMemoryJournalRepository());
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
    await pumpApp(
      tester,
      state,
      Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () {
                Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (ctx2) => Scaffold(
                      body: Center(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(ctx2).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const ProductInfoScreen(initialName: 'Canxi Test'),
                              ),
                            );
                          },
                          child: const Text('Mở info'),
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Mở quét'),
            ),
          ),
        ),
      ),
      settle: false,
    );

    await tester.tap(find.text('Mở quét'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở info'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lưu sản phẩm'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.text('Canxi Test'), findsOneWidget);

    await pageBack(tester);
    await tester.pumpAndSettle();

    expect(find.text('Mở quét'), findsOneWidget);
    expect(find.text('Mở info'), findsNothing);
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
      expect(state.diary.isViewingToday, isFalse);

      await pumpApp(tester, state, const HomeScreen());

      // Chạm lại tab Hôm nay -> tự về hôm nay.
      await tester.tap(find.text('Hôm nay').last);
      await tester.pumpAndSettle();
      expect(state.diary.isViewingToday, isTrue);

      // Chuyển lại hôm qua và giả lập ở nền 6 phút ở màn ghi (không ở màn gốc) -> giữ nguyên.
      var atRoot = false;
      final coordinator = startTestCoordinator(state, atRootScreen: () => atRoot);
      await state.setDay(yesterday);
      final baseTime = clock.now();
      coordinator.markBackgrounded();
      now = baseTime.add(const Duration(minutes: 6));
      await coordinator.resume();
      expect(state.diary.isViewingToday, isFalse);

      // Quay lại sau nền > 5 phút khi ở màn gốc -> tự về hôm nay.
      atRoot = true;
      now = baseTime;
      coordinator.markBackgrounded();
      now = baseTime.add(const Duration(minutes: 6));
      await coordinator.resume();
      expect(state.diary.isViewingToday, isTrue);
      coordinator.dispose(); // hủy hẹn giờ 0 giờ trước khi testWidgets kiểm Timer còn chờ
    });
  });

  testWidgets('P1: chạm để sửa buổi tập và vuốt xóa có hộp thoại xác nhận trong Nhật ký', (tester) async {
    final state = await _readyState(pack);
    await state.addWorkout(WorkoutEntry(activityCode: pack.activities.keys.first, minutes: 30));

    await pumpApp(tester, state, const Scaffold(body: DiaryScreen()));

    expect(find.text('30 phút'), findsOneWidget);

    // Chạm buổi tập -> mở màn Sửa buổi tập và cập nhật phút.
    await tester.tap(find.text('30 phút'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa buổi tập'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Phút'), '45');
    await tester.pump();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(state.todayWorkouts.single.minutes, 45);
    expect(find.text('45 phút'), findsOneWidget);

    // Vuốt xóa -> hiện hộp thoại xác nhận, Hủy giữ nguyên, Xóa mới xóa.
    await tester.drag(find.byType(Dismissible).first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Xóa buổi tập?'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(state.todayWorkouts.length, 1);

    await tester.drag(find.byType(Dismissible).first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(state.todayWorkouts, isEmpty);
  });

  testWidgets('P1: xóa dữ liệu ở Hồ sơ dùng hộp thoại xác nhận gõ XÓA', (tester) async {
    final state = await _readyState(pack);
    await pumpApp(tester, state, const ProfileScreen());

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

    await pumpApp(tester, state, const Scaffold(body: TodayScreen()), brightness: Brightness.dark, textScale: 2.0);

    expect(find.text('Năng lượng'), findsOneWidget);
    expect(find.text('Tỷ lệ đạm, béo, bột đường'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
