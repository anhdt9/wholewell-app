// Lỗi bất đồng bộ lúc 0 giờ và lúc mở app được ghi log, không chặn việc khác.
// (Tách từ `audit_flutter_best_practices_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../helpers/pump_app.dart';

/// Đặt chuông lỗi [failNext] lần tới (như phần native ném lỗi).
class _FlakyScheduler extends FakeNotificationService {
  int syncCalls = 0;
  int failNext = 0;

  @override
  Future<void> syncSchedules(List<ScheduledReminderSlot> slots) {
    syncCalls++;
    if (failNext > 0) {
      failNext--;
      return Future.error(StateError('đặt chuông lỗi'));
    }
    return super.syncSchedules(slots);
  }
}

class _BrokenPendingDeleteStore extends InMemoryDrivePendingDeleteStore {
  @override
  Future<bool> hasPendingDelete() => Future.error(StateError('không đọc được cờ chờ xóa'));
}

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

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

Future<AppBootstrap> _readyState({FakeNotificationService? notifications}) async {
  final state = testApp(notifications: notifications);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mục 4.4: lỗi bất đồng bộ', () {
    test('đặt chuông lỗi ở lần đồng bộ bắt buộc lúc 0 giờ: ghi log, lần đổi dữ liệu sau đồng bộ lại', () {
      fakeAsync((async) {
        final reports = <String>[];
        ErrorReporter.install((e, st, source) => reports.add(source));
        addTearDown(() => ErrorReporter.install(null));
        final scheduler = _FlakyScheduler();
        final state = _wait(async, _readyState(notifications: scheduler));
        _wait(async, state.grantNotificationConsent('notif-1'));
        final pid = _wait(
          async,
          state.createProductWithIngredientsAndBox(
            name: 'Kẽm',
            countUnit: CountUnit.tablet,
            unitsPerServing: 1,
            ingredients: const [],
          ),
        );
        _wait(async, state.addSchedule(pid, 480, 1, validFrom: dayKey(clock.now())));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        final calls = scheduler.syncCalls;
        expect(calls, greaterThan(0));

        // Qua 0 giờ: đồng bộ bắt buộc, phần native lỗi (cả các lần thử ngay sau đó).
        scheduler.failNext = 1000;
        async.elapse(const Duration(hours: 14, minutes: 1));
        async.flushMicrotasks();
        final failedCalls = scheduler.syncCalls;
        expect(failedCalls, greaterThan(calls));
        expect(reports, contains('app_coordinator'));

        // Phần native hết lỗi; ghi không đổi khung giờ (ẩn calo): lần trước lỗi nên vẫn đồng bộ lại.
        scheduler.failNext = 0;
        _wait(async, state.setHideCalories(true));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, failedCalls + 1);
        expect(scheduler.syncedSlots.map((s) => s.timeOfDayMinutes), [480]);

        // Đã đồng bộ được: ghi không đổi khung giờ thì không đặt lại.
        _wait(async, state.setHideCalories(false));
        async.flushMicrotasks();
        expect(scheduler.syncCalls, failedCalls + 1);
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 8, 10));
    });

    test('Drive lỗi lúc mở app: vẫn dọn ảnh nhãn tạm và tệp JSON tạm', () async {
      final ocr = FakeOcrService();
      final files = FakeBackupFileService();
      final state = testApp(ocr: ocr, backupFiles: files, drivePendingDeleteStore: _BrokenPendingDeleteStore());
      addTearDown(state.dispose);
      await expectLater(state.start(), throwsStateError);
      expect((ocr.purgeCalls, files.purgeCalls), (1, 1));
    });
  });
}
