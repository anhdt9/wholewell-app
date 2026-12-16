// Cân nặng lúc ghi buổi tập (v15; docs/specs/workout-weight.md): ghi tay và "Đã tập" theo lịch lưu cân nặng của hồ sơ,
// sửa hồ sơ hay sửa buổi tập giữ số đã lưu, nâng lược đồ từ v14 điền cân nặng hiện tại cho buổi cũ.
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final _now = testNow();
const _today = '2026-11-24';

const _bike = WorkoutEntry(activityCode: '02010', minutes: 30);

Profile _profile(double kg) => Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: kg);

Future<DriftJournalRepository> _repo() => createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));

void main() {
  test('ghi buổi tập lưu cân nặng của hồ sơ; sửa hồ sơ, sửa buổi tập giữ số đã lưu', () async {
    final repo = await _repo();
    await withClock(Clock.fixed(_now), () async {
      await repo.saveProfile(_profile(70));
      final id = await repo.addWorkout(_now, _bike);
      expect((await repo.workoutsOn(_today)).single.workout.weightKg, 70);

      await repo.saveProfile(_profile(66));
      expect((await repo.workoutsOn(_today)).single.workout.weightKg, 70);

      await repo.updateWorkout(
        id,
        _now.add(const Duration(hours: 1)),
        const WorkoutEntry(activityCode: '02050', minutes: 45),
      );
      final w = (await repo.workoutsOn(_today)).single.workout;
      expect((w.activityCode, w.minutes, w.weightKg), ('02050', 45.0, 70.0));

      await repo.addWorkout(_now, _bike);
      expect([for (final r in await repo.workoutsOn(_today)) r.workout.weightKg], [66, 70]);
    });
    await repo.close();
  });

  test('"Đã tập" theo lịch lưu cân nặng như ghi tay', () async {
    final repo = await _repo();
    await withClock(Clock.fixed(_now), () async {
      await repo.saveProfile(_profile(58.5));
      final planId = await repo.addWorkoutPlan(
        const WorkoutPlanInput(
          timeOfDay: 18 * 60,
          validFrom: '2026-11-01',
          items: [WorkoutPlanItem('02010', 20), WorkoutPlanItem('02050', 40)],
        ),
      );
      await repo.logWorkoutPlanSession(
        (planId: planId, day: _today),
        items: const [WorkoutPlanItem('02010', 20), WorkoutPlanItem('02050', 40)],
        startAt: _now,
      );
    });
    expect([for (final r in await repo.workoutsOn(_today)) r.workout.weightKg], [58.5, 58.5]);
    await repo.close();
  });

  test('hồ sơ chưa có cân nặng thì buổi tập không có cân nặng (engine dùng hồ sơ)', () async {
    final repo = await _repo();
    await withClock(Clock.fixed(_now), () => repo.addWorkout(_now, _bike));
    expect((await repo.workoutsOn(_today)).single.workout.weightKg, isNull);
    await repo.close();
  });

  test('nâng lược đồ v14 lên v15: buổi cũ nhận cân nặng hiện tại của hồ sơ', () async {
    final o = testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now);
    final repo = await createdRepo(o);
    await withClock(Clock.fixed(_now), () async {
      await repo.addWorkout(_now, _bike);
      await repo.saveProfile(_profile(81));
    });
    for (final sql in [...dropWorkoutWeight, 'UPDATE meta SET schema_version = 14']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();
    final migrated = await reopened(o);
    expect((await migrated.workoutsOn(_today)).single.workout.weightKg, 81);
    final tables = (await migrated.exportReadableJson())['tables']! as Map<String, Object?>;
    expect((tables['workout_entries']! as List).single, containsPair('weight_kg', 81.0));
    await migrated.close();
  });

  test('cân nặng phải dương', () async {
    final repo = await _repo();
    await withClock(Clock.fixed(_now), () => repo.addWorkout(_now, _bike));
    await expectLater(repo.db.customStatement('UPDATE workout_entries SET weight_kg = 0'), throwsA(anything));
    await repo.close();
  });
}
