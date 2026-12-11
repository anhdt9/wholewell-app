// Thẻ Vận động tuần này ở Hôm nay (đặc tả activity-weekly): mặc định tắt, tắt thì không đọc buổi tập cho thẻ; bật thì
// nghe tuần chứa ngày đang xem; ghi buổi tập thì thẻ cập nhật; đổi sang ngày của tuần khác thì đổi tuần.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository;

import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 12, 16, 9);

void main() {
  test('tắt: không đọc; bật: tuần chứa ngày đang xem, ghi buổi tập thì cập nhật; tuần khác thì đổi tuần', () {
    return withClock(Clock.fixed(_now), () async {
      final state = testApp(pack: testPack, repo: InMemoryJournalRepository());
      addTearDown(state.dispose);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      final vm = testTodayViewModel(state);
      await pumpEventQueue();
      expect(vm.showActivityCard, isFalse, reason: 'người đã cài: mặc định tắt');
      expect((vm.activityLoading, vm.activityWeek), (false, null));

      await state.settingsRepository.setShowActivityCard(true);
      await pumpEventQueue();
      expect(vm.showActivityCard, isTrue);
      expect(vm.activityIsThisWeek, isTrue);
      expect(vm.activityWeek!.start, DateTime(2026, 12, 14));
      expect(vm.activityWeek!.isEmpty, isTrue);

      await state.journalDayRepository.addWorkout(
        DateTime(2026, 12, 15, 7),
        const WorkoutEntry(activityCode: '12030', minutes: 30),
      );
      await pumpEventQueue();
      expect(vm.activityWeek!.summary.moderateEquivalentMinutes, 60);

      await state.setDay(DateTime(2026, 12, 9));
      await pumpEventQueue();
      expect(vm.activityIsThisWeek, isFalse);
      expect(vm.activityWeek!.start, DateTime(2026, 12, 7));
      expect(vm.activityWeek!.isEmpty, isTrue);

      await state.settingsRepository.setShowActivityCard(false);
      await pumpEventQueue();
      expect(vm.activityWeek, isNull);
    });
  });
}
