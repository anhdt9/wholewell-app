// Lịch tập (docs/specs/planner.md, đợt 4; docs/design/planner.md, "Đợt 4. Lịch tập"): buổi theo lịch và trạng thái,
// tổng theo lịch của tuần, màn Lịch tập ("Đã tập" một lần, Hoàn tác, Bỏ qua), thẻ ở Hôm nay, biểu mẫu lịch, màn Thêm buổi
// tập (giờ chưa tới thành lịch một lần, "Thay cho buổi theo lịch"), nhắc giờ gửi phần Android.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/workout_plans.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/workout_plan/view_models/workout_plan_form_view_model.dart';
import 'package:wholewell/ui/workout_plan/view_models/workout_plans_view_model.dart';
import 'package:wholewell/ui/workout_plan/widgets/workout_plan_form_screen.dart';
import 'package:wholewell/ui/workout_plan/widgets/workout_plans_screen.dart';

import 'helpers/pump_app.dart';

import 'package:wholewell/ui/design_system/tokens.dart';

/// Thứ hai 14/12/2026, 17:30.
final _now = DateTime(2026, 12, 14, 17, 30);
const _today = '2026-12-14';

/// Thứ 2, 4, 6.
const _monWedFri = 1 | 4 | 16;

/// Đạp xe nhẹ (MET 4, vừa) 20 phút, tập tạ nhiều bài (MET 3,5, tăng cơ) 40 phút.
const _bike = WorkoutPlanItem('01010', 20);
const _weights = WorkoutPlanItem('02054', 40);

const _gym = WorkoutPlanInput(
  name: 'Gym',
  timeOfDay: 18 * 60,
  weekdays: _monWedFri,
  validFrom: '2026-12-01',
  items: [_bike, _weights],
);

WorkoutPlan _plan({int id = 1, int weekdays = _monWedFri, String validFrom = '2026-12-01', String? validTo}) =>
    WorkoutPlan(
      id: id,
      name: 'Gym',
      timeOfDay: 18 * 60,
      weekdays: weekdays,
      validFrom: validFrom,
      validTo: validTo,
      items: const [_bike, _weights],
    );

WorkoutRecord _logged(int id, String day, {required int planId}) => WorkoutRecord(
  id,
  DateTime.parse('${day}T18:00:00'),
  day,
  WorkoutEntry(activityCode: _bike.activityCode, minutes: 20, day: day),
  plan: (planId: planId, day: day),
);

