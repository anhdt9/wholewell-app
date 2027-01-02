// AppCoordinator (refactor-plan 3.2, PR 5d): hẹn giờ 0 giờ, thao tác từ thông báo qua go_router, màn gốc đọc từ
// router, đồng bộ nhắc giờ chỉ khi khung giờ đổi.
import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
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

/// Lệnh [failing] lỗi đúng một lần; [sent] là các lệnh đã gửi được.
class _FailOnceScheduler extends FakeNotificationService {
  _FailOnceScheduler(this.failing);

  final String failing;
  int failures = 0;
  final sent = <String>[];

  Future<void> _run(String name, Future<void> Function() send) async {
    if (name == failing && failures == 0) {
      failures++;
      throw StateError('lỗi thử');
    }
    sent.add(name);
    await send();
  }

  @override
  Future<void> syncLowStock({
    required bool enabled,
    required List<LowStockEntry> entries,
    required List<int> lowProductIds,
  }) => _run('lowStock', () => super.syncLowStock(enabled: enabled, entries: entries, lowProductIds: lowProductIds));

  @override
  Future<void> syncExpiry({required bool enabled, required List<ExpiryEntry> entries, required List<int> dueBoxIds}) =>
      _run('expiry', () => super.syncExpiry(enabled: enabled, entries: entries, dueBoxIds: dueBoxIds));

  @override
  Future<void> markHandled(String day, List<int> scheduleIds) =>
      _run('markHandled', () => super.markHandled(day, scheduleIds));

  @override
  Future<void> cancelWindow(int timeOfDayMinutes) => _run('cancelWindow', () => super.cancelWindow(timeOfDayMinutes));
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

/// Lần báo lịch đã đánh dấu gần nhất, dạng `ngày|mã,mã`.
String? _handled(FakeNotificationService s) {
  final h = s.handled;
  return h == null ? null : '${h.day}|${h.scheduleIds.join(',')}';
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
        // Lịch bắt đầu từ ngày mai: đặt khung 08:00 ngay hôm nay, kèm ngày bắt đầu (phần native không nhắc hôm nay).
        final sid = _wait(async, state.addSchedule(pid, 480, 1, validFrom: tomorrow));

        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        expect(scheduler.syncedSlots.single.entries, [
          ReminderEntry(scheduleId: sid, validFrom: tomorrow, name: 'Kẽm', amount: '1 viên'),
        ]);
        final callsBefore = scheduler.syncCalls;
        expect(callsBefore, greaterThan(0));

        // 23:59:59 vẫn là hôm nay.
        async.elapse(const Duration(hours: 1, minutes: 59, seconds: 59));
        expect(scheduler.syncCalls, callsBefore);

        // Qua 0 giờ: đồng bộ lại, vẫn khung 08:00.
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

  // Lỗi thấy trên máy ảo 24/12/2026: ngày đang xem lấy lúc app khởi động, vào app sau 0 giờ thì mở ra ở "Hôm qua".
  group('qua 0 giờ trước khi vào được app: vào rồi thì xem hôm nay', () {
    final evening = DateTime(2026, 12, 23, 23, 50);
    final morning = DateTime(2026, 12, 24, 7);

    test('khai báo dở tối hôm trước, sáng hôm sau quay lại làm nốt', () async {
      var now = evening;
      await withClock(Clock(() => now), () async {
        final state = testApp();
        await state.start();
        expect(state.stage, isNot(SessionStage.ready));
        final coordinator = startTestCoordinator(state, atRootScreen: () => true)..markBackgrounded();
        now = morning;
        await coordinator.resume();
        await state.completeFirstConsent(ageYears: 30, caution: false);
        await state.saveOnboardingBodyProfile(_profile);
        expect(state.stage, SessionStage.ready);
        expect(dayKey(state.day), '2026-12-24');
      });
    });

    test('đang khai báo thì qua 0 giờ, app không ra nền', () async {
      var now = evening;
      await withClock(Clock(() => now), () async {
        final state = testApp();
        await state.start();
        startTestCoordinator(state);
        await state.completeFirstConsent(ageYears: 30, caution: false);
        now = morning;
        await state.saveOnboardingBodyProfile(_profile);
        expect(state.stage, SessionStage.ready);
        expect(dayKey(state.day), '2026-12-24');
      });
    });

    test('chờ mở khóa máy từ tối hôm trước', () async {
      var now = evening;
      final dir = Directory.systemTemp.createTempSync('ww_unlock_next_day_');
      addTearDown(() => dir.deleteSync(recursive: true));
      await withClock(Clock(() => now), () async {
        final keys = FakeSecureKeyStore();
        final opener = DbOpener(
          files: DbFiles(dir),
          keys: keys,
          executorFactory: sameIsolateExecutor,
          retryDelay: Duration.zero,
        );
        final created = await opener.createNew(
          const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, sex: Sex.male, caution: false),
        );
        final seed = (created as Opened).repository;
        await seed.saveProfile(_profile);
        await seed.saveHideCalories(false);
        await seed.saveOnboardingStep(OnboardingStep.done);
        await seed.close();

        keys
          ..unlocked = false
          ..unavailableReads = -1;
        final state = testAppWithOpener(opener);
        addTearDown(() async {
          await state.journalDb.journal?.close();
          state.dispose();
        });
        await state.start();
        expect(state.status, DataStatus.waitingForUnlock);
        final coordinator = startTestCoordinator(state, atRootScreen: () => true)..markBackgrounded();

        now = morning;
        keys
          ..unlocked = true
          ..unavailableReads = 0;
        await coordinator.resume();
        expect(state.stage, SessionStage.ready);
        expect(dayKey(state.day), '2026-12-24');
        await pumpEventQueue(); // dữ liệu vừa nạp đọc xong rồi mới đóng CSDL
      });
    });

    test('đã ở trong app, phiên báo đổi mà không phải vừa vào: giữ ngày đang xem', () async {
      await withClock(Clock.fixed(morning), () async {
        final state = await _readyState(FakeNotificationService());
        startTestCoordinator(state);
        await state.setDay(evening);
        var notified = 0;
        state.sessionRepository.addListener(() => notified++);
        await state.sessionRepository.upgradeHealthConsent(ageYears: 30, sex: Sex.male, caution: true);
        expect(notified, greaterThan(0));
        expect(state.stage, SessionStage.ready);
        expect(dayKey(state.day), '2026-12-23');
      });
    });
  });

