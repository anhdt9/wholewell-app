// Cột tìm kiếm không dấu `name_ascii` và index cho món tự tạo / món nhà nấu (v16): nâng cấp giữ dữ liệu cũ, lọc đúng
// dấu tiếng Việt, `đ`/`Đ`, bỏ qua món đã lưu trữ, cập nhật khi sửa tên món nhà nấu và dùng index mới.
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:journal_db/src/connection.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Database _raw(DbFiles files, FakeSecureKeyStore keys) {
  final db = sqlite3.open(files.db.path);
  setUpConnection(db, keys.key!);
  return db;
}

void main() {
  test('nâng lược đồ v15 lên v16: điền sẵn name_ascii cho dữ liệu cũ và tạo index', () async {
    final dir = tempDir();
    final keys = FakeSecureKeyStore();
    final o = testOpener(dir, keys);
    final repo = await createdRepo(o);
    final cid = await repo.saveCustomFood(
      const CustomFoodInput(
        name: 'Đậu hũ sốt cà',
        portionUnit: 'phần',
        labelBasisQty: 1,
        labelBasisUnit: 'phần',
        lines: [
          CustomFoodLine(nutrientId: 'energyKcal', labelAmount: 150, labelUnit: 'kcal', source: IntakeSource.food),
        ],
      ),
    );
    final hid = await repo.saveHomeRecipe(
      const HomeRecipeInput(
        name: 'Phở bò tái chín',
        servings: 2,
        items: [HomeRecipeItem(foodRef: 'usda:1', nameSnapshot: 'Bánh phở', grams: 200)],
      ),
    );
    await repo.close();

    // Đưa về trạng thái v15.
    final files = DbFiles(dir);
    final db = _raw(files, keys);
    for (final sql in dropFoodSearchAscii) {
      db.execute(sql);
    }
    db.execute('UPDATE meta SET schema_version = 15 WHERE id = 1');
    db.close();

    final again = await reopened(o);
    expect((await again.searchCustomFoods('dau hu')).map((c) => c.id), [cid]);
    expect((await again.searchCustomFoods('ĐẬU HŨ')).map((c) => c.id), [cid]);
    expect((await again.homeRecipes(query: 'pho bo')).map((h) => h.id), [hid]);
    expect((await again.homeRecipes(query: '  ---  ')).map((h) => h.id), [hid]);
    await again.close();

    final after = _raw(files, keys);
    addTearDown(after.close);
    expect(after.select('SELECT schema_version FROM meta').single.values.single, currentSchemaVersion);
    final customPlan = after
        .select('EXPLAIN QUERY PLAN SELECT * FROM custom_foods WHERE archived = 0 ORDER BY created_at DESC, id DESC')
        .map((r) => r['detail'].toString())
        .join(' | ');
    final homePlan = after
        .select('EXPLAIN QUERY PLAN SELECT * FROM home_recipes WHERE archived = 0 ORDER BY updated_at DESC, id DESC')
        .map((r) => r['detail'].toString())
        .join(' | ');
    expect(customPlan, contains('custom_foods_active'));
    expect(homePlan, contains('home_recipes_active'));
  });

  test('tìm món tự tạo và món nhà nấu: bỏ ký tự đặc biệt, loại bỏ đã lưu trữ, sửa tên cập nhật name_ascii', () async {
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    addTearDown(repo.close);

    final c1 = await repo.saveCustomFood(
      const CustomFoodInput(
        name: 'Sữa tươi 100% nguyên chất',
        portionUnit: 'ml',
        labelBasisQty: 100,
        labelBasisUnit: 'ml',
        lines: [
          CustomFoodLine(nutrientId: 'energyKcal', labelAmount: 62, labelUnit: 'kcal', source: IntakeSource.food),
        ],
      ),
    );
    final c2 = await repo.saveCustomFood(
      const CustomFoodInput(
        name: 'Sữa đặc có đường',
        portionUnit: 'g',
        labelBasisQty: 30,
        labelBasisUnit: 'g',
        lines: [
          CustomFoodLine(nutrientId: 'energyKcal', labelAmount: 98, labelUnit: 'kcal', source: IntakeSource.food),
        ],
      ),
    );
    expect((await repo.searchCustomFoods('100%')).map((c) => c.id), [c1]);
    expect((await repo.searchCustomFoods('sua dac')).map((c) => c.id), [c2]);
    expect((await repo.searchCustomFoods('sua', limit: 1)).map((c) => c.id), [c2]);
    await repo.archiveCustomFood(c2);
    expect((await repo.searchCustomFoods('sua')).map((c) => c.id), [c1]);

    final h = await repo.saveHomeRecipe(
      const HomeRecipeInput(
        name: 'Canh chua cá lóc',
        servings: 4,
        items: [HomeRecipeItem(foodRef: 'usda:2', nameSnapshot: 'Cá lóc', grams: 300)],
      ),
    );
    expect((await repo.homeRecipes(query: 'ca loc')).map((r) => r.id), [h]);
    await repo.saveHomeRecipe(
      const HomeRecipeInput(
        name: 'Canh bí đỏ thịt băm',
        servings: 4,
        items: [HomeRecipeItem(foodRef: 'usda:3', nameSnapshot: 'Bí đỏ', grams: 300)],
      ),
      id: h,
    );
    expect(await repo.homeRecipes(query: 'ca loc'), isEmpty);
    expect((await repo.homeRecipes(query: 'bi do')).map((r) => r.id), [h]);
    expect(await repo.homeRecipes(query: 'bi_do'), [isA<HomeRecipe>().having((r) => r.id, 'id', h)]);
  });
}
