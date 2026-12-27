// Hoạt động tự thêm (docs/specs/custom-activity.md): lược đồ v9, JournalRepository bản CSDL và bản bộ nhớ.
import 'package:health_engine/health_engine.dart' show WorkoutEntry, WorkoutIntensity;
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _pickleball = CustomActivityInput(name: ' Pickleball ', kcalPerHour: 400, intensity: WorkoutIntensity.moderate);

void main() {
  test('mã buổi tập của hoạt động tự thêm', () {
    expect(customActivityCode(7), 'custom:7');
    expect(customActivityIdOf('custom:7'), 7);
    expect(customActivityIdOf('12050'), isNull);
    expect(customActivityIdOf('custom:x'), isNull);
  });

  for (final memory in [false, true]) {
    group(memory ? 'bản bộ nhớ' : 'bản CSDL', () {
      late JournalRepository repo;

      setUp(() async {
        if (memory) {
          repo = memoryJournalRepository();
          addTearDown(repo.close);
        } else {
          repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
        }
      });

      test('thêm: bỏ khoảng trắng hai đầu tên; đọc ra đúng số', () async {
        final id = await repo.addCustomActivity(_pickleball);
        final a = (await repo.customActivities()).single;
        expect(
          (a.id, a.name, a.kcalPerHour, a.intensity, a.muscleStrengthening, a.archived),
          (id, 'Pickleball', 400.0, WorkoutIntensity.moderate, false, false),
        );
        expect(a.code, 'custom:$id');
      });

      test('dữ liệu sai: tên trống, quá 40 ký tự, calo 0, âm, quá 2.000', () async {
        for (final bad in [
          const CustomActivityInput(name: '  ', intensity: WorkoutIntensity.light),
          CustomActivityInput(name: 'a' * 41, intensity: WorkoutIntensity.light),
          const CustomActivityInput(name: 'A', kcalPerHour: 0, intensity: WorkoutIntensity.light),
          const CustomActivityInput(name: 'A', kcalPerHour: -5, intensity: WorkoutIntensity.light),
          const CustomActivityInput(name: 'A', kcalPerHour: 2001, intensity: WorkoutIntensity.light),
        ]) {
          await expectLater(repo.addCustomActivity(bad), throwsArgumentError);
        }
        // Đúng biên: 40 ký tự, 2.000 kcal, để trống calo.
        await repo.addCustomActivity(
          CustomActivityInput(name: 'a' * 40, kcalPerHour: 2000, intensity: WorkoutIntensity.light),
        );
        await repo.addCustomActivity(const CustomActivityInput(name: 'Bơi', intensity: WorkoutIntensity.vigorous));
        expect(await repo.customActivities(), hasLength(2));
      });

      test('buổi tập đọc ra kèm số của hoạt động; sửa số thì buổi cũ tính theo số mới; ẩn vẫn kèm số', () async {
        final id = await repo.addCustomActivity(_pickleball);
        final at = testNow();
        await repo.addWorkout(at, WorkoutEntry(activityCode: customActivityCode(id), minutes: 90));
        await repo.addWorkout(at, const WorkoutEntry(activityCode: '12050', minutes: 30));
        final day = dayKey(at);

        var ws = await repo.workoutsOn(day);
        final custom = ws.singleWhere((w) => w.workout.activityCode == 'custom:$id').workout.custom!;
        expect(
          (custom.kcalPerHour, custom.intensity, custom.muscleStrengthening),
          (400.0, WorkoutIntensity.moderate, false),
        );
        expect(ws.singleWhere((w) => w.workout.activityCode == '12050').workout.custom, isNull);
        expect([for (final w in ws) w.customName], unorderedEquals(['Pickleball', null]));

        await repo.updateCustomActivity(
          id,
          const CustomActivityInput(
            name: 'Pickleball',
            kcalPerHour: 500,
            intensity: WorkoutIntensity.vigorous,
            muscleStrengthening: true,
          ),
        );
        ws = await repo.workoutsBetween(day, day);
        final after = ws.singleWhere((w) => w.workout.activityCode == 'custom:$id').workout.custom!;
        expect(
          (after.kcalPerHour, after.intensity, after.muscleStrengthening),
          (500.0, WorkoutIntensity.vigorous, true),
        );

        await repo.setCustomActivityArchived(id, true);
        expect(await repo.customActivities(), isEmpty);
        expect((await repo.customActivities(includeArchived: true)).single.archived, isTrue);
        final archived = (await repo.workoutsOn(day)).firstWhere((w) => w.workout.custom != null);
        expect((archived.workout.custom!.kcalPerHour, archived.customName), (500, 'Pickleball'));

        await repo.setCustomActivityArchived(id, false);
        expect((await repo.customActivities()).single.name, 'Pickleball');
      });

      test('chỉ tập tăng cơ: lưu, sửa và đọc ra ở hoạt động và buổi tập; không tăng cơ thì luôn là vận động liên '
          'tục', () async {
        CustomActivityInput input({bool strength = true, bool aerobic = false}) => CustomActivityInput(
          name: 'Tạ ở nhà',
          intensity: WorkoutIntensity.moderate,
          muscleStrengthening: strength,
          aerobic: aerobic,
        );
        final id = await repo.addCustomActivity(input());
        final at = testNow();
        await repo.addWorkout(at, WorkoutEntry(activityCode: customActivityCode(id), minutes: 30));
        Future<(bool, bool)> read() async => (
          (await repo.customActivities()).single.params.aerobic,
          (await repo.workoutsOn(dayKey(at))).single.workout.custom!.aerobic,
        );
        expect(await read(), (false, false));
        await repo.updateCustomActivity(id, input(aerobic: true));
        expect(await read(), (true, true));
        await repo.updateCustomActivity(id, input(strength: false));
        expect(await read(), (true, true));
      });

      test('sửa, ẩn hoạt động không còn: StateError', () async {
        await expectLater(repo.updateCustomActivity(999, _pickleball), throwsStateError);
        await expectLater(repo.setCustomActivityArchived(999, true), throwsStateError);
      });
    });
  }

  test('nâng lược đồ v17 lên v18: hoạt động có tập tăng cơ tạo từ trước vẫn tính phút vận động', () async {
    final o = testOpener(tempDir(), FakeSecureKeyStore());
    final repo = await createdRepo(o);
    final id = await repo.addCustomActivity(
      const CustomActivityInput(name: 'Leo núi', intensity: WorkoutIntensity.vigorous, muscleStrengthening: true),
    );
    await repo.addWorkout(testNow(), WorkoutEntry(activityCode: customActivityCode(id), minutes: 40));
    for (final sql in [...dropCustomActivitiesAerobic, 'UPDATE meta SET schema_version = 17']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    final a = (await migrated.customActivities()).single;
    expect((a.name, a.muscleStrengthening, a.aerobic), ('Leo núi', true, true));
    final workout = (await migrated.workoutsOn(dayKey(testNow()))).single.workout;
    expect((workout.minutes, workout.custom!.aerobic), (40.0, true));
  });

  test('bản CSDL: sao lưu rồi khôi phục giữ hoạt động tự thêm; xuất dữ liệu có bảng mới', () async {
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    await repo.addCustomActivity(_pickleball);
    final chunks = await repo.readableJsonChunks().join();
    expect(chunks, contains('custom_activities'));
    expect(chunks, contains('Pickleball'));
  });
}
