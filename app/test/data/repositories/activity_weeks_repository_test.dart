// Vận động theo tuần, lớp repository (đặc tả activity-weekly): một truy vấn cho cả khoảng tuần, ghi buổi tập thì làm
// mới; công tắc thẻ mặc định tắt, bật ghi `1`, tắt xóa khóa.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';

(InMemoryJournalRepository, MemoryJournalDbService) _db() {
  final journal = InMemoryJournalRepository();
  final db = MemoryJournalDbService(journal);
  addTearDown(db.dispose);
  return (journal, db);
}

WorkoutEntry _walk(double minutes) => WorkoutEntry(activityCode: '17200', minutes: minutes);

void main() {
  test('buổi tập của 5 tuần tới hết tuần chứa ngày; ghi, sửa buổi tập thì làm mới', () async {
    final (journal, db) = _db();
    final repo = CachedJournalDayRepository(db);
    addTearDown(repo.dispose);
    await journal.addWorkout(DateTime(2026, 11, 15, 8), _walk(10)); // chủ nhật trước tuần thứ 5
    await journal.addWorkout(DateTime(2026, 11, 16, 8), _walk(20)); // thứ hai của tuần thứ 5
    await journal.addWorkout(DateTime(2026, 12, 20, 22), _walk(30)); // chủ nhật của tuần này
    await journal.addWorkout(DateTime(2026, 12, 21, 6), _walk(40)); // tuần sau
    var notified = 0;
    final h = repo.watchActivityWeeks(DateTime(2026, 12, 16, 9), 5, () => notified++);
    await pumpEventQueue();
    expect(h.value.map((r) => r.workout.minutes), unorderedEquals([20.0, 30.0]));

    final before = notified;
    expect(await repo.addWorkout(DateTime(2026, 12, 16, 7), _walk(15)), isA<Ok<void>>());
    await pumpEventQueue();
    expect(notified, greaterThan(before));
    expect(h.value, hasLength(3));

    // Cùng tuần thì dùng chung một khóa cache (thứ hai của tuần).
    final again = repo.watchActivityWeeks(DateTime(2026, 12, 20), 5, () {});
    await pumpEventQueue();
    expect(again.value, hasLength(3));
    h.cancel();
    again.cancel();
  });

  test('công tắc thẻ Vận động: không có khóa là tắt; bật ghi 1, tắt xóa khóa', () async {
    final (_, db) = _db();
    final repo = CachedSettingsRepository(db);
    addTearDown(repo.dispose);
    final h = repo.watch(() {});
    await pumpEventQueue();
    expect(h.value.uiState.keys, isNot(contains(UiStateKeys.todayActivityCard)));
    expect(await repo.setShowActivityCard(true), isA<Ok<void>>());
    await pumpEventQueue();
    expect(h.value.uiState[UiStateKeys.todayActivityCard], '1');
    await repo.setShowActivityCard(false);
    await pumpEventQueue();
    expect(h.value.uiState.keys, isNot(contains(UiStateKeys.todayActivityCard)));
  });
}
