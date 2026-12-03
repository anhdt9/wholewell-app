// Số ngày có mục nhật ký (nhắc sao lưu, đặc tả audit-decisions-2026-12, T1): đếm ngày khác nhau ở cả bốn bảng.
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  Future<void> fill(JournalRepository repo) async {
    await repo.addWater(DateTime(2026, 12, 1, 8), 250);
    await repo.addWater(DateTime(2026, 12, 1, 9), 250);
    await repo.addWorkout(DateTime(2026, 12, 2, 7), const WorkoutEntry(activityCode: 'walking', minutes: 30));
    await repo.addWater(DateTime(2026, 12, 3, 8), 250);
  }

  test('CSDL mã hóa: đếm ngày khác nhau, giới hạn atMost', () async {
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    expect(await repo.entryDayCount(), 0);
    await fill(repo);
    expect(await repo.entryDayCount(), 3);
    expect(await repo.entryDayCount(atMost: 2), 2);
  });

  test('bản bộ nhớ đếm giống CSDL', () async {
    final repo = InMemoryJournalRepository();
    await fill(repo);
    expect(await repo.entryDayCount(), 3);
    expect(await repo.entryDayCount(atMost: 2), 2);
  });
}
