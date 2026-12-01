// AppCoordinator (refactor-plan 3.2, PR 5d): hẹn giờ 0 giờ, thao tác từ thông báo qua go_router, màn gốc đọc từ
// router, đồng bộ nhắc giờ chỉ khi khung giờ đổi.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/schedule/widgets/today_doses_screen.dart';

import '../helpers/pump_app.dart';

/// Đếm số lần đặt lại lịch nhắc.
class _CountingScheduler extends FakeNotificationService {
  int syncCalls = 0;

  @override
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots) {
    syncCalls++;
    return super.syncSchedules(slots);
  }
}

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

Future<AppBootstrap> _readyState(FakeNotificationService scheduler) async {
  final state = testApp(notifications: scheduler);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  await state.grantNotificationConsent('notif-1');
  return state;
}

Future<int> _product(AppBootstrap state, String name) async => await state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: const [],
);

/// Chạy [f] trong vùng thời gian giả tới khi xong (bản CSDL bộ nhớ không cần thời gian thật).
T _wait<T>(FakeAsync async, Future<T> f) {
  T? value;
  Object? error;
  var done = false;
  unawaited(
    f.then(
      (v) {
        value = v;
        done = true;
      },
      onError: (Object e) {
        error = e;
        done = true;
      },
    ),
  );
  async.flushMicrotasks();
  if (error != null) fail('future lỗi: $error');
  expect(done, isTrue, reason: 'future chưa xong');
  return value as T;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('hẹn giờ 0 giờ', () {
    test('qua 0 giờ thì đồng bộ lại theo lịch của ngày mới, không đổi ngày đang xem; mốc tính lại mỗi ngày', () {
      fakeAsync((async) {
        final scheduler = _CountingScheduler();
        final state = _wait(async, _readyState(scheduler));
        final today = dayKey(clock.now());
        final tomorrow = dayKey(clock.now().add(const Duration(days: 1)));
        final pid = _wait(async, _product(state, 'Kẽm'));
        // Lịch bắt đầu từ ngày mai: hôm nay chưa có khung nhắc nào.
        _wait(async, state.addSchedule(pid, 480, 1, validFrom: tomorrow));

        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        expect(scheduler.syncedSlots, isEmpty);
        final callsBefore = scheduler.syncCalls;
        expect(callsBefore, greaterThan(0));

        // 23:59:59 vẫn là hôm nay.
        async.elapse(const Duration(hours: 1, minutes: 59, seconds: 59));
        expect(scheduler.syncCalls, callsBefore);

        // Qua 0 giờ: lịch mới có hiệu lực -> có khung 08:00.
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(dayKey(clock.now()), tomorrow);
        expect(scheduler.syncedSlots.map((s) => s.timeOfDayMinutes), [480]);
        expect(scheduler.syncCalls, callsBefore + 1);
        // Ngày đang xem giữ nguyên (chỉ quay lại tiền cảnh mới đưa về hôm nay).
        expect(dayKey(state.day), today);

        // Mốc 0 giờ kế tiếp được hẹn lại: thêm một ngày nữa thì đồng bộ lại một lần.
        async.elapse(const Duration(days: 1));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, callsBefore + 2);

        coordinator.dispose();
        expect(async.pendingTimers, isEmpty);
      }, initialTime: DateTime(2026, 11, 29, 22));
    });

    test('ghi không đổi khung giờ (vd. ẩn calo) thì không đặt lại lịch nhắc; đổi lịch thì có', () {
      fakeAsync((async) {
        final scheduler = _CountingScheduler();
        final state = _wait(async, _readyState(scheduler));
        final pid = _wait(async, _product(state, 'Magie'));
        _wait(async, state.addSchedule(pid, 480, 1, validFrom: dayKey(clock.now())));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        expect(scheduler.syncedSlots, hasLength(1));
        final calls = scheduler.syncCalls;

        _wait(async, state.setHideCalories(true));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, calls);

        _wait(async, state.addSchedule(pid, 1200, 1, validFrom: dayKey(clock.now())));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, calls + 1);
        expect(scheduler.syncedSlots.map((s) => s.timeOfDayMinutes), [480, 1200]);
        coordinator.dispose();
      }, initialTime: DateTime(2026, 11, 29, 10));
    });
  });

  group('thao tác từ thông báo và màn gốc', () {
    testWidgets('Mở Lần uống hôm nay qua go_router; thông báo cảnh báo đưa về tab Hôm nay', (tester) async {
      final scheduler = FakeNotificationService();
      final state = await _readyState(scheduler);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openTodayDoses));
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsOneWidget);
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsNothing);

      await tester.tap(find.text('Bổ sung'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Bổ sung'), findsOneWidget);
      scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openUlAlerts));
      await tester.pumpAndSettle();
      // Tab Hôm nay: thanh trên cùng là thanh chọn ngày, không còn chữ tiêu đề (đặc tả today-alerts-bell).
      expect(find.descendant(of: find.byType(AppBar), matching: find.textContaining('Hôm nay,')), findsOneWidget);
    });

    testWidgets('quay lại sau nền > 5 phút: chỉ đưa ngày về hôm nay khi đang ở màn gốc của router', (tester) async {
      final noon = DateTime(2026, 11, 29, 12);
      var now = noon;
      await withClock(Clock(() => now), () async {
        final scheduler = FakeNotificationService();
        final state = await _readyState(scheduler);
        final yesterday = noon.subtract(const Duration(days: 1));
        await state.setDay(yesterday);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        final coordinator = coordinatorOf(tester);

        // Đang mở Lần uống hôm nay (không ở màn gốc) -> giữ ngày đang xem.
        scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openTodayDoses));
        await tester.pumpAndSettle();
        for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
          tester.binding.handleAppLifecycleStateChanged(st);
        }
        now = noon.add(const Duration(minutes: 6));
        for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(st);
        }
        await tester.pumpAndSettle();
        expect(dayKey(state.day), dayKey(yesterday));

        // Về màn gốc rồi vào nền > 5 phút -> về hôm nay.
        await pageBack(tester);
        await tester.pumpAndSettle();
        coordinator.markBackgrounded();
        now = noon.add(const Duration(minutes: 13));
        await coordinator.resume();
        await tester.pumpAndSettle();
        expect(dayKey(state.day), dayKey(now));
      });
    });
  });
}
