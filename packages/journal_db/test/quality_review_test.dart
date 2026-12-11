// Rà soát chất lượng kỹ thuật 02/12/2026 (docs/quality-review-2026-12-02.md), P2-6: index cho truy vấn nóng (lược
// đồ v4) và danh sách sản phẩm không truy vấn hộp theo từng sản phẩm.
import 'package:journal_db/journal_db.dart';
import 'package:journal_db/src/connection.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _indexes = ['food_entries_at', 'water_entries_at', 'dose_occurrences_day', 'schedules_valid'];

/// Mở thẳng tệp CSDL mã hóa bằng khóa trong [keys] (đã đóng repository).
Database _raw(DbFiles files, FakeSecureKeyStore keys) {
  final db = sqlite3.open(files.db.path);
  setUpConnection(db, keys.key!);
  return db;
}

Set<String> _indexNames(Database db) => {
  for (final r in db.select("SELECT name FROM sqlite_master WHERE type = 'index'")) r['name']! as String,
};

void main() {
  test('CSDL mới có đủ index v4; truy vấn món gần đây dùng index (at, id)', () async {
    final dir = tempDir();
    final keys = FakeSecureKeyStore();
    final repo = await createdRepo(testOpener(dir, keys));
    await repo.close();
    final db = _raw(DbFiles(dir), keys);
    addTearDown(db.close);
    expect(currentSchemaVersion, 11);
    expect(_indexNames(db), containsAll(_indexes));
    final plan = db
        .select('EXPLAIN QUERY PLAN SELECT * FROM food_entries ORDER BY at DESC, id DESC LIMIT 20')
        .map((r) => r['detail'].toString())
        .join(' | ');
    expect(plan, contains('food_entries_at'));
  });

  test('CSDL v3 nâng lên bản mới nhất: thêm index, dữ liệu giữ nguyên', () async {
    final dir = tempDir();
    final keys = FakeSecureKeyStore();
    final o = testOpener(dir, keys);
    final repo = await createdRepo(o);
    await repo.saveHideCalories(true);
    await repo.close();
    // Đưa về đúng trạng thái v3: bỏ các index mới, ghi phiên bản 3.
    final files = DbFiles(dir);
    final db = _raw(files, keys);
    for (final name in _indexes) {
      db.execute('DROP INDEX $name');
    }
    db.execute('ALTER TABLE ingredients DROP COLUMN folic_acid_ug');
    db.execute('DROP INDEX IF EXISTS schedules_set');
    db.execute('ALTER TABLE schedules DROP COLUMN set_id');
    db.execute('ALTER TABLE schedules DROP COLUMN suspended');
    db.execute('ALTER TABLE schedules DROP COLUMN suspended_to');
    db.execute('DROP TABLE schedule_sets');
    db.execute('ALTER TABLE schedules DROP COLUMN weekdays');
    db.execute('ALTER TABLE schedules DROP COLUMN anytime');
    db.execute('ALTER TABLE schedules DROP COLUMN remind');
    for (final sql in dropWaterScheduleTables) {
      db.execute(sql);
    }
    db.execute('UPDATE meta SET schema_version = 3 WHERE id = 1');
    db.close();

    final again = await reopened(o);
    expect(await again.loadHideCalories(), isTrue);
    await again.close();
    final after = _raw(files, keys);
    addTearDown(after.close);
    expect(_indexNames(after), containsAll(_indexes));
    expect(after.select('SELECT schema_version FROM meta').single.values.single, currentSchemaVersion);
  });

  test('tái kiểm 03/12/2026, A3: CSDL v4 nâng lên v5 có cột axit folic, thành phần cũ giữ nguyên', () async {
    final dir = tempDir();
    final keys = FakeSecureKeyStore();
    final o = testOpener(dir, keys);
    final repo = await createdRepo(o);
    final pid = await repo.addProduct('A', CountUnit.tablet, 1);
    await repo.saveProductIngredients(pid, const [
      IngredientDraft(
        nutrientId: 'folate',
        amountPerServing: 680,
        unit: 'ug_DFE',
        labelAmount: 680,
        labelUnit: 'ugDfe',
      ),
    ]);
    await repo.close();
    final files = DbFiles(dir);
    final db = _raw(files, keys);
    db.execute('ALTER TABLE ingredients DROP COLUMN folic_acid_ug');
    db.execute('DROP INDEX IF EXISTS schedules_set');
    db.execute('ALTER TABLE schedules DROP COLUMN set_id');
    db.execute('ALTER TABLE schedules DROP COLUMN suspended');
    db.execute('ALTER TABLE schedules DROP COLUMN suspended_to');
    db.execute('DROP TABLE schedule_sets');
    db.execute('ALTER TABLE schedules DROP COLUMN weekdays');
    db.execute('ALTER TABLE schedules DROP COLUMN anytime');
    db.execute('ALTER TABLE schedules DROP COLUMN remind');
    for (final sql in dropWaterScheduleTables) {
      db.execute(sql);
    }
    db.execute('UPDATE meta SET schema_version = 4 WHERE id = 1');
    db.close();

    final again = await reopened(o);
    final old = (await again.productDetail(pid)).ingredients.single;
    expect((old.labelAmount, old.folicAcidUg), (680.0, null));
    await again.saveProductIngredients(pid, const [
      IngredientDraft(
        nutrientId: 'folate',
        amountPerServing: 1700,
        unit: 'ug_DFE',
        labelAmount: 1700,
        labelUnit: 'ugDfe',
        folicAcidUg: 1020,
      ),
    ]);
    expect((await again.productDetail(pid)).ingredients.single.folicAcidUg, 1020);
    await again.close();
    final after = _raw(files, keys);
    addTearDown(after.close);
    expect(after.select('SELECT schema_version FROM meta').single.values.single, currentSchemaVersion);
  });

  test('danh sách sản phẩm: hộp đúng sản phẩm; sản phẩm đã lưu trữ chỉ khi xin', () async {
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    final a = await repo.addProduct('A', CountUnit.tablet, 1);
    final b = await repo.addProduct('B', CountUnit.capsule, 1);
    await repo.addBox(a, 30);
    await repo.addBox(b, 10);
    await repo.addBox(a, 5, expiryMonth: '2027-01');
    await repo.archiveProduct(b);
    final list = await repo.listProducts();
    expect(list.map((p) => (p.product.name, p.validRemaining)), [('A', 35.0)]);
    final all = await repo.listProducts(includeArchived: true);
    expect({for (final p in all) p.product.name: p.validRemaining}, {'A': 35.0, 'B': 10.0});
  });

  test('P2-7: getUiStates đọc nhiều khóa một lần, khóa chưa có thì không có; Drift và bộ nhớ như nhau', () async {
    final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    for (final JournalRepository j in [drift, InMemoryJournalRepository()]) {
      await j.setUiState('a', '1');
      await j.setUiState('b', '2');
      expect(await j.getUiStates(['a', 'b', 'c', 'a']), {'a': '1', 'b': '2'}, reason: '${j.runtimeType}');
      expect(await j.getUiStates(const []), isEmpty);
    }
  });
}
