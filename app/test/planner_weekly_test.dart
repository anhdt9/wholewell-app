// Lịch kế hoạch đợt 3 (docs/specs/planner.md, thiết kế docs/design/planner.md): lịch theo thứ, ngày kết thúc, không giờ
// cố định. Phần miền và ViewModel dùng bản giả; phần tiêu chí đạt chạy với repository thật trên nhật ký bộ nhớ. Phần
// chuông theo thứ ở phía Android kiểm bằng test JVM (ReminderLogicTest), công thức ngày hết ở journal_db.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show ActivityLevel, Profile, Sex;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/domain/use_cases/reminder_sync_use_case.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/timetable_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/today_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';

import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

/// Thứ hai 07/12/2026 10:00.
final _now = DateTime(2026, 12, 7, 10);
const _today = '2026-12-07';
const _tomorrow = '2026-12-08';

/// Thứ 2, 4, 6 (bit 0, 2, 4).
const _mwf = 1 | 4 | 16;

const _product = Product(4, 'Sản phẩm A', CountUnit.tablet, 1);

Schedule _s(
  int id, {
  int time = 420,
  String from = '2026-11-01',
  String? to,
  int weekdays = allWeekdays,
  bool anytime = false,
  bool remind = true,
  int productId = 4,
}) => Schedule(id, productId, time, 1, from, to, weekdays: weekdays, anytime: anytime, remind: remind);