Future<AppBootstrap> _ready({FakeNotificationService? notifications}) async {
  final state = testApp(repo: memoryJournalRepository(), notifications: notifications);
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

WorkoutPlansViewModel _plansVm(AppBootstrap state) {
  final vm = WorkoutPlansViewModel(
    plans: state.workoutPlanRepository,
    settings: state.settingsRepository,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

void main() {
  group('buổi theo lịch (hàm thuần)', () {
    test(
      'trạng thái: chưa đánh dấu, đã tập khi có buổi tập thuộc nó, bỏ qua; ngày không có lịch thì không có buổi',
      () {
        final p = _plan();
        expect(
          planSessionsOn('2026-12-15', plans: [p], skips: const [], logged: const []),
          isEmpty,
          reason: 'thứ ba',
        );
        final pending = planSessionsOn(_today, plans: [p], skips: const [], logged: const []).single;
        expect((pending.status, pending.scheduledAt), (PlanSessionStatus.pending, DateTime(2026, 12, 14, 18)));
        final done = planSessionsOn(
          _today,
          plans: [p],
          skips: const [],
          logged: [_logged(9, _today, planId: 1)],
        ).single;
        expect((done.status, done.logged.single.id), (PlanSessionStatus.done, 9));
        final skipped = planSessionsOn(_today, plans: [p], skips: const [(planId: 1, day: _today)], logged: const []);
        expect(skipped.single.status, PlanSessionStatus.skipped);
      },
    );

    test('chưa đánh dấu: 7 ngày trước, mới nhất trước; buổi đã tập hay bỏ qua không có', () {
      final p = _plan();
      final list = unmarkedPlanSessions(
        _today,
        plans: [p],
        skips: const [(planId: 1, day: '2026-12-09')],
        logged: const [],
      );
      expect([for (final s in list) s.day], ['2026-12-11', '2026-12-07']);
    });

    test('tổng theo lịch tuần này: thứ 2, 4, 6 mỗi buổi 20 phút đạp xe (tạ chỉ tính ngày tăng cơ) thì 60 phút, tăng cơ '
        '3 ngày', () {
      final w = plannedWeek(testPack, '2026-12-16', plans: [_plan()], custom: const []);
      expect((w.summary.moderateEquivalentMinutes, w.summary.strengthDays, w.unknown), (60.0, 3, 0));
      const unknown = WorkoutPlan(
        id: 2,
        timeOfDay: 600,
        validFrom: '2026-12-01',
        items: [WorkoutPlanItem('custom:99', 30)],
      );
      expect(plannedWeek(testPack, _today, plans: [unknown], custom: const []).unknown, 7);
    });

    test('"Đã tập" / "Tập sớm?": chưa tới giờ thì ghi giờ hiện tại; tới giờ thì giờ lịch', () {
      final s = planSessionsOn(_today, plans: [_plan()], skips: const [], logged: const []).single;
      expect(isWorkoutSessionEarly(s, _now), isTrue);
      expect(isWorkoutSessionEarly(s, DateTime(2026, 12, 14, 18)), isFalse);
      expect(planLogTime(s, _now), DateTime(2026, 12, 14, 17, 30));
      expect(planLogTime(s, DateTime(2026, 12, 14, 19)), DateTime(2026, 12, 14, 18));
    });

    test('Các lịch: bỏ lịch đã hết hạn và bản cũ đã bị bản sửa thay (bản cũ vẫn là lịch của buổi hôm nay)', () {
      const old = WorkoutPlan(
        id: 1,
        name: 'Gym',
        timeOfDay: 18 * 60,
        validFrom: '2026-12-01',
        validTo: '2026-12-15',
        items: [_bike],
        replacedBy: 2,
      );
      final next = _plan(id: 2, weekdays: allWeekdays, validFrom: '2026-12-15');
      final ended = _plan(id: 3, validTo: _today);
      expect(
        [
          for (final p in listedPlans([old, next, ended], _today)) p.id,
        ],
        [2],
      );
      expect(
        [
          for (final s in planSessionsOn(_today, plans: [old, next], skips: const [], logged: const [])) s.plan.id,
        ],
        [1],
        reason: 'buổi hôm nay theo bản cũ',
      );
    });

    test('nhắc giờ: lịch có nhắc chưa hết hạn; lịch đã đánh dấu hôm nay', () {
      const off = WorkoutPlan(id: 3, timeOfDay: 600, validFrom: '2026-12-01', remind: false, items: [_bike]);
      final ended = _plan(id: 4, validTo: _today);
      expect(
        [
          for (final p in remindedPlans([_plan(), off, ended], _today)) p.id,
        ],
        [1],
      );
      expect(handledPlanIds(_today, plans: [_plan()], skips: const [], logged: [_logged(9, _today, planId: 1)]), [1]);
    });
  });

  testWidgets('Lịch tập: chưa tới giờ hiện "Tập sớm?", ghi một lần, Hoàn tác bỏ; tới giờ hiện "Đã tập"', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final state = await _ready();
      final id = await state.journal.addWorkoutPlan(_gym);
      await pumpApp(tester, state, WorkoutPlansScreen(viewModel: _plansVm(state)), settle: false);
      await _settle(tester);
      await tester.pumpAndSettle();

      expect(find.text('18:00 · Gym'), findsOneWidget);
      expect(find.text('Chưa đánh dấu'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Tập sớm?').first);
      await _settle(tester);
      await tester.pumpAndSettle();
      final logged = await state.journal.workoutsOn(_today);
      expect(
        [for (final w in logged) (w.workout.activityCode, w.plan)],
        [(_bike.activityCode, (planId: id, day: _today)), (_weights.activityCode, (planId: id, day: _today))],
      );
      expect(find.textContaining('Đã tập lúc 17:30'), findsOneWidget);
      expect(find.text('Đã ghi buổi tập 18:00'), findsOneWidget);

      await tester.tap(find.text('Hoàn tác'));
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(await state.journal.workoutsOn(_today), isEmpty);

      // Buổi 17:00 đã qua (lúc 17:30) hiện "Đã tập".
      await state.journal.addWorkoutPlan(
        const WorkoutPlanInput(
          name: 'Chiều',
          timeOfDay: 17 * 60,
          weekdays: allWeekdays,
          validFrom: _today,
          items: [_bike],
        ),
      );
      await _settle(tester);
      await tester.pumpAndSettle();
      final afternoonCard = find.ancestor(of: find.text('17:00 · Chiều'), matching: find.byType(GroupCard));
      final gymTodayCard = find.ancestor(of: find.text('18:00 · Gym'), matching: find.byType(GroupCard));
      expect(find.descendant(of: afternoonCard, matching: find.widgetWithText(FilledButton, 'Đã tập')), findsOneWidget);
      expect(
        find.descendant(of: gymTodayCard, matching: find.widgetWithText(OutlinedButton, 'Tập sớm?')),
        findsOneWidget,
      );

      // Cả tuần: _gym (20 phút vừa x 3 + tập tạ 3 ngày) + Chiều (20 phút vừa x 7 ngày).
      final week = find.text('200 phút vận động vừa (tương đương) · Tập tăng cơ 3 ngày');
      await tester.scrollUntilVisible(week, 300);
      expect(week, findsOneWidget);
    });
  });

  // Rà soát code và luồng 18/12/2026, mục 8.
  testWidgets('Lịch tập: chỉ còn buổi hôm qua chưa đánh dấu (lịch đã hết) thì vẫn có nút thêm lịch', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final state = await _ready();
      await state.journal.addWorkoutPlan(
        const WorkoutPlanInput(
          name: 'Hôm qua',
          timeOfDay: 7 * 60,
          weekdays: allWeekdays,
          validFrom: '2026-12-13',
          validTo: _today,
          items: [_bike],
        ),
      );
      await pumpApp(tester, state, WorkoutPlansScreen(viewModel: _plansVm(state)), settle: false);
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa có lịch tập.'), findsNothing, reason: 'màn đang hiện buổi chưa đánh dấu');
      expect(find.byType(ExtendedFab), findsOneWidget);
    });
  });

  testWidgets('Lịch tập: Bỏ qua từ menu; Đánh dấu lại trả về chưa đánh dấu; chưa có lịch thì mời thêm', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final state = await _ready();
      await pumpApp(tester, state, WorkoutPlansScreen(viewModel: _plansVm(state)), settle: false);
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa có lịch tập.'), findsOneWidget);

      final id = await state.journal.addWorkoutPlan(_gym);
      await _settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Thao tác khác cho buổi 18:00').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ qua').last);
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(await state.journal.workoutPlanSkipsBetween(_today, _today), [(planId: id, day: _today)]);
      expect(find.text('Đã bỏ qua'), findsOneWidget);

      await tester.tap(find.text('Đánh dấu lại'));
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(await state.journal.workoutPlanSkipsBetween(_today, _today), isEmpty);
    });
  });

  testWidgets('Hôm nay: thẻ "Buổi tập theo lịch" hiện "Tập sớm?" trước giờ, "Đã tập" khi tới giờ; tắt thì ẩn', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final state = await _ready();
      await state.journal.addWorkoutPlan(_gym);
      await pumpApp(tester, state, testTodayScreen(state), settle: false);
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Buổi tập theo lịch'), findsOneWidget);
      expect(find.text('2 hoạt động · 60 phút'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Tập sớm?'));
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(await state.journal.workoutsOn(_today), hasLength(2));
      expect(find.text('Buổi tập theo lịch'), findsNothing);

      // Buổi 17:00 đã tới giờ lúc 17:30 hiện nút "Đã tập".
      await state.journal.addWorkoutPlan(
        const WorkoutPlanInput(timeOfDay: 17 * 60, validFrom: _today, validTo: '2026-12-15', items: [_bike]),
      );
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('17:00 · Buổi tập'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Đã tập'), findsOneWidget);
      await state.settingsRepository.setShowPlanCard(false);
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Buổi tập theo lịch'), findsNothing);
    });
  });

  test(
    'biểu mẫu lịch: lặp theo thứ mà khoảng ngày không có thứ nào đã chọn thì chưa lưu được (rà soát 21/12)',
    () async {
      await withClock(Clock.fixed(_now), () async {
        final state = await _ready();
        final vm = WorkoutPlanFormViewModel(
          plans: state.workoutPlanRepository,
          settings: state.settingsRepository,
          pack: state.pack,
        );
        addTearDown(vm.dispose);
        vm
          ..addItem(_bike.activityCode)
          ..setWeekly(true);
        for (var i = 0; i < 7; i++) {
          if (((vm.weekdays >> i) & 1 == 1) != (i == 6)) vm.toggleWeekday(i);
        }
        // Thứ hai 14/12 đến hết thứ ba 15/12, chỉ chủ nhật.
        vm.setEndDay('2026-12-15');
        expect((vm.noRunInRange, vm.canSave), (true, false));
        vm.setEndDay('2026-12-20');
        expect((vm.noRunInRange, vm.canSave), (false, true));
      });
    },
  );

  test(
    'biểu mẫu lịch: phải có hoạt động, số phút 1–600; lưu thêm lịch; sửa khi hôm nay đã tập thì từ ngày mai',
    () async {
      await withClock(Clock.fixed(_now), () async {
        final state = await _ready();
        final vm = WorkoutPlanFormViewModel(
          plans: state.workoutPlanRepository,
          settings: state.settingsRepository,
          pack: state.pack,
        );
        addTearDown(vm.dispose);
        expect(vm.canSave, isFalse);
        vm.addItem(_bike.activityCode);
        vm.setMinutes(0, '601');
        expect(vm.canSave, isFalse);
        vm.setMinutes(0, '25');
        vm
          ..setWeekly(true)
          ..toggleWeekday(0);
        expect(vm.weekdaysMissing, isFalse);
        await vm.save.execute();
        expect(vm.save.completed, isTrue);
        final saved = (await state.journal.workoutPlansFrom(_today)).single;
        expect((saved.weekdays, saved.totalMinutes, saved.validFrom, saved.name), (126, 25, _today, null));

        await state.journal.logWorkoutPlanSession(
          (planId: saved.id, day: _today),
          items: saved.items,
          startAt: DateTime(2026, 12, 14, 9),
        );
        final edit = WorkoutPlanFormViewModel(
          plans: state.workoutPlanRepository,
          settings: state.settingsRepository,
          pack: state.pack,
          editing: saved,
        );
        addTearDown(edit.dispose);
        edit.setMinutes(0, '45');
        await edit.save.execute();
        final change = (edit.save.result! as Ok<WorkoutPlanChange?>).value!;
        expect(change.effectiveFrom, '2026-12-15');
      });
    },
  );

  test(
    'Thêm buổi tập: giờ chưa tới hôm nay thành lịch một lần, không ghi nhật ký; "Thay cho" gắn vào buổi theo lịch',
    () async {
      await withClock(Clock.fixed(_now), () async {
        final state = await _ready();
        WorkoutLogViewModel vm() {
          final v = WorkoutLogViewModel(
            journalDay: state.journalDayRepository,
            activities: state.activityRepository,
            viewedDay: state.viewedDay,
            settings: state.settingsRepository,
            pack: state.pack,
            plans: state.workoutPlanRepository,
          );
          addTearDown(v.dispose);
          return v;
        }

        final future = vm()..setTime(19, 0);
        expect(future.plansOneOff, isTrue);
        await future.save.execute((entry: WorkoutEntry(activityCode: _bike.activityCode, minutes: 30), replace: null));
        expect(await state.journal.workoutsOn(_today), isEmpty);
        final once = (await state.journal.workoutPlansFrom(_today)).single;
        expect((once.oneOff, once.timeOfDay, once.totalMinutes), (true, 19 * 60, 30));

        final id = await state.journal.addWorkoutPlan(_gym);
        final log = vm()..setTime(17, 0);
        await state.workoutPlanRepository.watch(_today, () {}).refresh();
        await Future<void>.delayed(Duration.zero);
        final match = log.matchingSession(_weights.activityCode);
        expect(match?.plan.id, id);
        await log.save.execute((entry: WorkoutEntry(activityCode: _weights.activityCode, minutes: 35), replace: match));
        expect((await state.journal.workoutsOn(_today)).single.plan, (planId: id, day: _today));
      });
    },
  );

  test('tìm hoạt động không cần dấu, bỏ khoảng trắng thừa; thêm hoạt động vào lịch có sẵn 30 phút (mục 4.2)', () async {
    final state = await _ready();
    final log = WorkoutLogViewModel(
      journalDay: state.journalDayRepository,
      settings: state.settingsRepository,
      activities: state.activityRepository,
      viewedDay: state.viewedDay,
      pack: state.pack,
    );
    addTearDown(log.dispose);
    List<String> codes(String q) => [for (final a in log.activities(q)) a.code];
    expect(codes('di bo'), isNotEmpty);
    expect(codes('  di bo '), codes('đi bộ'));

    final form = WorkoutPlanFormViewModel(
      plans: state.workoutPlanRepository,
      settings: state.settingsRepository,
      pack: state.pack,
    );
    addTearDown(form.dispose);
    form.addItem(_bike.activityCode);
    expect((form.items.single.minutes, form.canSave), (30, true));
  });

  // Thấy khi thử trên S24 lúc 23:18 ngày 17/12/2026.
  testWidgets('Thêm lịch tập lúc 23 giờ: điền sẵn 00:00 ngày mai, không phải 00:00 hôm nay đã qua', (tester) async {
    final state = await _ready();
    for (final (now, start, time) in [
      (DateTime(2026, 12, 17, 22, 59), '2026-12-17', 23 * 60),
      (DateTime(2026, 12, 17, 23), '2026-12-18', 0),
      (DateTime(2026, 12, 31, 23, 30), '2027-01-01', 0),
    ]) {
      withClock(Clock.fixed(now), () {
        final form = WorkoutPlanFormViewModel(
          plans: state.workoutPlanRepository,
          settings: state.settingsRepository,
          pack: state.pack,
        );
        addTearDown(form.dispose);
        expect((form.startDay, form.timeOfDay), (start, time));
      });
    }
  });

  // Rà soát luồng màn hình 17/12/2026, mục 2.3.
  testWidgets('Thêm lịch tập: dời Bắt đầu quá Kết thúc rồi mở lại Kết thúc không lỗi; bỏ được ngày kết thúc', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final state = await _ready();
      final vm = WorkoutPlanFormViewModel(
        plans: state.workoutPlanRepository,
        settings: state.settingsRepository,
        pack: state.pack,
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, WorkoutPlanFormScreen(viewModel: vm));
      await tester.pumpAndSettle();
      vm
        ..setEndDay('2026-12-16')
        ..setStartDay('2026-12-20');
      await tester.pumpAndSettle();
      expect(find.text('Ngày kết thúc phải sau ngày bắt đầu.'), findsOneWidget);
      await tester.ensureVisible(find.text('Kết thúc'));
      await tester.tap(find.text('Kết thúc'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Đóng').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Bỏ ngày kết thúc'));
      await tester.tap(find.text('Bỏ ngày kết thúc'));
      await tester.pumpAndSettle();
      expect(vm.endDay, isNull);
      expect(find.text('Bỏ ngày kết thúc'), findsNothing);
    });
  });

  testWidgets('nhắc giờ: app gửi lịch có nhắc và buổi đã đánh dấu hôm nay; chưa đồng ý thì không nhắc', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final n = FakeNotificationService();
      final state = await _ready(notifications: n);
      final id = await state.journal.addWorkoutPlan(_gym);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(n.workouts?.enabled, isFalse, reason: 'chưa bật nhắc giờ');

      await state.grantNotificationConsent('notif-1');
      await tester.pumpAndSettle();
      final sent = n.workouts!;
      expect(sent.enabled, isTrue);
      expect(sent.day, _today);
      expect(
        [for (final p in sent.plans) (p.planId, p.timeOfDayMinutes, p.weekdays, p.text)],
        [(id, 1080, _monWedFri, '2 hoạt động · 60 phút')],
      );
      expect(sent.handledPlanIds, isEmpty);

      await state.journal.skipWorkoutPlanSession((planId: id, day: _today));
      await tester.pumpAndSettle();
      expect(n.workouts!.handledPlanIds, [id]);

      n.emitAction(const NotificationAction(kind: NotificationActionKind.openWorkoutPlans));
      await tester.pumpAndSettle();
      expect(find.text('Lịch tập'), findsWidgets);
    });
  });
}