  group('ngày hiệu lực và lịch đã đánh dấu (reminder-validity)', () {
    test('kết thúc lịch, đổi giờ sau khi đã đánh dấu: gửi lịch chưa kết thúc kèm ngày hiệu lực', () {
      fakeAsync((async) {
        final scheduler = FakeNotificationService();
        final state = _wait(async, _readyState(scheduler));
        final today = dayKey(clock.now());
        final tomorrow = nextDay(today);
        final pid = _wait(async, _product(state, 'Magie'));
        final stop = _wait(async, state.addSchedule(pid, 1200, 1, validFrom: today));
        final move = _wait(async, state.addSchedule(pid, 420, 1, validFrom: today));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();

        _wait(async, state.journal.skipOccurrence(OccurrenceRef(stop, today)));
        _wait(async, state.journal.skipOccurrence(OccurrenceRef(move, today)));
        _wait(async, state.journal.endSchedule(stop, today: today));
        final change = _wait(async, state.journal.updateSchedule(move, timeOfDay: 480, today: today));
        async.flushMicrotasks();

        expect([for (final s in scheduler.syncedSlots) s.timeOfDayMinutes], [420, 480, 1200]);
        expect(scheduler.syncedSlots[0].entries.single.validTo, tomorrow);
        expect(
          scheduler.syncedSlots[1].entries.single,
          ReminderEntry(scheduleId: change.newScheduleId, validFrom: tomorrow, name: 'Magie', amount: '1 viên'),
        );
        expect(scheduler.syncedSlots[2].entries.single.validTo, tomorrow);
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 2, 21));
    });

    test('đánh dấu trước giờ nhắc thì báo phần native; bỏ đánh dấu báo lại danh sách mới; qua ngày báo ngày mới', () {
      fakeAsync((async) {
        final scheduler = FakeNotificationService();
        final state = _wait(async, _readyState(scheduler));
        final today = dayKey(clock.now());
        final pid = _wait(async, _product(state, 'Kẽm'));
        final a = _wait(async, state.addSchedule(pid, 420, 1, validFrom: today));
        final b = _wait(async, state.addSchedule(pid, 420, 1, validFrom: today));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        expect(_handled(scheduler), '$today|');

        _wait(async, state.journal.skipOccurrence(OccurrenceRef(a, today)));
        async.flushMicrotasks();
        expect(_handled(scheduler), '$today|$a');

        _wait(async, state.journal.skipOccurrence(OccurrenceRef(b, today)));
        async.flushMicrotasks();
        expect(_handled(scheduler), '$today|$a,$b');

        _wait(async, state.journal.clearOccurrence(OccurrenceRef(a, today)));
        async.flushMicrotasks();
        expect(_handled(scheduler), '$today|$b');

        // Qua 0 giờ: ngày mới chưa đánh dấu gì.
        async.elapse(const Duration(hours: 18));
        async.flushMicrotasks();
        expect(_handled(scheduler), '${nextDay(today)}|');
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 2, 6, 50));
    });

    test('chưa có quyền thông báo: không báo lịch đã đánh dấu', () {
      fakeAsync((async) {
        final scheduler = FakeNotificationService(granted: false);
        final state = _wait(async, _readyState(scheduler));
        final today = dayKey(clock.now());
        final pid = _wait(async, _product(state, 'Kẽm'));
        final a = _wait(async, state.addSchedule(pid, 420, 1, validFrom: today));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        _wait(async, state.journal.skipOccurrence(OccurrenceRef(a, today)));
        async.flushMicrotasks();
        expect(_handled(scheduler), isNull);
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 2, 6, 50));
    });
  });

