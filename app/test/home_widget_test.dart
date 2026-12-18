// Widget lần uống (docs/specs/home-widget.md): phần app gửi khung giờ không tên và các lịch đã đánh dấu hôm nay, không
// phụ thuộc nhắc giờ. Phần Android (chọn khung kế tiếp, vẽ, nút "Đã uống") có test JVM `DoseWidgetLogicTest`.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/services/home_widget_service.dart';

import 'helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

/// Chưa đồng ý nhắc giờ: widget vẫn phải có dữ liệu.
Future<AppBootstrap> _ready() async {
  final state = testApp(notifications: FakeNotificationService());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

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

Future<int> _product(AppBootstrap state, String name) => state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: const [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('chưa bật nhắc giờ vẫn gửi khung giờ, không tên sản phẩm; đánh dấu thì gửi lại; không đổi thì không gửi', () {
    fakeAsync((async) {
      final state = _wait(async, _ready());
      final widget = state.homeWidget as FakeHomeWidgetService;
      final today = dayKey(clock.now());
      final pid = _wait(async, _product(state, 'Magie'));
      final a = _wait(async, state.addSchedule(pid, 480, 1, validFrom: today));
      final b = _wait(async, state.addSchedule(pid, 480, 1, validFrom: today));
      final c = _wait(async, state.addSchedule(pid, 1200, 1, validFrom: today));
      final coordinator = startTestCoordinator(state);
      async.flushMicrotasks();
      final snapshot = widget.updates.last;
      expect(snapshot.day, today);
      expect(snapshot.hasSchedule, isTrue);
      expect(snapshot.slotsJson, '{"480":[[$a,$b]],"1200":[[$c]]}');
      expect(snapshot.handledScheduleIds, isEmpty);
      expect((state.notifications as FakeNotificationService).syncedSlots, isEmpty, reason: 'nhắc giờ chưa bật');

      _wait(async, state.journal.skipOccurrence(OccurrenceRef(a, today)));
      _wait(async, state.journal.skipOccurrence(OccurrenceRef(b, today)));
      async.flushMicrotasks();
      expect(widget.updates.last.handledScheduleIds, [a, b]);

      final count = widget.updates.length;
      _wait(async, state.settingsRepository.setHideCalories(true));
      async.flushMicrotasks();
      expect(widget.updates.length, count, reason: 'khung giờ, đánh dấu không đổi');

      // Qua 0 giờ: ngày mới chưa đánh dấu gì.
      async.elapse(const Duration(hours: 18));
      async.flushMicrotasks();
      expect(widget.updates.last.day, nextDay(today));
      expect(widget.updates.last.handledScheduleIds, isEmpty);
      expect(c, isPositive);
      coordinator.dispose();
    }, initialTime: DateTime(2026, 12, 2, 7));
  });

  test('gửi lỗi một lần: lần đổi dữ liệu sau gửi lại', () {
    fakeAsync((async) {
      final state = _wait(async, _ready());
      final widget = state.homeWidget as FakeHomeWidgetService..nextError = Exception('kênh');
      final today = dayKey(clock.now());
      final pid = _wait(async, _product(state, 'Kẽm'));
      final a = _wait(async, state.addSchedule(pid, 480, 1, validFrom: today));
      final coordinator = startTestCoordinator(state);
      async.flushMicrotasks();
      expect(widget.updates, isEmpty);
      _wait(async, state.journal.skipOccurrence(OccurrenceRef(a, today)));
      async.flushMicrotasks();
      expect(widget.updates.last.handledScheduleIds, [a]);
      coordinator.dispose();
    }, initialTime: DateTime(2026, 12, 2, 7));
  });

  test('không có lịch thì báo chưa có; chỉ có lịch trong ngày không nhắc vẫn coi là có lịch', () {
    fakeAsync((async) {
      final state = _wait(async, _ready());
      final widget = state.homeWidget as FakeHomeWidgetService;
      final today = dayKey(clock.now());
      final coordinator = startTestCoordinator(state);
      async.flushMicrotasks();
      expect(widget.updates.last.hasSchedule, isFalse);
      expect(widget.updates.last.slotsJson, '{}');

      final pid = _wait(async, _product(state, 'Vitamin D'));
      _wait(async, state.journal.addSchedule(pid, 480, 1, validFrom: today, anytime: true, remind: false));
      async.flushMicrotasks();
      expect(widget.updates.last.hasSchedule, isTrue);
      expect(widget.updates.last.slotsJson, '{}');
      coordinator.dispose();
    }, initialTime: DateTime(2026, 12, 2, 7));
  });

  test('xóa toàn bộ dữ liệu: xóa dữ liệu của widget', () async {
    final state = await _ready();
    addTearDown(state.dispose);
    await state.clear();
    expect((state.homeWidget as FakeHomeWidgetService).clears, 1);
  });
}
