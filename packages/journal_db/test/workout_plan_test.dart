// Lịch tập (v13; docs/specs/planner.md, đợt 4; docs/design/planner.md, "Đợt 4. Lịch tập"): thêm, đọc theo thứ, ghi
// buổi theo lịch một lần (không ghi đôi), bỏ qua, sửa từ hôm nay hay ngày mai, xóa và Hoàn tác, buổi tập dời ngày thì
// rời buổi theo lịch, nâng lược đồ từ v12, xuất JSON có bảng mới.
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Thứ ba 24/11/2026, 09:00.
final _now = testNow();
const _today = '2026-11-24';
const _yesterday = '2026-11-23';
const _tomorrow = '2026-11-25';

/// Thứ 2, 4, 6.
const _monWedFri = 1 | 4 | 16;

const _bike = WorkoutPlanItem('02010', 20);
const _weights = WorkoutPlanItem('02050', 40);

WorkoutPlanInput _gym({
  String validFrom = '2026-11-01',
  String? validTo,
  int weekdays = allWeekdays,
  int timeOfDay = 18 * 60,
  List<WorkoutPlanItem> items = const [_bike, _weights],
  String? name = 'Gym',
}) => WorkoutPlanInput(
  name: name,
  timeOfDay: timeOfDay,
  weekdays: weekdays,
  validFrom: validFrom,
  validTo: validTo,
  items: items,
);

Future<void> _eachRepo(Future<void> Function(JournalRepository repo, String name) body) async {
  final memory = memoryJournalRepository();
  await withClock(Clock.fixed(_now), () => body(memory, 'bộ nhớ'));
  final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
  await withClock(Clock.fixed(_now), () => body(drift, 'CSDL'));
  await drift.close();
}

Future<WorkoutPlan> _plan(JournalRepository repo, int id, {String from = '2026-01-01'}) async =>
    (await repo.workoutPlansFrom(from)).singleWhere((p) => p.id == id);

