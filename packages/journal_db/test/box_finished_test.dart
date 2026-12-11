// Lúc hộp dùng hết (v10; docs/specs/stock-overview-expiry.md): ghi khi trừ kho về 0, xóa khi hộp có lại số dương,
// nâng lược đồ lấy theo lần trừ kho cuối, sao lưu giữ cột.
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final _now = testNow();

Future<void> _eachRepo(Future<void> Function(JournalRepository repo, String name) body) async {
  await withClock(Clock.fixed(_now), () async {
    final memory = InMemoryJournalRepository();
    await body(memory, 'bộ nhớ');
    final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
    await body(drift, 'CSDL');
    await drift.close();
  });
}

DoseInput _dose(int pid, DateTime at, double servings) => DoseInput(
  at: at,
  productId: pid,
  kind: DoseKind.extra,
  servings: servings,
  packVersion: testPack,
  lines: [line('calcium', 500 * servings, source: IntakeSource.supplement)],
);

void main() {
  test('ghi lần uống làm hộp về 0 thì có lúc dùng hết; xóa lần uống thì bỏ, số còn trả lại', () async {
    await _eachRepo((repo, name) async {
      final pid = await repo.addProduct('Canxi', CountUnit.tablet, 1);
      final box = await repo.addBox(pid, 2, expiryMonth: '2027-06');
      final at = _now.subtract(const Duration(hours: 2));
      await repo.recordDose(_dose(pid, at.subtract(const Duration(hours: 1)), 1));
      expect((await repo.boxesOf(pid)).single.finishedAt, isNull, reason: name);
      final r = await repo.recordDose(_dose(pid, at, 1)) as DoseRecorded;
      final done = (await repo.boxesOf(pid)).single;
      expect((done.id, done.remaining, done.finishedAt), (box, 0.0, at), reason: name);
      expect((await repo.finishedBoxesOf(pid)).map((b) => b.id), [box], reason: name);

      await repo.deleteDose(r.id);
      final back = (await repo.boxesOf(pid)).single;
      expect((back.remaining, back.finishedAt), (1.0, null), reason: name);
      expect(await repo.finishedBoxesOf(pid), isEmpty, reason: name);
    });
  });

  test('sửa hộp: về 0 ghi lúc sửa, có số dương thì bỏ', () async {
    await _eachRepo((repo, name) async {
      final pid = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
      final box = await repo.addBox(pid, 5);
      await repo.updateBox(box, remaining: 0, expiryMonth: '2027-01');
      expect((await repo.boxesOf(pid)).single.finishedAt, _now, reason: name);
      await repo.updateBox(box, remaining: 3, expiryMonth: '2027-01');
      expect((await repo.boxesOf(pid)).single.finishedAt, isNull, reason: name);
    });
  });

  test('hộp đã dùng hết: mới nhất trước, có lúc thêm', () async {
    await _eachRepo((repo, name) async {
      final pid = await repo.addProduct('Magie', CountUnit.tablet, 1);
      final a = await repo.addBox(pid, 1);
      final b = await repo.addBox(pid, 1);
      await repo.addBox(pid, 10);
      await repo.recordDose(_dose(pid, _now.subtract(const Duration(days: 3)), 1));
      await repo.recordDose(_dose(pid, _now.subtract(const Duration(days: 1)), 1));
      final list = await repo.finishedBoxesOf(pid);
      expect(list.map((x) => x.id), [b, a], reason: name);
      expect(list.first.addedAt, _now, reason: name);
      expect(list.first.finishedAt, _now.subtract(const Duration(days: 1)), reason: name);
    });
  });

  test('nâng lược đồ v9 lên v10: hộp đang về 0 lấy lúc của lần trừ kho cuối, không có thì để trống', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore());
    final repo = await createdRepo(o);
    final pid = await repo.addProduct('Canxi', CountUnit.tablet, 1);
    final used = await repo.addBox(pid, 2);
    final empty = await repo.addBox(pid, 1);
    final open = await repo.addBox(pid, 5);
    final first = _now.subtract(const Duration(days: 2));
    final last = _now.subtract(const Duration(days: 1));
    await repo.recordDose(_dose(pid, first, 1));
    await repo.recordDose(_dose(pid, last, 1));
    await repo.updateBox(empty, remaining: 0);
    for (final sql in [...dropBoxesFinishedAt, 'UPDATE meta SET schema_version = 9']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    final boxes = {for (final b in await migrated.boxesOf(pid)) b.id: b};
    expect(boxes[used]!.finishedAt, last);
    expect(boxes[empty]!.finishedAt, isNull);
    expect(boxes[open]!.finishedAt, isNull);
    expect((await migrated.finishedBoxesOf(pid)).map((b) => b.id), unorderedEquals([used, empty]));
    await migrated.close();
  });

  test('sao lưu rồi khôi phục giữ lúc dùng hết', () async {
    final dir = tempDir();
    final opener = testOpener(dir, FakeSecureKeyStore());
    final repo1 = await createdRepo(opener);
    final pid = await repo1.addProduct('Canxi', CountUnit.tablet, 1);
    await repo1.addBox(pid, 1);
    final at = _now.subtract(const Duration(hours: 3));
    await repo1.recordDose(_dose(pid, at, 1));
    final bytes = await opener.exportBackup(openRepository: repo1, secret: 'pass-1', memoryKiB: 256, iterations: 1);
    final res = await opener.restoreFromBackup(backupBytes: bytes, secret: 'pass-1', openRepository: repo1);
    final repo2 = ((res as RestoreSucceeded).openOutcome as Opened).repository;
    expect((await repo2.finishedBoxesOf(pid)).single.finishedAt, at);
    await repo2.close();
  });
}
