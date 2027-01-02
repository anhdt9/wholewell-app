// Lần uống hôm nay: dòng thời gian, chữ 200%; Tôi bốn nhóm dòng.
// (Tách từ `secondary_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _makeReadyState(ReferencePack pack, {bool hideCalories = false}) async {
  final repo = memoryJournalRepository();
  final state = testApp(pack: pack, repo: repo);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await state.setHideCalories(hideCalories);
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('TodayDosesScreen timeline dọc và MeScreen 4 nhóm dòng', (tester) async {
    final state = await _makeReadyState(pack);
    addTearDown(state.dispose);

    final pid = await state.createProductWithIngredientsAndBox(
      name: 'Vitamin C 500',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
      initialBoxRemaining: 30,
    );
    await state.addSchedule(pid, 480, 1, validFrom: dayKey(state.day));
    final now = DateTime(state.day.year, state.day.month, state.day.day, 8, 5);

    await pumpApp(tester, state, testTodayDosesScreen(state, now: now));

    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('Đã uống'), findsOneWidget);

    usePhoneViewport(tester, size: const Size(800, 1200));
    await pumpApp(tester, state, Scaffold(body: MeScreen(viewModel: testMeViewModel(state))));

    expect(find.text('Hồ sơ và lịch sinh hoạt'), findsOneWidget);
    expect(find.text('Nhắc giờ và hiển thị'), findsOneWidget);
    expect(find.text('Sao lưu'), findsOneWidget);
    expect(find.text('Thông tin'), findsOneWidget);
    expect(find.byType(SectionHeader), findsNWidgets(4));
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('TodayDosesScreen ở màn 360dp và cỡ chữ 200% xếp dọc nút trong overdue/inWindow/early không tràn', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final state = await _makeReadyState(pack);
    addTearDown(state.dispose);

    final pid = await state.createProductWithIngredientsAndBox(
      name: 'Phức hợp Vitamin B Tổng Hợp Cao Cấp',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
      initialBoxRemaining: 30,
    );
    final today = dayKey(state.day);
    // 06:00 overdue, 12:00 inWindow, 13:00 early (còn 45 phút, trong 1 giờ trước giờ uống) khi now = 12:15
    await state.addSchedule(pid, 360, 1, validFrom: today);
    await state.addSchedule(pid, 720, 1, validFrom: today);
    await state.addSchedule(pid, 780, 1, validFrom: today);
    final now = DateTime(state.day.year, state.day.month, state.day.day, 12, 15);

    usePhoneViewport(tester);
    await pumpApp(tester, state, testTodayDosesScreen(state, now: now), textScale: 2.0);

    expect(tester.takeException(), isNull);
    expect(find.text('Chưa đánh dấu'), findsOneWidget);
    expect(find.text('Sửa'), findsOneWidget, reason: 'chỉ lần quá giờ');

    final firstTitleY = tester.getTopLeft(find.textContaining('Phức hợp Vitamin B').first).dy;
    final markBtnY = tester.getTopLeft(find.text('Đã uống').first).dy;
    expect(markBtnY, greaterThan(firstTitleY));

    // Chữ 200% bên cạnh cột giờ: các giờ sau nằm dưới màn, cuộn tới.
    await tester.scrollUntilVisible(find.text('12:00'), 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Uống sớm?'), 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Uống sớm?'), findsOneWidget);
    expect(find.text('Bỏ qua'), findsWidgets);
  });
}
