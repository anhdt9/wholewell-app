// Thẻ Nước ở Hôm nay và dòng ở Tôi → Nhắc giờ với thời gian biểu uống nước (docs/specs/water-schedule.md, PR 2).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/water/widgets/water_schedule_screen.dart';

import '../../helpers/pump_app.dart';

const _day = '2026-12-10';

List<WaterSlotInput> _every2h() => [for (var t = 7 * 60; t <= 21 * 60; t += 120) (timeOfDay: t, ml: 250)];

Future<AppBootstrap> _app() async {
  final state = testApp(repo: InMemoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  testWidgets('thẻ Nước: "Lần tới", tới giờ có "Đã uống" ghi 250 ml và Hoàn tác; chạm thẻ mở thời gian biểu', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 11, 5)), () async {
      final state = await _app();
      await state.journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Lần tới 13:00'), findsOneWidget);
      expect(find.textContaining('Đến giờ 11:00', findRichText: true), findsOneWidget);
      expect(find.textContaining('Tham chiếu'), findsNothing, reason: 'dòng tới giờ thay dòng tham chiếu');

      await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
      await tester.pumpAndSettle();
      final water = await state.journal.waterOn(_day);
      expect([for (final w in water) (w.ml, w.scheduled)], [(250.0, true)]);
      expect(find.text('Đã thêm 250 ml · tổng 250 ml'), findsOneWidget);
      expect(find.textContaining('Đến giờ 11:00', findRichText: true), findsNothing);
      expect(find.textContaining('Tham chiếu'), findsOneWidget);

      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(await state.journal.waterOn(_day), isEmpty);
      expect(find.textContaining('Đến giờ 11:00', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Nước uống'));
      await tester.pumpAndSettle();
      expect(find.byType(WaterScheduleScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('thẻ Nước: qua giờ cuối thì "Đã uống x/y"; thời gian biểu tắt thì như cũ', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 23, 30)), () async {
      final state = await _app();
      await state.journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      final first = (await state.journal.waterSchedule())!.slots.first.id;
      await state.journal.logScheduledWater(first, day: _day, at: DateTime(2026, 12, 10, 7, 5));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.text('Đã uống 1/8'), findsOneWidget);

      await state.journal.setWaterScheduleEnabled(false, now: DateTime(2026, 12, 10, 23, 30));
      await tester.pumpAndSettle();
      expect(find.text('Đã uống 1/8'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Tôi → Nhắc giờ: dòng "Thời gian biểu uống nước" ghi chưa có, đang bật, mở được', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 10, 9)), () async {
      final state = await _app();
      await state.journal.grantNotificationConsent('notif-1');
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      // Không chờ: route chỉ xong khi đóng màn.
      GoRouter.of(tester.element(find.byType(HomeScreen))).push<void>(AppRoutes.reminders).ignore();
      await tester.pumpAndSettle();
      expect(find.text('Thời gian biểu uống nước'), findsOneWidget);
      expect(find.text('Chưa có'), findsOneWidget);

      await state.journal.createWaterSchedule(_every2h(), now: DateTime(2026, 12, 10, 6));
      await tester.pumpAndSettle();
      expect(find.text('Đang bật · 8 giờ mỗi ngày'), findsOneWidget);

      await tester.tap(find.text('Thời gian biểu uống nước'));
      await tester.pumpAndSettle();
      expect(find.byType(WaterScheduleScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