  // Rà soát logic các luồng 17/12/2026, mục 5: lệnh lỗi lần đầu thì lần đồng bộ sau gửi lại, không chặn lệnh khác.
  group('lệnh gửi phần native lỗi một lần', () {
    for (final failing in ['lowStock', 'expiry', 'markHandled', 'cancelWindow']) {
      test('$failing: lần đồng bộ sau gửi lại; các lệnh khác vẫn gửi', () {
        fakeAsync((async) {
          final scheduler = _FailOnceScheduler(failing);
          final state = _wait(async, _readyState(scheduler));
          final pid = _wait(async, _product(state, 'Magie'));
          final today = dayKey(clock.now());
          final sid = _wait(async, state.addSchedule(pid, 480, 1, validFrom: today));
          final coordinator = startTestCoordinator(state);
          async.flushMicrotasks();

          // Đóng thông báo chỉ gửi khi khung vừa xử lý hết; ba lệnh kia gửi ngay lần đồng bộ đầu.
          if (failing == 'cancelWindow') {
            _wait(async, state.journal.skipOccurrence(OccurrenceRef(sid, today)));
            async.flushMicrotasks();
          }
          expect(scheduler.failures, 1);
          final others = {'lowStock', 'expiry', 'markHandled'}..remove(failing);
          expect(scheduler.sent, containsAll(others));

          // Dữ liệu khác đổi (không đụng lịch, kho, dấu): lệnh lỗi được gửi lại.
          scheduler.sent.clear();
          _wait(async, state.setHideCalories(true));
          async.flushMicrotasks();
          expect(scheduler.failures, 1);
          // Bỏ qua một lần làm đồng bộ chạy hai lượt: lệnh đóng thông báo đã được gửi lại ngay lượt sau.
          if (failing != 'cancelWindow') expect(scheduler.sent, [failing]);
          if (failing == 'markHandled') expect(_handled(scheduler), '$today|');
          if (failing == 'cancelWindow') expect(scheduler.canceledWindows, [480]);

          // Đã gửi được thì thôi.
          scheduler.sent.clear();
          _wait(async, state.setHideCalories(false));
          async.flushMicrotasks();
          expect(scheduler.sent, isEmpty);
          coordinator.dispose();
        }, initialTime: DateTime(2026, 12, 17, 7));
      });
    }
  });