void main() {
  test('kiểm dữ liệu: tên tối đa 40, 1–10 hoạt động, 1–600 phút, có thứ, kết thúc không trước bắt đầu', () {
    expect(() => checkWorkoutPlanInput(_gym()), returnsNormally);
    expect(() => checkWorkoutPlanInput(_gym(name: 'x' * 41)), throwsArgumentError);
    expect(() => checkWorkoutPlanInput(_gym(items: const [])), throwsArgumentError);
    expect(() => checkWorkoutPlanInput(_gym(items: List.filled(11, _bike))), throwsArgumentError);
    expect(() => checkWorkoutPlanInput(_gym(items: const [WorkoutPlanItem('02010', 0)])), throwsArgumentError);
    expect(() => checkWorkoutPlanInput(_gym(items: const [WorkoutPlanItem('02010', 601)])), throwsArgumentError);
    expect(() => checkWorkoutPlanInput(_gym(weekdays: 0)), throwsArgumentError);
    expect(() => checkWorkoutPlanInput(_gym(validTo: '2026-10-31')), throwsArgumentError);
  });

  test('thêm lịch thứ 2, 4, 6: đọc lại đúng hoạt động, chỉ chạy các ngày đó; lịch một lần chỉ hôm nay', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym(weekdays: _monWedFri));
      final once = await repo.addWorkoutPlan(
        _gym(name: '  ', validFrom: _today, validTo: _tomorrow, timeOfDay: 19 * 60, items: const [_bike]),
      );
      final plans = await repo.workoutPlansFrom(_today);
      expect([for (final p in plans) p.id], [id, once], reason: name);
      final gym = plans.first;
      expect((gym.name, gym.timeOfDay, gym.totalMinutes, gym.remind, gym.oneOff), ('Gym', 1080, 60, true, false));
      expect([for (final i in gym.items) (i.activityCode, i.minutes)], [('02010', 20), ('02050', 40)], reason: name);
      expect(gym.runsOn(_yesterday), isTrue, reason: '$name: thứ hai');
      expect(gym.runsOn(_today), isFalse, reason: '$name: thứ ba');
      expect(gym.runsOn(_tomorrow), isTrue, reason: '$name: thứ tư');
      expect(plans.last.name, isNull, reason: '$name: tên trống lưu null');
      expect(plans.last.oneOff, isTrue, reason: name);
      expect(plans.last.runsOn(_today), isTrue, reason: name);
      expect(plans.last.runsOn(_tomorrow), isFalse, reason: name);
      expect(
        [for (final p in await repo.workoutPlansFrom(_tomorrow)) p.id],
        [id],
        reason: '$name: lịch một lần đã hết',
      );
    });
  });

  test('"Đã tập" ghi mỗi hoạt động một buổi tập thuộc buổi theo lịch; bấm lần hai không ghi đôi', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym());
      final at = DateTime(2026, 11, 23, 18);
      final ids = await repo.logWorkoutPlanSession(
        (planId: id, day: _yesterday),
        items: const [_bike, _weights],
        startAt: at,
      );
      expect(ids, hasLength(2), reason: name);
      final again = await repo.logWorkoutPlanSession((planId: id, day: _yesterday), items: const [_bike], startAt: at);
      expect(again, isNull, reason: '$name: đã tập thì không ghi thêm');
      final logged = await repo.workoutsOn(_yesterday);
      expect(
        [for (final w in logged) (w.workout.activityCode, w.workout.minutes, w.startAt, w.plan)],
        [('02010', 20.0, at, (planId: id, day: _yesterday)), ('02050', 40.0, at, (planId: id, day: _yesterday))],
        reason: name,
      );

      // Hoàn tác: xóa các buổi vừa ghi thì buổi theo lịch trở lại chưa đánh dấu, ghi lại được.
      for (final w in ids!) {
        await repo.deleteEntry(JournalEntryKind.workout, w);
      }
      expect(await repo.workoutsOn(_yesterday), isEmpty, reason: name);
      expect(
        await repo.logWorkoutPlanSession((planId: id, day: _yesterday), items: const [_bike], startAt: at),
        hasLength(1),
        reason: name,
      );
    });
  });

  test('xóa một buổi tập rồi Hoàn tác: buổi khôi phục vẫn thuộc buổi theo lịch', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym());
      final ids = await repo.logWorkoutPlanSession((planId: id, day: _today), items: const [_bike], startAt: _now);
      final gone = await repo.deleteEntry(JournalEntryKind.workout, ids!.single);
      await repo.restoreEntry(gone!);
      expect((await repo.workoutsOn(_today)).single.plan, (planId: id, day: _today), reason: name);
    });
  });

  test('bỏ qua, hủy bỏ qua; ghi buổi đã bỏ qua thì bỏ dấu; buổi đã tập không bỏ qua được', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym());
      final session = (planId: id, day: _today);
      await repo.skipWorkoutPlanSession(session);
      await repo.skipWorkoutPlanSession(session);
      expect(await repo.workoutPlanSkipsBetween(_yesterday, _today), [session], reason: name);
      await repo.clearWorkoutPlanSkip(session);
      expect(await repo.workoutPlanSkipsBetween(_yesterday, _today), isEmpty, reason: name);

      await repo.skipWorkoutPlanSession(session);
      await repo.logWorkoutPlanSession(session, items: const [_bike], startAt: _now);
      expect(await repo.workoutPlanSkipsBetween(_today, _today), isEmpty, reason: '$name: ghi thì bỏ dấu bỏ qua');
      await repo.skipWorkoutPlanSession(session);
      expect(await repo.workoutPlanSkipsBetween(_today, _today), isEmpty, reason: '$name: đã tập thì giữ nguyên');

      await expectLater(repo.skipWorkoutPlanSession((planId: 999, day: _today)), throwsStateError, reason: name);
    });
  });

  test('sửa lịch đang chạy: hôm nay chưa đánh dấu thì từ hôm nay; buổi các ngày trước giữ theo lịch cũ', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym());
      await repo.logWorkoutPlanSession(
        (planId: id, day: _yesterday),
        items: const [_bike],
        startAt: DateTime(2026, 11, 23, 18),
      );
      final change = await repo.updateWorkoutPlan(
        id,
        _gym(items: const [WorkoutPlanItem('02010', 45)], timeOfDay: 7 * 60),
        today: _today,
      );
      expect(change.effectiveFrom, _today, reason: name);
      expect(change.planId, isNot(id), reason: name);
      final old = await _plan(repo, id);
      expect((old.validTo, old.totalMinutes, old.runsOn(_yesterday), old.runsOn(_today)), (_today, 60, true, false));
      expect(old.replacedBy, change.planId, reason: '$name: dòng cũ ghi dòng thay nó');
      final now = await _plan(repo, change.planId);
      expect((now.validFrom, now.timeOfDay, now.totalMinutes, now.name), (_today, 420, 45, 'Gym'), reason: name);
      expect((await repo.workoutsOn(_yesterday)).single.plan?.planId, id, reason: '$name: buổi đã ghi giữ lịch cũ');
    });
  });

  test('sửa lịch sau khi đã đánh dấu buổi hôm nay mà từ ngày mai không còn buổi nào: chỉ kết thúc lịch cũ', () async {
    await _eachRepo((repo, name) async {
      // Ngày kết thúc là hôm nay.
      final daily = await repo.addWorkoutPlan(_gym());
      await repo.skipWorkoutPlanSession((planId: daily, day: _today));
      final ended = await repo.updateWorkoutPlan(daily, _gym(validTo: _tomorrow), today: _today);
      expect((ended.planId, ended.effectiveFrom), (daily, _tomorrow), reason: name);
      expect((await _plan(repo, daily)).validTo, _tomorrow, reason: name);

      // Chỉ thứ ba, kết thúc thứ hai tuần sau: từ ngày mai không trúng thứ ba nào.
      final tuesdays = await repo.addWorkoutPlan(_gym(weekdays: 2));
      await repo.logWorkoutPlanSession((planId: tuesdays, day: _today), items: const [_bike], startAt: _now);
      final none = await repo.updateWorkoutPlan(tuesdays, _gym(weekdays: 2, validTo: '2026-12-01'), today: _today);
      expect((none.planId, none.effectiveFrom), (tuesdays, _tomorrow), reason: name);

      final listed = await repo.workoutPlansFrom(_today);
      expect([for (final p in listed) p.id], [daily, tuesdays], reason: '$name: không có lịch rỗng trong danh sách');
      expect([for (final p in listed) p.replacedBy], [null, null], reason: name);
    });
  });

  test(
    'sửa lịch: buổi hôm nay đã đánh dấu thì từ ngày mai; lịch bắt đầu hôm nay chưa đánh dấu thì sửa tại chỗ',
    () async {
      await _eachRepo((repo, name) async {
        final id = await repo.addWorkoutPlan(_gym());
        await repo.skipWorkoutPlanSession((planId: id, day: _today));
        final change = await repo.updateWorkoutPlan(id, _gym(items: const [_bike]), today: _today);
        expect(change.effectiveFrom, _tomorrow, reason: name);
        expect((await _plan(repo, id)).validTo, _tomorrow, reason: name);

        final fresh = await repo.addWorkoutPlan(_gym(validFrom: _today, validTo: '2026-12-31'));
        final inPlace = await repo.updateWorkoutPlan(
          fresh,
          _gym(validFrom: _today, validTo: '2026-12-01', name: 'Chạy'),
          today: _today,
        );
        expect((inPlace.planId, inPlace.effectiveFrom), (fresh, _today), reason: name);
        final p = await _plan(repo, fresh);
        expect((p.validFrom, p.validTo, p.name, p.replacedBy), (_today, '2026-12-01', 'Chạy', null), reason: name);

        final ended = await repo.addWorkoutPlan(_gym(validFrom: '2026-11-01', validTo: _today));
        await expectLater(repo.updateWorkoutPlan(ended, _gym(), today: _today), throwsStateError, reason: name);
        await expectLater(repo.updateWorkoutPlan(999, _gym(), today: _today), throwsStateError, reason: name);
      });
    },
  );

  test('xóa lịch: kết thúc từ hôm nay (đã tập hôm nay thì từ mai); Hoàn tác trả ngày kết thúc cũ', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym(validTo: '2026-12-31'));
      final deletion = await repo.endWorkoutPlan(id, today: _today);
      expect((await _plan(repo, id)).validTo, _today, reason: name);
      expect(await repo.workoutPlansFrom(_today), isEmpty, reason: '$name: lịch đã xóa không còn từ hôm nay');
      await repo.undoEndWorkoutPlan(deletion);
      expect((await _plan(repo, id)).validTo, '2026-12-31', reason: name);

      await repo.logWorkoutPlanSession((planId: id, day: _today), items: const [_bike], startAt: _now);
      await repo.endWorkoutPlan(id, today: _today);
      expect((await _plan(repo, id)).validTo, _tomorrow, reason: '$name: buổi hôm nay đã tập vẫn hiện');

      final future = await repo.addWorkoutPlan(_gym(validFrom: '2026-12-01'));
      await repo.endWorkoutPlan(future, today: _today);
      final f = await _plan(repo, future);
      expect((f.validFrom, f.validTo), ('2026-12-01', '2026-12-01'), reason: '$name: lịch chưa bắt đầu thì không chạy');
    });
  });

  test('"Thay cho buổi theo lịch" gắn buổi tập vào buổi đó; dời buổi tập sang ngày khác thì rời buổi', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.addWorkoutPlan(_gym());
      const run = WorkoutEntry(activityCode: '12030', minutes: 30);
      final w = await repo.addWorkout(_now, run, plan: (planId: id, day: _today));
      expect((await repo.workoutsOn(_today)).single.plan, (planId: id, day: _today), reason: name);
      await repo.updateWorkout(w, _now.add(const Duration(minutes: 30)), run);
      expect((await repo.workoutsOn(_today)).single.plan, isNotNull, reason: '$name: đổi giờ cùng ngày giữ liên kết');
      await repo.updateWorkout(w, DateTime(2026, 11, 23, 9), run);
      expect((await repo.workoutsOn(_yesterday)).single.plan, isNull, reason: '$name: dời ngày thì rời buổi');
      expect(await repo.addWorkout(_now, run), isPositive, reason: name);
      expect((await repo.workoutsOn(_today)).single.plan, isNull, reason: '$name: ghi tay không thuộc buổi nào');
    });
  });

  test('nâng lược đồ v12 lên v13: buổi tập cũ giữ nguyên, không thuộc lịch nào; thêm được lịch tập', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore(), now: () => _now);
    final repo = await createdRepo(o);
    await repo.addWorkout(_now, const WorkoutEntry(activityCode: '12030', minutes: 30));
    for (final sql in [...dropWorkoutPlansSchema, 'UPDATE meta SET schema_version = 12']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    final old = (await migrated.workoutsOn(_today)).single;
    expect((old.workout.minutes, old.plan), (30.0, null));
    await withClock(Clock.fixed(_now), () async {
      final id = await migrated.addWorkoutPlan(_gym());
      expect((await migrated.workoutPlansFrom(_today)).single.id, id);
    });
    await migrated.close();
  });

  test('nâng lược đồ v13 lên v14: lịch cũ giữ nguyên, chưa bị thay', () async {
    final o = testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now);
    final repo = await createdRepo(o);
    late int id;
    await withClock(Clock.fixed(_now), () async => id = await repo.addWorkoutPlan(_gym()));
    for (final sql in [...dropWorkoutPlansReplaced, 'UPDATE meta SET schema_version = 13']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();
    final migrated = await reopened(o);
    final p = (await migrated.workoutPlansFrom(_today)).single;
    expect((p.id, p.replacedBy, p.totalMinutes), (id, null, 60));
    await migrated.close();
  });

  test('xuất JSON có lịch tập, hoạt động, dấu bỏ qua và liên kết của buổi tập', () async {
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
    await withClock(Clock.fixed(_now), () async {
      final id = await repo.addWorkoutPlan(_gym());
      await repo.skipWorkoutPlanSession((planId: id, day: _yesterday));
      await repo.logWorkoutPlanSession((planId: id, day: _today), items: const [_bike], startAt: _now);
    });
    final tables = (await repo.exportReadableJson())['tables']! as Map<String, Object?>;
    expect((tables['workout_plans']! as List).single, containsPair('name', 'Gym'));
    expect(tables['workout_plan_items']! as List, hasLength(2));
    expect((tables['workout_plan_skips']! as List).single, containsPair('day', _yesterday));
    expect((tables['workout_entries']! as List).single, containsPair('plan_day', _today));
    await repo.close();
  });
}
