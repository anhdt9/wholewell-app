// Widget lần uống (docs/specs/home-widget.md): phần app gửi khung giờ không tên và các lịch đã đánh dấu hôm nay, không
// phụ thuộc nhắc giờ. Phần Android (chọn khung kế tiếp, vẽ, nút "Đã uống") có test JVM `DoseWidgetLogicTest`.
import 'dart:async';
import 'dart:convert';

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

Future<int> _product(
  AppBootstrap state,
  String name, {
  CountUnit countUnit = CountUnit.tablet,
  double unitsPerServing = 1,
  List<IngredientDraft> ingredients = const [],
}) => state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: countUnit,
  unitsPerServing: unitsPerServing,
  ingredients: ingredients,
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
      expect(widget.updates.last.detailsJson, '{}');

      final pid = _wait(async, _product(state, 'Vitamin D'));
      _wait(async, state.journal.addSchedule(pid, 480, 1, validFrom: today, anytime: true, remind: false));
      async.flushMicrotasks();
      expect(widget.updates.last.hasSchedule, isTrue);
      expect(widget.updates.last.slotsJson, '{}');
      expect(widget.updates.last.detailsJson, '{}');
      coordinator.dispose();
    }, initialTime: DateTime(2026, 12, 2, 7));
  });

  test('bản chụp mang tên sản phẩm, lượng uống và các chất đã xác nhận theo khẩu phần; bỏ dòng chưa xác nhận', () {
    fakeAsync((async) {
      final state = _wait(async, _ready());
      final widget = state.homeWidget as FakeHomeWidgetService;
      final today = dayKey(clock.now());
      final pid = _wait(
        async,
        _product(
          state,
          'D3 + K2',
          countUnit: CountUnit.drop,
          unitsPerServing: 1,
          ingredients: const [
            IngredientDraft(
              nutrientId: 'vitD',
              amountPerServing: 25,
              unit: 'ug',
              labelAmount: 1000,
              labelUnit: 'iu',
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
            IngredientDraft(
              nutrientId: 'vitK',
              amountPerServing: 50,
              unit: 'ug',
              labelAmount: 50,
              labelUnit: 'ug',
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
            IngredientDraft(
              freeName: 'Chưa xác nhận',
              labelAmount: 99,
              labelUnit: 'mg',
              origin: IngredientOrigin.ocr,
              confirmed: false,
            ),
          ],
        ),
      );
      final sid = _wait(async, state.journal.addSchedule(pid, 420, 2, validFrom: today));
      final coordinator = startTestCoordinator(state);
      async.flushMicrotasks();

      final details = jsonDecode(widget.updates.last.detailsJson) as Map<String, dynamic>;
      final item = details['$sid'] as Map<String, dynamic>;
      expect(item['name'], 'D3 + K2');
      expect(item['title'], 'D3 + K2 · 2 giọt');
      expect(item['parts'], ['Vitamin D 2.000 IU', 'Vitamin K 100 µg']);

      // Đổi tên sản phẩm -> bản chụp gửi lại tên mới.
      _wait(async, state.journal.updateProduct(pid, name: 'D3 K2 MK7', countUnit: CountUnit.drop, unitsPerServing: 1));
      async.flushMicrotasks();
      final updated = jsonDecode(widget.updates.last.detailsJson) as Map<String, dynamic>;
      expect((updated['$sid'] as Map<String, dynamic>)['title'], 'D3 K2 MK7 · 2 giọt');
      coordinator.dispose();
    }, initialTime: DateTime(2026, 12, 2, 6, 30));
  });

  // Kiểm toán S24 22/12/2026, mục 2: số trên nhãn của hợp chất là khối lượng hợp chất, không phải lượng chất.
  test(
    'hợp chất hiện lượng nguyên tố đã quy đổi, nhân khẩu phần; chưa quy đổi được thì chỉ tên chất; IU giữ như cũ',
    () {
      fakeAsync((async) {
        final state = _wait(async, _ready());
        final widget = state.homeWidget as FakeHomeWidgetService;
        final today = dayKey(clock.now());
        final pid = _wait(
          async,
          _product(
            state,
            'Canxi D3',
            ingredients: const [
              IngredientDraft(
                nutrientId: 'calcium',
                form: 'calcium_carbonate',
                amountPerServing: 600,
                unit: 'mg',
                labelAmount: 1500,
                labelUnit: 'mg',
                isCompound: true,
                confirmed: true,
              ),
              IngredientDraft(
                nutrientId: 'vitD',
                amountPerServing: 50,
                unit: 'ug',
                labelAmount: 2000,
                labelUnit: 'iu',
                confirmed: true,
              ),
              // Hợp chất chưa quy đổi được: không có lượng nguyên tố.
              IngredientDraft(nutrientId: 'zinc', labelAmount: 50, labelUnit: 'mg', isCompound: true, confirmed: true),
            ],
          ),
        );
        final half = _wait(async, state.journal.addSchedule(pid, 420, 0.5, validFrom: today));
        final one = _wait(async, state.journal.addSchedule(pid, 720, 1, validFrom: today));
        final two = _wait(async, state.journal.addSchedule(pid, 1200, 2, validFrom: today));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();

        final details = jsonDecode(widget.updates.last.detailsJson) as Map<String, dynamic>;
        List<Object?> parts(int sid) => (details['$sid'] as Map<String, dynamic>)['parts'] as List<Object?>;
        expect(parts(half), ['Canxi 300 mg', 'Vitamin D 1.000 IU', 'Kẽm']);
        expect(parts(one), ['Canxi 600 mg', 'Vitamin D 2.000 IU', 'Kẽm']);
        expect(parts(two), ['Canxi 1.200 mg', 'Vitamin D 4.000 IU', 'Kẽm']);
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 2, 6, 30));
    },
  );

  // Kiểm toán S24 22/12/2026, mục 10: tên sản phẩm, lượng uống, thành phần chỉ ra ngoài CSDL mã hóa khi có widget.
  test(
    'chưa đặt widget chỉ gửi phần giờ; đặt widget rồi quay lại app thì gửi đủ; gỡ widget thì gửi lại không chi tiết',
    () {
      fakeAsync((async) {
        final state = _wait(async, _ready());
        final widget = state.homeWidget as FakeHomeWidgetService..hasWidget = false;
        final today = dayKey(clock.now());
        final pid = _wait(async, _product(state, 'Omega 3'));
        final sid = _wait(async, state.journal.addSchedule(pid, 480, 1, validFrom: today));
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();
        expect(widget.updates.last.slotsJson, '{"480":[[$sid]]}');
        expect(widget.updates.last.detailsJson, '{}');

        widget.hasWidget = true;
        _wait(async, coordinator.resume());
        async.flushMicrotasks();
        final details = jsonDecode(widget.updates.last.detailsJson) as Map<String, dynamic>;
        expect((details['$sid'] as Map<String, dynamic>)['title'], 'Omega 3 · 1 viên');

        // Widget vẫn còn, dữ liệu không đổi: chỉ hỏi lại, không gửi lại.
        final checks = widget.widgetChecks;
        final sent = widget.updates.length;
        _wait(async, coordinator.resume());
        async.flushMicrotasks();
        expect(widget.widgetChecks, checks + 1);
        expect(widget.updates, hasLength(sent));

        widget.hasWidget = false;
        _wait(async, coordinator.resume());
        async.flushMicrotasks();
        expect(widget.updates.last.slotsJson, '{"480":[[$sid]]}');
        expect(widget.updates.last.detailsJson, '{}');
        coordinator.dispose();
      }, initialTime: DateTime(2026, 12, 2, 7));
    },
  );

  test('xóa toàn bộ dữ liệu: xóa dữ liệu của widget', () async {
    final state = await _ready();
    addTearDown(state.dispose);
    await state.clear();
    expect((state.homeWidget as FakeHomeWidgetService).clears, 1);
  });
}