  group('thao tác từ thông báo và màn gốc', () {
    testWidgets('Mở Lần uống hôm nay qua go_router; thông báo cảnh báo đưa về tab Hôm nay, mở bảng cảnh báo', (
      tester,
    ) async {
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

      await tester.tap(tabItem('Bổ sung'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Bổ sung'), findsOneWidget);
      scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openUlAlerts));
      await tester.pumpAndSettle();
      // Tab Hôm nay: thanh trên có tên ngày "Hôm nay" ở lề trái và thanh chọn ngày (rà mật độ 09/12/2026, D2).
      expect(find.descendant(of: find.byType(AppBar), matching: find.text('Hôm nay')), findsOneWidget);
      expect(find.text('Cảnh báo hôm nay'), findsOneWidget);
    });

    testWidgets('thông báo cảnh báo khi đang xem ngày cũ ở màn con: đóng màn, về hôm nay, mở bảng '
        '(rà soát UX 04/12, mục 9)', (tester) async {
      final scheduler = FakeNotificationService();
      final state = await _readyState(scheduler);
      await state.setDay(clock.now().subtract(const Duration(days: 2)));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openTodayDoses));
      await tester.pumpAndSettle();

      scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openUlAlerts));
      await tester.pumpAndSettle();
      expect(find.byType(TodayDosesScreen), findsNothing);
      expect(find.text('Cảnh báo hôm nay'), findsOneWidget);
      expect(dayKey(state.day), dayKey(clock.now()));
    });

    testWidgets(
      'thông báo cảnh báo khi biểu mẫu đang nhập dở: hỏi bỏ thay đổi, không tự bỏ (rà soát UX 04/12, mục 9)',
      (tester) async {
        final scheduler = FakeNotificationService();
        final state = await _readyState(scheduler);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        unawaited(GoRouter.of(tester.element(find.byType(HomeScreen))).push<void>(AppRoutes.logWater));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '333');
        await tester.pump();

        scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openUlAlerts));
        await tester.pumpAndSettle();
        expect(find.text('Bỏ thay đổi?'), findsOneWidget);
        expect(find.text('Cảnh báo hôm nay'), findsNothing);
        await tester.tap(find.text('Ở lại'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '333');
        expect(find.text('Cảnh báo hôm nay'), findsNothing);
      },
    );

    // Rà soát luồng màn hình 17/12/2026, mục 2.7.
    testWidgets(
      'thông báo nhắc mở màn khi biểu mẫu đang nhập dở: hỏi trước, không chồng lên; từ màn gốc thì mở, không mở trùng',
      (tester) async {
        final scheduler = FakeNotificationService();
        final state = await _readyState(scheduler);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        unawaited(GoRouter.of(tester.element(find.byType(HomeScreen))).push<void>(AppRoutes.logWater));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '333');
        await tester.pump();

        scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openTodayDoses));
        await tester.pumpAndSettle();
        expect(find.text('Bỏ thay đổi?'), findsOneWidget);
        expect(find.byType(TodayDosesScreen), findsNothing);
        await tester.tap(find.text('Bỏ thay đổi'));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNothing);
        scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openTodayDoses));
        await tester.pumpAndSettle();
        expect(find.byType(TodayDosesScreen), findsOneWidget);
        // Đang ở đúng màn đó thì không mở thêm màn trùng.
        scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openTodayDoses));
        await tester.pumpAndSettle();
        await pageBack(tester);
        await tester.pumpAndSettle();
        expect(find.byType(TodayDosesScreen), findsNothing);
        expect(find.byType(TextField), findsNothing);
      },
    );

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

    testWidgets('quay lại sau khi máy đổi múi giờ: tải lại mọi dữ liệu để tính lại theo giờ mới', (tester) async {
      final state = await _readyState(FakeNotificationService());
      var offset = const Duration(hours: 7);
      final coordinator = startTestCoordinator(state, atRootScreen: () => true, timeZoneOffset: () => offset);
      final all = <int>[];
      final sub = state.journalDb.changes.where((e) => e.tables == JournalTables.all).listen((e) => all.add(e.seq));
      addTearDown(sub.cancel);

      await coordinator.resume();
      await tester.pump();
      expect(all, isEmpty, reason: 'múi giờ không đổi thì không tải lại');

      offset = const Duration(hours: 5, minutes: 30);
      await coordinator.resume();
      await tester.pump();
      expect(all, hasLength(1));
      expect(state.journalDb.journal, isNotNull, reason: 'không đóng kết nối');

      await coordinator.resume();
      await tester.pump();
      expect(all, hasLength(1), reason: 'chỉ tải lại một lần cho mỗi lần đổi');
    });
  });
}