void main() {
  group('nhóm theo kiểu lặp (miền)', () {
    test('mỗi ngày, theo thứ, không giờ cố định, chỉ hôm nay: mỗi loại một nhóm', () {
      final t = buildTimetable([
        _s(1, time: 480),
        _s(2, time: 420, weekdays: _mwf),
        _s(3, time: 420, weekdays: 2 | 8),
        _s(4, time: 420, weekdays: _mwf, productId: 5),
        _s(5, time: 1200, anytime: true),
        _s(6, time: 1200, anytime: true, weekdays: _mwf),
        _s(7, time: 700, from: _today, to: _tomorrow),
      ], _today);

      expect([for (final s in t.slots) s.timeOfDay], [480]);
      String show(KindSlot s) => '${s.timeOfDay}|${s.weekdays}|${[for (final r in s.rows) r.schedule.id]}';
      expect([for (final s in t.weekly) show(s)], ['420|10|[3]', '420|21|[2, 4]']);
      expect([for (final s in t.anytime) show(s)], ['null|21|[6]', 'null|127|[5]']);
      expect([for (final r in t.onlyToday) r.schedule.id], [7]);
      expect(t.editableAt(480).map((s) => s.id), [1]);
      expect(t.editableAt(420), isEmpty, reason: 'mặc định là giờ mỗi ngày; không có lịch mỗi ngày lúc 07:00');
      expect(t.editableAt(420, weekdays: _mwf).map((s) => s.id), [2, 4], reason: 'giờ theo thứ sửa ở màn một giờ');
      expect(t.editableAt(420, weekdays: 2 | 8).map((s) => s.id), [3]);
      expect(t.editableAt(1200, weekdays: allWeekdays), isEmpty, reason: 'không giờ cố định sửa ở màn của sản phẩm');
    });

    test('lịch có ngày kết thúc xa là đang chạy; sửa được ở màn sản phẩm, không sửa ở màn một giờ', () {
      final ends = _s(1, to: '2027-01-01');
      final t = buildTimetable([ends, _s(2, time: 480, to: _tomorrow, from: '2026-11-01')], _today);
      expect(t.stateOf(1), ScheduleRowState.current);
      expect(t.stateOf(2), ScheduleRowState.untilToday);
      expect(t.runningProducts, {4});
      expect(t.editableAt(420), isEmpty);
      final rows = {for (final r in t.rows) r.schedule.id: r};
      expect(canEditSchedule(rows[1]!, _today), isTrue);
      expect(canEditSchedule(rows[2]!, _today), isFalse);
      expect(
        [
          for (final s in t.openSchedules({4})) s.id,
        ],
        [1],
        reason: 'chỉ lịch còn chạy từ ngày mai',
      );
    });

    test('tạm dừng và uống lại giữ thứ, giờ không giờ và ngày kết thúc', () {
      final weekly = _s(1, weekdays: _mwf, to: '2027-01-01');
      final anytime = _s(2, time: 1200, anytime: true, remind: false);
      final edits = pauseEdits([weekly, anytime], resumeDay: '2026-12-14', today: _today);
      expect(
        [for (final e in edits) '$e'],
        ['stop:1', 'start:4:420:1.0:2026-12-14:to2027-01-01:w21', 'stop:2', 'start:4:1200:1.0:2026-12-14:any:quiet'],
      );
      // Tạm dừng quá ngày kết thúc: bỏ qua lịch đó.
      expect(pauseEdits([weekly], resumeDay: '2027-01-05', today: _today), isEmpty);
    });

    test('xem trước giới hạn: lịch theo thứ chỉ có ngày trúng thứ; lịch đang sửa không tính hai lần', () {
      final other = _s(1, time: 480, weekdays: 2 | 8, productId: 5);
      final result = previewEdits(
        [other],
        [const StartSchedule(productId: 4, timeOfDay: 420, servings: 1, validFrom: _today, weekdays: _mwf)],
        markedToday: const {},
        today: _today,
      );
      // Thứ hai 07/12 và thứ ba 08/12 (mai): thứ hai có lịch mới, thứ ba chỉ có lịch của sản phẩm khác.
      expect([for (final s in result[_today]!) s.productId], [4]);
      expect([for (final s in result[_tomorrow]!) s.productId], [5]);
    });
  });

  group('Đặt lịch theo kiểu lặp (ViewModel)', () {
    ({EditScheduleViewModel vm, FakeScheduleRepository schedules}) make({
      Schedule? existing,
      List<Schedule> upcoming = const [],
      SupplementCatalog catalog = emptySupplementCatalog,
      SettingsData settings = SettingsData.empty,
    }) {
      final schedules = FakeScheduleRepository()
        ..setDay(_today, (
          schedules: [
            for (final s in upcoming)
              if (s.runsOn(_today)) s,
          ],
          occurrences: const [],
        ))
        ..setFrom(_today, upcoming);
      final vm = EditScheduleViewModel(
        schedules: schedules,
        supplements: FakeSupplementRepository(catalog),
        settings: FakeSettingsRepository(settings),
        pack: testPack,
        product: _product,
        existing: existing,
      );
      addTearDown(vm.dispose);
      return (vm: vm, schedules: schedules);
    }

    test('theo thứ: phải chọn ít nhất một thứ; chọn đủ 7 thứ là mỗi ngày; lưu ghi đúng thứ và ngày kết thúc', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:vm, :schedules) = make();
        expect((vm.weekly, vm.canSave, vm.effectiveWeekdays), (false, true, allWeekdays));
        vm.setWeekly(true);
        expect((vm.weekdaysMissing, vm.canSave), (true, false));
        for (final i in [0, 2, 4]) {
          vm.toggleWeekday(i);
        }
        expect((vm.weekdaysMissing, vm.canSave, vm.effectiveWeekdays), (false, true, _mwf));
        vm
          ..setEndDay('2026-12-31')
          ..setTimeOfDay(540);
        await vm.save.execute(1);
        expect(schedules.calls, ['add:4:540:1.0:$_today:to2027-01-01:w$_mwf']);

        for (final i in [1, 3, 5, 6]) {
          vm.toggleWeekday(i);
        }
        expect(vm.effectiveWeekdays, allWeekdays, reason: 'đủ 7 thứ');
      });
    });

    test('không giờ cố định: nhắc là tùy chọn; giờ nhắc lưu cùng lịch', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:vm, :schedules) = make();
        vm.setAnytime(true);
        await vm.save.execute(2);
        expect(schedules.calls.last, allOf(startsWith('add:4:'), endsWith(':any:quiet')));
        vm
          ..setRemind(true)
          ..setTimeOfDay(20 * 60);
        await vm.save.execute(2);
        expect(schedules.calls.last, 'add:4:1200:2.0:$_today:any');
      });
    });

    test('ngày kết thúc trước ngày bắt đầu: chưa lưu được; sửa lịch có sẵn thì bỏ Bắt đầu và giữ kiểu', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:vm, schedules: _) = make();
        vm
          ..setStartDay('2026-12-20')
          ..setEndDay('2026-12-10');
        expect((vm.endBeforeStart, vm.canSave), (true, false));
        vm.setEndDay('2026-12-20');
        expect(vm.canSave, isTrue, reason: 'kết thúc đúng ngày bắt đầu là một ngày');

        final existing = _s(9, weekdays: _mwf, to: '2027-01-01');
        final edit = make(existing: existing, upcoming: [existing]);
        expect((edit.vm.weekly, edit.vm.weekdays, edit.vm.endDay, edit.vm.anytime), (true, _mwf, '2026-12-31', false));
        await edit.vm.save.execute(3);
        expect(edit.schedules.calls, ['update:9:420:3.0:$_today:w$_mwf:timed:remind:end2027-01-01']);
        edit.vm.setEndDay(null);
        await edit.vm.save.execute(3);
        expect(edit.schedules.calls.last, endsWith(':endnone'));
      });
    });

    test('lặp theo thứ mà khoảng ngày không có thứ nào đã chọn: chưa lưu được (rà soát luồng 21/12/2026, mục 5)', () {
      withClock(Clock.fixed(_now), () {
        final (:vm, schedules: _) = make();
        void only(int mask) {
          vm.setWeekly(true);
          for (var i = 0; i < 7; i++) {
            if ((vm.weekdays >> i) & 1 != (mask >> i) & 1) vm.toggleWeekday(i);
          }
          expect(vm.weekdays, mask);
        }

        // Thứ hai 07/12 đến hết thứ ba 08/12, chỉ chủ nhật: không có lần nào.
        only(1 << 6);
        vm.setEndDay('2026-12-08');
        expect((vm.noRunInRange, vm.canSave), (true, false));
        vm.setEndDay('2026-12-13');
        expect((vm.noRunInRange, vm.canSave), (false, true), reason: 'chủ nhật 13/12 là một lần');
        vm.setEndDay(null);
        expect(vm.noRunInRange, isFalse, reason: 'không ngày kết thúc');

        // Bắt đầu thứ tư 09/12 đến hết thứ sáu 11/12, chỉ thứ bảy, chủ nhật.
        only((1 << 5) | (1 << 6));
        vm
          ..setStartDay('2026-12-09')
          ..setEndDay('2026-12-11');
        expect(vm.noRunInRange, isTrue);
        vm.toggleWeekday(4);
        expect(vm.noRunInRange, isFalse, reason: 'thêm thứ sáu');
      });
    });

    test('giới hạn an toàn theo thứ: chỉ xét các thứ lịch chạy; ghi thứ bị vượt', () {
      withClock(Clock.fixed(_now), () {
        // Lịch của sản phẩm khác (mỗi ngày 40 mg kẽm): thêm 1 viên 15 mg thì vượt 40 mg vào thứ lịch chạy.
        const zinc = ProductIngredient(
          id: 1,
          productId: 4,
          nutrientId: 'zinc',
          freeName: null,
          form: 'unknown',
          amountPerServing: 15,
          unit: 'mg',
          labelAmount: 15,
          labelUnit: 'mg',
          isCompound: false,
          origin: IngredientOrigin.manual,
          confirmed: true,
        );
        const zinc2 = ProductIngredient(
          id: 2,
          productId: 5,
          nutrientId: 'zinc',
          freeName: null,
          form: 'unknown',
          amountPerServing: 30,
          unit: 'mg',
          labelAmount: 30,
          labelUnit: 'mg',
          isCompound: false,
          origin: IngredientOrigin.manual,
          confirmed: true,
        );
        ProductSummary summary(Product p) => ProductSummary(
          product: p,
          validRemaining: 30,
          expiredRemaining: 0,
          nearestExpiryMonth: null,
          estimatedDaysLeft: null,
          isLowStock: false,
        );
        final catalog = (
          products: [summary(_product), summary(const Product(5, 'Sản phẩm B', CountUnit.tablet, 1))],
          ingredients: {
            4: [zinc],
            5: [zinc2],
          },
        );
        const profile = Profile(
          ageYears: 30,
          sex: Sex.male,
          heightCm: 170,
          weightKg: 65,
          activityLevel: ActivityLevel.active,
        );
        final other = _s(1, productId: 5, weekdays: 2 | 8); // B chạy thứ 3 và thứ 5
        final (:vm, schedules: _) = make(
          upcoming: [other],
          catalog: catalog,
          settings: const SettingsData(profile: profile),
        );
        vm.setWeekly(true);
        // A (15 mg) vào thứ 2 và thứ 3: thứ 3 cộng 30 mg của B thành 45 mg, vượt 40 mg; thứ 2 chỉ có 15 mg.
        vm
          ..toggleWeekday(0)
          ..toggleWeekday(1);
        final report = vm.ulReport(1);
        expect(report, hasLength(1));
        expect(report.single.flag.nutrientId, 'zinc');
        expect(report.single.weekdays, 2, reason: 'chỉ thứ ba (bit 1) bị vượt');
        // Chỉ thứ hai: không vượt.
        vm.toggleWeekday(1);
        expect(vm.ulReport(1), isEmpty);
      });
    });
  });

  group('Lần uống hôm nay theo thứ và không giờ (ViewModel)', () {
    TodayDosesViewModel make(List<Schedule> all, {List<Occurrence> occurrences = const []}) {
      final schedules = FakeScheduleRepository()
        ..setDay(_today, (
          schedules: [
            for (final s in all)
              if (s.runsOn(_today)) s,
          ],
          occurrences: occurrences,
        ))
        ..setFrom(_today, all);
      final vm = TodayDosesViewModel(
        schedules: schedules,
        supplements: FakeSupplementRepository(emptySupplementCatalog),
        settings: FakeSettingsRepository(SettingsData.empty),
        journalDay: FakeJournalDayRepository(),
        doses: FakeSupplementDoseRepository(),
        pack: testPack,
        now: () => _now,
      );
      addTearDown(vm.dispose);
      return vm;
    }

    test('chỉ hiện lịch trúng thứ hôm nay; lịch không giờ nằm riêng, lúc nào cũng đánh dấu được', () {
      final vm = make([
        _s(1, time: 480), // mỗi ngày
        _s(2, time: 540, weekdays: 2 | 8), // thứ 3, 5: không phải thứ hai
        _s(3, time: 600, weekdays: 1), // thứ hai
        _s(4, time: 1200, anytime: true),
      ]);
      expect(vm.times, [480, 600]);
      expect([for (final s in vm.anytimeSchedules) s.id], [4]);
      expect(vm.schedulesAt(1200), isEmpty, reason: 'lịch không giờ không nằm trong giờ nào');
      // 10:00: lịch 20:00 chưa tới giờ nhưng lịch không giờ vẫn đánh dấu được.
      expect(vm.phaseOf(vm.anytimeSchedules.single, _now), ScheduleWindowPhase.inWindow);
      expect(vm.phaseOf(vm.anytimeSchedules.single, DateTime(2026, 12, 7, 23, 50)), ScheduleWindowPhase.inWindow);
    });

    test('có lịch nhưng hôm nay không trúng thứ nào: báo hôm nay không có lần uống', () {
      final vm = make([_s(1, weekdays: 2)]);
      expect(vm.schedules, isEmpty);
      expect(vm.noneToday, isTrue);
      expect(make(const []).noneToday, isFalse);
    });
  });

  group('nhắc giờ theo thứ (ReminderSyncUseCase)', () {
    test('mang theo thứ của từng lịch; lịch không giờ chỉ có chuông khi bật nhắc', () {
      final slots = ReminderSyncUseCase.slots(
        schedules: [
          _s(1, time: 420, weekdays: _mwf),
          _s(2, time: 420),
          _s(3, time: 1200, anytime: true, remind: false),
          _s(4, time: 1260, anytime: true, weekdays: 2),
        ],
        products: const [],
      );
      expect([for (final s in slots) s.timeOfDayMinutes], [420, 1260]);
      expect([for (final e in slots.first.entries) (e.scheduleId, e.weekdays)], [(1, _mwf), (2, allWeekdays)]);
      expect(slots.last.entries.single, const ReminderEntry(scheduleId: 4, validFrom: '2026-11-01', weekdays: 2));
    });
  });

  group('màn Đặt lịch', () {
    testWidgets('Theo thứ hiện 7 ô thứ, báo chưa chọn và tắt Lưu; chọn xong lưu được', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        usePhoneViewport(tester, size: const Size(400, 1800));
        final schedules = FakeScheduleRepository()..setDay(_today, (schedules: const [], occurrences: const []));
        final vm = EditScheduleViewModel(
          schedules: schedules,
          supplements: FakeSupplementRepository(emptySupplementCatalog),
          settings: FakeSettingsRepository(),
          pack: testPack,
          product: _product,
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, EditScheduleScreen(viewModel: vm));
        expect(find.text('Lặp lại'), findsOneWidget);
        expect(find.text('T2'), findsNothing);

        await tester.tap(find.text('Theo thứ'));
        await tester.pumpAndSettle();
        for (final label in ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        expect(find.text('Chọn ít nhất một thứ.'), findsOneWidget);
        bool saveEnabled() => tester.widget<TextButton>(find.widgetWithText(TextButton, 'Lưu')).onPressed != null;
        expect(saveEnabled(), isFalse);

        await tester.tap(find.text('T2'));
        await tester.tap(find.text('T4'));
        await tester.pumpAndSettle();
        expect(find.text('Chọn ít nhất một thứ.'), findsNothing);
        expect(saveEnabled(), isTrue);
      });
    });

    testWidgets('Không có giờ cố định ẩn ô giờ; công tắc nhắc hiện ô giờ nhắc', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        usePhoneViewport(tester, size: const Size(400, 1800));
        final vm = EditScheduleViewModel(
          schedules: FakeScheduleRepository()..setDay(_today, (schedules: const [], occurrences: const [])),
          supplements: FakeSupplementRepository(emptySupplementCatalog),
          settings: FakeSettingsRepository(),
          pack: testPack,
          product: _product,
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, EditScheduleScreen(viewModel: vm));
        expect(find.text('Giờ uống'), findsOneWidget);

        await tester.tap(find.text('Không có giờ cố định'));
        await tester.pumpAndSettle();
        expect(find.text('Giờ uống'), findsNothing);
        expect(find.text('Giờ nhắc'), findsNothing);
        expect(find.text('Nhắc nếu chưa uống'), findsOneWidget);

        await tester.tap(find.text('Nhắc nếu chưa uống'));
        await tester.pumpAndSettle();
        expect(find.text('Giờ nhắc'), findsOneWidget);
      });
    });
  });

  group('tiêu chí đạt trên dữ liệu thật', () {
    Future<({AppBootstrap app, int product})> journal() async {
      final app = testApp();
      final pid = await app.journal.addProduct('Sản phẩm A', CountUnit.tablet, 1);
      await app.journal.addBox(pid, 40);
      return (app: app, product: pid);
    }

    EditScheduleViewModel editor(AppBootstrap app, int product) {
      final vm = EditScheduleViewModel(
        schedules: app.scheduleRepository,
        supplements: app.supplementRepository,
        settings: app.settingsRepository,
        pack: app.pack,
        product: Product(product, 'Sản phẩm A', CountUnit.tablet, 1),
      );
      addTearDown(vm.dispose);
      return vm;
    }

    Future<List<int>> ids(AppBootstrap app, String day) async => [
      for (final s in await app.journal.schedulesOn(day)) s.id,
    ];

    test('lịch thứ 2, 4, 6: ngày khác không có lần uống; qua ngày kết thúc hết; ngày hết tính theo thứ', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await journal();
        final vm = editor(app, product);
        await pumpEventQueue();
        vm
          ..setWeekly(true)
          ..toggleWeekday(0)
          ..toggleWeekday(2)
          ..toggleWeekday(4)
          ..setEndDay('2026-12-11')
          ..setTimeOfDay(420);
        await vm.save.execute(4);
        expect(vm.save.error, isFalse);
        await pumpEventQueue();

        final id = (await app.journal.schedulesOn(_today)).single.id;
        expect(await ids(app, '2026-12-07'), [id], reason: 'thứ hai');
        expect(await ids(app, '2026-12-08'), isEmpty, reason: 'thứ ba');
        expect(await ids(app, '2026-12-09'), [id], reason: 'thứ tư');
        expect(await ids(app, '2026-12-11'), [id], reason: 'thứ sáu, ngày kết thúc');
        expect(await ids(app, '2026-12-14'), isEmpty, reason: 'thứ hai sau ngày kết thúc');
        // Lần uống của ngày không trúng thứ không có trong lịch hôm đó.
        expect((await app.scheduleRepository.readDay('2026-12-08')).schedules, isEmpty);
        // Chỉ ba lần (07, 09, 11/12) trước ngày kết thúc: 40 viên, 12 viên dùng, vẫn còn đủ tới hết lịch.
        final summary = (await app.journal.listProducts()).single;
        expect(summary.forecast!.kind, StockForecastKind.wholeSchedule);
      });
    });

    test(
      'Thêm giờ theo thứ (đặc tả slot-weekly): ghi đúng thứ; đổi thứ khi sửa; bỏ cả giờ chỉ kết thúc đúng thứ đó',
      () async {
        await withClock(Clock.fixed(_now), () async {
          final (:app, :product) = await journal();
          final b = await app.journal.addProduct('Sản phẩm B', CountUnit.tablet, 1);
          await app.journal.addBox(b, 40);
          await app.journal.addSchedule(product, 480, 1, validFrom: _today); // mỗi ngày, cùng giờ: không bị đụng tới
          final timetable = TimetableViewModel(
            schedules: app.scheduleRepository,
            supplements: app.supplementRepository,
            settings: app.settingsRepository,
            pack: app.pack,
          );
          addTearDown(timetable.dispose);
          Future<TimeSlotViewModel> slot([int? time, int weekdays = allWeekdays]) async {
            final vm = TimeSlotViewModel(
              schedules: app.scheduleRepository,
              supplements: app.supplementRepository,
              settings: app.settingsRepository,
              pack: app.pack,
              originalTime: time,
              originalWeekdays: weekdays,
            );
            addTearDown(vm.dispose);
            await pumpEventQueue();
            return vm;
          }

          Future<Set<int>> on(String day) async => {for (final s in await app.journal.schedulesOn(day)) s.productId};

          // Thêm: thứ 2, 4, 6 lúc 08:00 cho sản phẩm B.
          final add = await slot();
          add
            ..setTimeOfDay(480)
            ..setWeekly(true)
            ..toggleWeekday(0)
            ..toggleWeekday(2)
            ..toggleWeekday(4)
            ..setTicked(add.rows.indexWhere((r) => r.product.id == b), true);
          await add.save.execute();
          expect(add.save.error, isFalse);
          expect(await on('2026-12-07'), {product, b}, reason: 'thứ hai');
          expect(await on('2026-12-08'), {product}, reason: 'thứ ba: chỉ lịch mỗi ngày');
          expect(await on('2026-12-09'), {product, b}, reason: 'thứ tư');

          // Sửa: mở đúng (08:00, thứ 2·4·6): chỉ có B; bỏ thứ hai, còn thứ tư và thứ sáu.
          final edit = await slot(480, _mwf);
          expect(
            [
              for (final r in edit.rows)
                if (r.existing != null) r.product.id,
            ],
            [b],
          );
          edit.toggleWeekday(0);
          expect(edit.effectiveWeekdays, 4 | 16);
          await edit.save.execute();
          expect(edit.save.error, isFalse);
          expect(await on('2026-12-07'), {product}, reason: 'thứ hai không còn B từ hôm nay');
          expect(await on('2026-12-09'), {product, b});
          expect(await on('2026-12-14'), {product}, reason: 'thứ hai tuần sau');
          expect(await on('2026-12-16'), {product, b});

          // Bỏ cả giờ ở (08:00, thứ 4·6): B hết; lịch mỗi ngày của sản phẩm A còn.
          final remove = await slot(480, 4 | 16);
          await remove.removeAll.execute();
          expect(remove.removeAll.error, isFalse);
          expect(await on('2026-12-09'), {product});
          expect(await on('2026-12-11'), {product});
        });
      },
    );

    test('ngày hết với lịch theo thứ không kết thúc: chỉ trừ vào các thứ có lịch', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await journal();
        await app.journal.addSchedule(product, 420, 4, validFrom: _today, weekdays: _mwf);
        final summary = (await app.journal.listProducts()).single;
        // Thứ 2, 4, 6 từ 07/12: 7, 9, 11, 14, 16, 18, 21, 23, 25, 28/12 dùng hết 40 viên; lần kế (30/12) không đủ.
        expect(summary.forecast!.lastDay, '2026-12-29');
      });
    });

    test('lịch không giờ cố định: có trong danh sách ngày; đánh dấu ghi giờ thực và trừ kho', () async {
      await withClock(Clock.fixed(_now), () async {
        final (:app, :product) = await journal();
        final id = await app.journal.addSchedule(product, 0, 2, validFrom: _today, anytime: true, remind: false);
        final day = await app.scheduleRepository.readDay(_today);
        expect(day.schedules.single.anytime, isTrue);

        final taken = DateTime(2026, 12, 7, 15, 42);
        await app.supplementDoseRepository.recordScheduledDose(
          schedule: day.schedules.single,
          scheduleDay: _today,
          at: taken,
        );
        final dose = (await app.journal.dosesOn(_today)).single;
        expect((dose.at.hour, dose.at.minute), (15, 42), reason: 'ghi giờ thực, không phải giờ lịch');
        expect((await app.journal.occurrencesOn(_today)).single.scheduleId, id);
        expect((await app.journal.listProducts()).single.validRemaining, 38);
      });
    });
  });
}
