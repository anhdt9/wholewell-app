// Lịch kế hoạch đợt 1 (docs/specs/planner.md): tiêu chí đạt của thời gian biểu uống với repository thật trên nhật ký
// bộ nhớ. Giao dịch được hết hoặc không lưu gì kiểm trên CSDL thật ở test/data/repositories/repositories_test.dart;
// màn kiểm ở test/ui/schedule/timetable_screens_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/timetable_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/today_doses_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';

import '../testing/fakes/fake_dsld_repository.dart';
import 'helpers/pump_app.dart';

/// Thứ bảy 05/12/2026 06:30.
final _now = DateTime(2026, 12, 5, 6, 30);
const _today = '2026-12-05';
const _tomorrow = '2026-12-06';
const _nextWeek = '2026-12-12';

Future<({AppBootstrap app, List<int> products})> _journal() async {
  final app = testApp();
  final products = <int>[];
  for (final name in const ['Sản phẩm A', 'Sản phẩm B', 'Sản phẩm C']) {
    final id = await app.journal.addProduct(name, CountUnit.tablet, 1);
    await app.journal.addBox(id, 40);
    products.add(id);
  }
  return (app: app, products: products);
}

TimetableViewModel _timetable(AppBootstrap app) {
  final vm = TimetableViewModel(
    schedules: app.scheduleRepository,
    supplements: app.supplementRepository,
    settings: app.settingsRepository,
    pack: app.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<TimeSlotViewModel> _slot(AppBootstrap app, [int? time]) async {
  final vm = TimeSlotViewModel(
    schedules: app.scheduleRepository,
    supplements: app.supplementRepository,
    settings: app.settingsRepository,
    pack: app.pack,
    originalTime: time,
  );
  addTearDown(vm.dispose);
  await pumpEventQueue();
  return vm;
}

int _row(TimeSlotViewModel vm, int product) => vm.rows.indexWhere((r) => r.product.id == product);

Future<List<(int, int)>> _on(AppBootstrap app, String day) async => [
  for (final s in await app.journal.schedulesOn(day)) (s.productId, s.timeOfDay),
];

void main() {
  // Rà soát luồng màn hình 17/12/2026, mục 2.7: đặt lịch từ sản phẩm báo như màn Thêm giờ.
  test('Đặt lịch: báo trùng giờ, báo đang tạm dừng; lần hôm nay đã đánh dấu rồi bỏ lịch thì lịch mới từ mai', () {
    return withClock(Clock.fixed(_now), () async {
      final (:app, :products) = await _journal();
      final id = products.first;
      EditScheduleViewModel open() {
        final vm = EditScheduleViewModel(
          schedules: app.scheduleRepository,
          supplements: app.supplementRepository,
          settings: app.settingsRepository,
          pack: app.pack,
          product: Product(id, 'Sản phẩm A', CountUnit.tablet, 1),
        );
        addTearDown(vm.dispose);
        return vm;
      }

      final sid = await app.journal.addSchedule(id, 480, 1, validFrom: '2026-12-01');
      final vm = open();
      await pumpEventQueue();
      vm.setTimeOfDay(480);
      expect(vm.duplicate?.id, sid);
      vm.setTimeOfDay(600);
      expect(vm.duplicate, isNull);
      vm.setAnytime(true);
      expect(vm.duplicate, isNull);

      // Uống lần 08:00 hôm nay rồi bỏ lịch; đặt lại đúng giờ đó: bắt đầu từ ngày mai, hôm nay không có hai lần.
      await app.journal.skipOccurrence(OccurrenceRef(sid, _today));
      await app.journal.endSchedule(sid, today: _today);
      await pumpEventQueue();
      final again = open();
      await pumpEventQueue();
      again.setTimeOfDay(480);
      await again.save.execute(1);
      expect(again.save.completed, isTrue);
      expect((await app.journal.schedulesOn(_today)).where((s) => s.timeOfDay == 480).map((s) => s.id), [sid]);
      expect((await app.journal.schedulesOn(_tomorrow)).where((s) => s.timeOfDay == 480), hasLength(1));

      final pause = _timetable(app).createPause();
      addTearDown(pause.dispose);
      await pumpEventQueue();
      pause
        ..startPause({id})
        ..setResumeDate(DateTime(2026, 12, 12));
      await pause.pause.execute();
      await pumpEventQueue();
      expect(open().pausedResumeDay, _nextWeek);
    });
  });

  // Rà soát logic các luồng 17/12/2026, mục 9: màn mở qua nửa đêm lưu theo ngày mới.
  group('màn mở trước 0 giờ, lưu sau 0 giờ', () {
    test('Thêm giờ: lịch bắt đầu từ ngày mới; tạm dừng: dừng từ ngày mới', () async {
      var now = DateTime(2026, 12, 17, 23, 58);
      await withClock(Clock(() => now), () async {
        final (:app, :products) = await _journal();
        final id = products.first;
        final slot = await _slot(app);
        final pause = _timetable(app).createPause();
        addTearDown(pause.dispose);
        await pumpEventQueue();

        now = DateTime(2026, 12, 18, 0, 2);
        slot
          ..setTimeOfDay(480)
          ..setTicked(_row(slot, id), true);
        await slot.save.execute();
        expect(slot.save.completed, isTrue);
        expect((await app.journal.schedulesOn('2026-12-17')).where((s) => s.productId == id), isEmpty);
        expect((await app.journal.schedulesOn('2026-12-18')).where((s) => s.productId == id), hasLength(1));

        await pumpEventQueue();
        pause.setSelected(id, true);
        pause.setResumeDate(DateTime(2026, 12, 18)); // chọn từ trước 0 giờ: giờ đã là hôm nay
        expect(pause.resumeDay, '2026-12-19');
        await pause.pause.execute();
        expect(pause.pause.completed, isTrue);
        expect(await app.journal.schedulesOn('2026-12-18'), isEmpty);
        expect(await app.journal.schedulesOn('2026-12-19'), hasLength(1));
      });
    });
  });

  test(
    '08:00 với 3 sản phẩm lưu một lần: Lần uống hôm nay, Chi tiết thấy đúng; đặt từ Chi tiết hiện ở thời gian biểu',
    () {
      return withClock(Clock.fixed(_now), () async {
        final (:app, :products) = await _journal();
        final slot = await _slot(app);
        slot.setTimeOfDay(480);
        for (final id in products) {
          slot.setTicked(_row(slot, id), true);
        }
        await slot.save.execute();
        expect((slot.save.result! as Ok<int>).value, 0);

        final todayDoses = TodayDosesViewModel(
          schedules: app.scheduleRepository,
          supplements: app.supplementRepository,
          settings: app.settingsRepository,
          journalDay: app.journalDayRepository,
          doses: app.supplementDoseRepository,
          pack: app.pack,
          now: () => _now,
        );
        addTearDown(todayDoses.dispose);
        await pumpEventQueue();
        expect([for (final s in todayDoses.schedulesAt(480)) s.productId], unorderedEquals(products));

        for (final id in products) {
          final detail = ProductDetailViewModel(
            productId: id,
            supplements: app.supplementRepository,
            schedules: app.scheduleRepository,
            settings: app.settingsRepository,
            dsld: FakeDsldRepository(const {}),
            pack: app.pack,
          );
          addTearDown(detail.dispose);
          await pumpEventQueue();
          expect([for (final r in detail.schedules) r.schedule.timeOfDay], [480]);
        }

        final detail = ProductDetailViewModel(
          productId: products.first,
          supplements: app.supplementRepository,
          schedules: app.scheduleRepository,
          settings: app.settingsRepository,
          dsld: FakeDsldRepository(const {}),
          pack: app.pack,
        );
        addTearDown(detail.dispose);
        await pumpEventQueue();
        final EditScheduleViewModel edit = detail.createEditSchedule();
        addTearDown(edit.dispose);
        await pumpEventQueue();
        edit.setTimeOfDay(1200);
        await edit.save.execute(1);

        final timetable = _timetable(app);
        await pumpEventQueue();
        expect([for (final s in timetable.timetable.slots) s.timeOfDay], [480, 1200]);
      });
    },
  );

  test('đổi giờ cả nhóm: nhắc theo giờ mới, lần đã ghi không đổi; bỏ một sản phẩm chỉ kết thúc lịch đó', () {
    return withClock(Clock.fixed(_now), () async {
      final (:app, :products) = await _journal();
      final [a, b, _] = products;
      final scheduleA = await app.journal.addSchedule(a, 480, 1, validFrom: '2026-11-01');
      await app.journal.addSchedule(b, 480, 1, validFrom: '2026-11-01');
      await app.supplementDoseRepository.recordScheduledDose(
        schedule: (await app.journal.schedulesOn(_today)).singleWhere((s) => s.id == scheduleA),
        scheduleDay: _today,
        at: _now,
      );
      final logged = (await app.journal.dosesOn(_today)).single;

      final slot = await _slot(app, 480);
      slot.setTimeOfDay(540);
      await slot.save.execute();
      expect((slot.save.result! as Ok<int>).value, 1, reason: 'sản phẩm A đã uống hôm nay');
      expect(await _on(app, _today), [(a, 480), (b, 540)]);
      expect(await _on(app, _tomorrow), [(a, 540), (b, 540)]);
      // Phần nhắc giờ lấy mọi lịch chưa kết thúc kèm khoảng hiệu lực.
      expect([
        for (final s in await app.journal.schedulesFrom(_tomorrow)) (s.productId, s.timeOfDay, s.validFrom),
      ], unorderedEquals([(b, 540, _today), (a, 540, _tomorrow)]));
      final after = (await app.journal.dosesOn(_today)).single;
      expect((after.id, after.at, after.servings), (logged.id, logged.at, logged.servings));

      final edit = await _slot(app, 540);
      edit.setTicked(_row(edit, b), false);
      expect(edit.edits(), hasLength(1));
      await edit.save.execute();
      expect(await _on(app, _tomorrow), [(a, 540)]);
    });
  });

  test('tạm dừng tới ngày X: trước X không có lần uống, ngày hết lùi; từ X chạy lại', () {
    return withClock(Clock.fixed(_now), () async {
      final (:app, :products) = await _journal();
      final [a, b, _] = products;
      await app.journal.addSchedule(a, 480, 2, validFrom: '2026-11-01');
      await app.journal.addSchedule(b, 480, 1, validFrom: '2026-11-01');
      Future<String?> lastDay() async =>
          (await app.journal.listProducts()).singleWhere((p) => p.product.id == a).forecast!.lastDay;
      expect(await lastDay(), '2026-12-24', reason: '40 viên, 2 viên mỗi ngày từ hôm nay');

      final pause = _timetable(app).createPause();
      addTearDown(pause.dispose);
      await pumpEventQueue();
      pause.startPause({a});
      expect(pause.resumeDay, _nextWeek);
      await pause.pause.execute();
      expect(pause.pause.completed, isTrue);

      for (final day in const [_today, _tomorrow, '2026-12-11']) {
        expect(await _on(app, day), [(b, 480)], reason: day);
      }
      expect(await _on(app, _nextWeek), unorderedEquals([(a, 480), (b, 480)]));
      expect(await lastDay(), '2026-12-31');

      final timetable = _timetable(app);
      await pumpEventQueue();
      expect([for (final g in timetable.timetable.paused) (g.productId, g.resumeDay)], [(a, _nextWeek)]);

      // Uống lại ngay thì lịch chạy lại từ hôm nay và hết trạng thái tạm dừng.
      final resume = timetable.createPause();
      addTearDown(resume.dispose);
      await pumpEventQueue();
      await resume.resume.execute(timetable.timetable.paused.single);
      await pumpEventQueue();
      expect(await _on(app, _today), unorderedEquals([(a, 480), (b, 480)]));
      expect(timetable.timetable.paused, isEmpty);
      expect(await lastDay(), '2026-12-24');
    });
  });
}
