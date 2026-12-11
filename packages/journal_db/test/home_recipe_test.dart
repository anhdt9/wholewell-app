// Món nhà nấu (v11; docs/specs/home-recipes.md): lưu, sửa (thay nguyên liệu, giữ ngày tạo), bỏ lưu, tìm không dấu,
// nâng lược đồ từ v10, sao lưu và xuất JSON giữ món.
import 'package:clock/clock.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final _now = testNow();

Future<void> _eachRepo(Future<void> Function(JournalRepository repo, String name) body) async {
  final memory = InMemoryJournalRepository();
  await withClock(Clock.fixed(_now), () => body(memory, 'bộ nhớ'));
  final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
  await withClock(Clock.fixed(_now), () => body(drift, 'CSDL'));
  await drift.close();
}

const _soup = HomeRecipeInput(
  name: 'Canh chua nhà mình',
  servings: 4,
  items: [
    HomeRecipeItem(foodRef: 'usda:1', nameSnapshot: 'Cá lóc, sống', grams: 300),
    HomeRecipeItem(foodRef: 'usda:2', nameSnapshot: 'Cà chua, sống', grams: 150),
    HomeRecipeItem(foodRef: 'recipe:canh-chua', nameSnapshot: 'Canh chua', grams: 50.5),
  ],
);

void main() {
  test('mã home:<id>', () {
    expect(homeRecipeRef(12), 'home:12');
    expect(homeRecipeIdOf('home:12'), 12);
    expect(homeRecipeIdOf('usda:12'), isNull);
    expect(homeRecipeIdOf(null), isNull);
  });

  test('lưu, đọc lại đúng thứ tự nguyên liệu; tìm không dấu; sửa thay nguyên liệu; bỏ lưu thì ẩn', () async {
    await _eachRepo((repo, name) async {
      final id = await repo.saveHomeRecipe(_soup);
      final r = (await repo.homeRecipeById(id))!;
      expect((r.name, r.servings, r.archived, r.createdAt), ('Canh chua nhà mình', 4.0, false, _now), reason: name);
      expect(
        [for (final i in r.items) (i.foodRef, i.nameSnapshot, i.grams)],
        [
          ('usda:1', 'Cá lóc, sống', 300.0),
          ('usda:2', 'Cà chua, sống', 150.0),
          ('recipe:canh-chua', 'Canh chua', 50.5),
        ],
        reason: name,
      );
      expect(r.totalGrams, 500.5, reason: name);
      expect(r.foodRef, 'home:$id', reason: name);

      expect((await repo.homeRecipes(query: 'canh')).map((x) => x.id), [id], reason: name);
      expect((await repo.homeRecipes(query: 'NHA MINH')).map((x) => x.id), [id], reason: name);
      expect(await repo.homeRecipes(query: 'phở'), isEmpty, reason: name);

      final later = _now.add(const Duration(hours: 1));
      await withClock(Clock.fixed(later), () async {
        final again = await repo.saveHomeRecipe(
          const HomeRecipeInput(
            name: 'Canh chua ít dầu',
            servings: 3,
            items: [HomeRecipeItem(foodRef: 'usda:2', nameSnapshot: 'Cà chua, sống', grams: 200)],
          ),
          id: id,
        );
        expect(again, id, reason: name);
      });
      final edited = (await repo.homeRecipeById(id))!;
      expect(
        (edited.name, edited.servings, edited.items.length, edited.items.single.grams),
        ('Canh chua ít dầu', 3.0, 1, 200.0),
        reason: name,
      );
      expect(edited.createdAt, _now, reason: name);

      final other = await repo.saveHomeRecipe(
        const HomeRecipeInput(
          name: 'Yến mạch sữa chuối',
          servings: 1,
          items: [HomeRecipeItem(foodRef: 'usda:3', nameSnapshot: 'Yến mạch', grams: 40)],
        ),
      );
      await repo.archiveHomeRecipe(id);
      expect((await repo.homeRecipes()).map((x) => x.id), [other], reason: name);
      expect((await repo.homeRecipeById(id))!.archived, isTrue, reason: name);
    });
  });

  test('sửa món không có: lỗi, không tạo món mới', () async {
    await _eachRepo((repo, name) async {
      await expectLater(repo.saveHomeRecipe(_soup, id: 999), throwsA(anything), reason: name);
      expect(await repo.homeRecipes(), isEmpty, reason: name);
    });
  });

  test('nâng lược đồ v10 lên v11: CSDL cũ mở được, có bảng món nhà nấu', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore());
    final repo = await createdRepo(o);
    for (final sql in [...dropHomeRecipesTables, 'UPDATE meta SET schema_version = 10']) {
      await repo.db.customStatement(sql);
    }
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    final id = await migrated.saveHomeRecipe(_soup);
    expect((await migrated.homeRecipeById(id))!.items, hasLength(3));
    await migrated.close();
  });

  test('sao lưu rồi khôi phục giữ món nhà nấu; xuất JSON có hai bảng', () async {
    final dir = tempDir();
    final opener = testOpener(dir, FakeSecureKeyStore());
    final repo1 = await createdRepo(opener);
    final id = await repo1.saveHomeRecipe(_soup);
    final json = await repo1.exportReadableJson();
    final tables = json['tables']! as Map<String, Object?>;
    expect((tables['home_recipes']! as List).single, containsPair('name', 'Canh chua nhà mình'));
    expect(tables['home_recipe_items']! as List, hasLength(3));

    final bytes = await opener.exportBackup(openRepository: repo1, secret: 'pass-1', memoryKiB: 256, iterations: 1);
    final res = await opener.restoreFromBackup(backupBytes: bytes, secret: 'pass-1', openRepository: repo1);
    final repo2 = ((res as RestoreSucceeded).openOutcome as Opened).repository;
    final r = (await repo2.homeRecipeById(id))!;
    expect(r.name, 'Canh chua nhà mình');
    expect(r.items.map((i) => i.grams), [300.0, 150.0, 50.5]);
    await repo2.close();
  });
}
