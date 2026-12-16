// Giữ calo buổi tập theo cân nặng lúc ghi (docs/specs/workout-weight.md): sửa hồ sơ không đổi calo của buổi đã ghi ở
// thẻ Năng lượng và Nhật ký; buổi ghi sau tính theo cân nặng mới. Nhật ký là CSDL drift thật trong bộ nhớ.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 172, weightKg: 70);

void main() {
  testWidgets('sửa cân nặng: buổi đã ghi giữ calo, buổi ghi sau theo cân nặng mới', (tester) async {
    final state = testApp(repo: memoryJournalRepository());
    await state.start();
    await state.completeFirstConsent(ageYears: 30, caution: false);
    await state.saveOnboardingBodyProfile(_profile);
    addTearDown(state.dispose);

    final code = state.pack.activities.keys.first;
    final met = state.pack.activities[code]!.met;
    final hour = WorkoutEntry(activityCode: code, minutes: 60);
    await state.addWorkout(hour);
    expect((await state.report())!.energyOutWorkoutKcal, closeTo(met * 70, 1e-9));

    await state.saveProfileFromSettings(_profile.copyWith(weightKg: 66), caution: false);
    expect((await state.report())!.energyOutWorkoutKcal, closeTo(met * 70, 1e-9));
    final diary = testDiaryViewModel(state)..activate();
    await tester.pumpAndSettle();
    final kept = (await state.dayData()).workouts.single.workout;
    expect(diary.kcalFor(kept), closeTo(met * 70, 1e-9));

    await state.addWorkout(hour);
    expect((await state.report())!.energyOutWorkoutKcal, closeTo(met * (70 + 66), 1e-9));
  });
}
