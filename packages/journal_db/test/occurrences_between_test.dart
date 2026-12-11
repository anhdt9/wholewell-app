// Lần theo lịch đã đánh dấu trong một khoảng ngày (đặc tả dose-adherence): bản CSDL mã hóa và bản bộ nhớ trả cùng kết
// quả, tính cả hai đầu, theo ngày rồi mã lịch.
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('occurrencesBetween: CSDL mã hóa và bản bộ nhớ trả cùng kết quả', () async {
    final results = <List<(int, String, OccurrenceStatus)>>[];
    for (final repo in <JournalRepository>[
      await createdRepo(testOpener(tempDir(), FakeSecureKeyStore())),
      InMemoryJournalRepository(),
    ]) {
      final pid = await repo.addProduct('Magie', CountUnit.tablet, 1);
      final a = await repo.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
      final b = await repo.addSchedule(pid, 22 * 60, 1, validFrom: '2026-11-01');
      for (final (s, day) in [
        (b, '2026-11-20'),
        (a, '2026-11-20'),
        (a, '2026-11-18'),
        (a, '2026-11-25'),
        (b, '2026-11-17'),
      ]) {
        await repo.skipOccurrence(OccurrenceRef(s, day));
      }
      final got = await repo.occurrencesBetween('2026-11-18', '2026-11-24');
      results.add([for (final o in got) (o.scheduleId - a, o.day, o.status)]);
    }
    expect(results.first, [
      (0, '2026-11-18', OccurrenceStatus.skipped),
      (0, '2026-11-20', OccurrenceStatus.skipped),
      (1, '2026-11-20', OccurrenceStatus.skipped),
    ]);
    expect(results.last, results.first);
  });
}
