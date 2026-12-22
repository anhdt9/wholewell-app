// Checklist review Flutter, mục TN03: đóng màn thì app ngừng theo dõi dữ liệu của màn đó. Mỗi màn nghe dữ liệu qua
// `CacheHandle` (repository → `TableCache`); mở rồi đóng từng màn, số người nghe còn sống phải về như trước khi mở.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/table_cache.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';

import 'helpers/pump_app.dart';

/// Các màn mở thẳng bằng đường dẫn, không cần tham số.
const _routes = [
  AppRoutes.diary,
  AppRoutes.todayDoses,
  AppRoutes.timetable,
  AppRoutes.doseAdherence,
  AppRoutes.supplementOverlap,
  AppRoutes.waterSchedule,
  AppRoutes.unmarkedDoses,
  AppRoutes.addProduct,
  AppRoutes.logWater,
  AppRoutes.logWorkout,
  AppRoutes.workoutPlans,
  AppRoutes.workoutPlanAdd,
  AppRoutes.logSupplement,
  AppRoutes.archivedProducts,
  AppRoutes.activity,
  AppRoutes.addFood,
  AppRoutes.profile,
  AppRoutes.dayTimes,
  AppRoutes.reminders,
  AppRoutes.privacy,
  AppRoutes.reportExport,
  AppRoutes.displaySettings,
  AppRoutes.household,
  AppRoutes.backup,
];

void main() {
  testWidgets('mở rồi đóng từng màn: số người nghe dữ liệu về như trước khi mở', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 22, 9)), () async {
      usePhoneViewport(tester);
      final state = testApp(repo: memoryJournalRepository());
      addTearDown(state.dispose);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(
        const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
      );
      final pid = await state.createProductWithIngredientsAndBox(
        name: 'Sản phẩm A',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [],
        initialBoxRemaining: 30,
      );
      await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-12-01');
      await state.journal.createWaterSchedule([(timeOfDay: 10 * 60, ml: 250)], now: DateTime(2026, 12, 1));

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
      final baseline = CacheHandle.debugLiveCount;
      expect(baseline, greaterThan(0), reason: 'Hôm nay nghe dữ liệu');

      // Màn nào còn người nghe sau khi đóng: tên đường dẫn → số người nghe dư (cố ý bỏ một `cancel()` trong `dispose()`
      // của Lần uống hôm nay thì test báo `/today-doses: 1`).
      final leaks = <String, int>{};
      var listening = 0;
      for (final route in _routes) {
        router.push<void>(route).ignore();
        await tester.pumpAndSettle();
        final opened = CacheHandle.debugLiveCount;
        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget, reason: '$route: đã về Hôm nay');
        final left = CacheHandle.debugLiveCount - baseline;
        if (left != 0) leaks[route] = left;
        if (opened > baseline) listening++;
      }
      expect(leaks, isEmpty, reason: 'màn còn nghe dữ liệu sau khi đóng');
      // Đa số màn có nghe dữ liệu (không thì test không kiểm được gì).
      expect(listening, greaterThanOrEqualTo(_routes.length - 3));
    });
  });
}
