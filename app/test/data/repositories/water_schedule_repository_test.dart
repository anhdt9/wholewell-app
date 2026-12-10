// Repository thời gian biểu uống nước (docs/specs/water-schedule.md): nghe qua cache theo ngày, ghi trả Result; sai quy
// tắc của thời gian biểu trả lỗi chứ không ném.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/water_schedule_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/domain/water_quick_add.dart';

const _day = '2026-12-10';

void main() {
  test('tạo, nghe ngày, ghi theo giờ, bỏ qua; bấm lần hai không ghi; sai quy tắc trả lỗi', () async {
    final repo = CachedWaterScheduleRepository(MemoryJournalDbService(InMemoryJournalRepository()));
    addTearDown(repo.dispose);
    var changes = 0;
    final handle = repo.watchDay(_day, () => changes++);
    addTearDown(handle.cancel);
    await pumpEventQueue();
    expect(handle.value.schedule, isNull);

    expect(await repo.create(const [(timeOfDay: 600, ml: 250)], now: DateTime(2026, 12, 10, 6)), isA<Ok<void>>());
    await pumpEventQueue();
    final slot = handle.value.schedule!.slots.single;
    expect(changes, greaterThan(0));

    final logged = await repo.logSlot(slot.id, day: _day, at: DateTime(2026, 12, 10, 10, 5));
    expect((logged as Ok<int?>).value, isNotNull);
    await pumpEventQueue();
    expect(handle.value.occurrences.single.status, OccurrenceStatus.taken);
    final again = await repo.logSlot(slot.id, day: _day, at: DateTime(2026, 12, 10, 10, 6));
    expect((again as Ok<int?>).value, isNull, reason: 'đã đánh dấu thì không ghi thêm');

    final second = await repo.create(const [(timeOfDay: 700, ml: 250)], now: DateTime(2026, 12, 10, 6));
    expect((second as Err<void>).error, isA<ValidationException>(), reason: 'chỉ một thời gian biểu');
    final gone = await repo.skip(9999, _day);
    expect((gone as Err<void>).error, isA<ValidationException>(), reason: 'giờ không còn');
  });

  test('"+50 ml" ngay sau khi đánh dấu: thành lần ghi riêng, lượng của lịch giữ nguyên', () async {
    final journal = InMemoryJournalRepository();
    final db = MemoryJournalDbService(journal);
    final schedule = CachedWaterScheduleRepository(db);
    final days = CachedJournalDayRepository(db);
    addTearDown(schedule.dispose);
    addTearDown(days.dispose);
    await schedule.create(const [(timeOfDay: 600, ml: 250)], now: DateTime(2026, 12, 10, 6));
    final slot = (await journal.waterSchedule())!.slots.single;
    await schedule.logSlot(slot.id, day: _day, at: DateTime(2026, 12, 10, 10, 5));

    final added = await days.quickAddWater(50, DateTime(2026, 12, 10, 10, 6));
    expect((added as Ok<WaterQuickAdd>).value, isA<WaterAdded>());
    expect(added.value.dayTotalMl, 300);
    expect([for (final w in await journal.waterOn(_day)) (w.ml, w.scheduled)], [(250, true), (50, false)]);
  });

  test('lần nước ghi theo lịch có cờ scheduled; nghe nước của ngày đọc lại khi dấu đổi', () {
    expect(JournalDayRepository.waterReads, contains(JournalTables.waterOccurrences));
    expect(WaterScheduleRepository.reads, {
      JournalTables.waterSchedule,
      JournalTables.waterSlots,
      JournalTables.waterOccurrences,
    });
  });
}
