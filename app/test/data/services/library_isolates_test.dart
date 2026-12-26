// Thư viện món và DSLD chạy ở isolate nền (ADR 0008, PR 5a-4).
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:wholewell/data/services/background_host.dart';
import 'package:wholewell/data/services/library_isolates.dart';

Directory _tempDir() {
  final d = Directory.systemTemp.createTempSync('wholewell_lib_');
  addTearDown(() {
    if (d.existsSync()) d.deleteSync(recursive: true);
  });
  return d;
}

String _foodDb(Directory dir) {
  final path = '${dir.path}/food.db';
  sqlite3.open(path)
    ..execute('''
      CREATE TABLE meta (library_version TEXT, usda_release TEXT, fped_release TEXT, built_at TEXT, pack_version TEXT);
      CREATE TABLE foods (
        id TEXT PRIMARY KEY, kind TEXT NOT NULL, name_vi TEXT NOT NULL, name_en TEXT, aliases_vi TEXT,
        search_ascii TEXT NOT NULL, is_estimate INTEGER NOT NULL, added_sugar_known INTEGER NOT NULL,
        niacin_fortified_unseparated INTEGER NOT NULL, folate_unseparated INTEGER NOT NULL, default_portion_id TEXT
      );
      CREATE TABLE food_portions (id TEXT PRIMARY KEY, food_id TEXT NOT NULL, label_vi TEXT NOT NULL, grams REAL);
      CREATE TABLE food_nutrients_per_100g (
        food_id TEXT NOT NULL, nutrient_id TEXT NOT NULL, source TEXT NOT NULL, form TEXT, amount REAL NOT NULL,
        ul_amount REAL, unit TEXT NOT NULL
      );
      CREATE TABLE recipe_ingredients (
        food_id TEXT NOT NULL, position INTEGER NOT NULL, ingredient_id TEXT NOT NULL, grams REAL NOT NULL,
        PRIMARY KEY (food_id, position)
      );
      CREATE VIRTUAL TABLE foods_fts USING fts5(
        name_vi, aliases_vi, search_ascii, name_en, content='foods', content_rowid='rowid'
      );
      CREATE VIRTUAL TABLE foods_fts_vi USING fts5(
        name_vi, aliases_vi, content='foods', content_rowid='rowid', tokenize='unicode61 remove_diacritics 0'
      );
      INSERT INTO meta VALUES ('lib-1', 'FDC', 'FPED', '2026-11-29', 'pack-1');
      INSERT INTO foods VALUES ('recipe:pho-bo', 'recipe', 'Phở bò', 'Beef noodle soup', 'pho bo',
        'pho bo beef noodle soup', 1, 1, 0, 0, 'p1');
      INSERT INTO food_portions VALUES ('p1', 'recipe:pho-bo', '1 bát', 450);
      INSERT INTO food_nutrients_per_100g VALUES ('recipe:pho-bo', 'energyKcal', 'food', NULL, 100, NULL, 'kcal');
      INSERT INTO foods VALUES ('usda:1', 'usda_sr', 'Gạo', NULL, NULL, 'gao', 0, 1, 0, 0, NULL);
      INSERT INTO recipe_ingredients VALUES ('recipe:pho-bo', 0, 'usda:1', 450);
      INSERT INTO foods_fts(foods_fts) VALUES ('rebuild');
      INSERT INTO foods_fts_vi(foods_fts_vi) VALUES ('rebuild');
    ''')
    ..close();
  return path;
}

String _dsldDb(Directory dir) {
  final path = '${dir.path}/dsld.db';
  sqlite3.open(path)
    ..execute('''
      CREATE TABLE meta (
        library_version TEXT, dsld_release TEXT, built_at TEXT, product_count INTEGER, fact_count INTEGER
      );
      CREATE TABLE products (
        dsld_id INTEGER PRIMARY KEY, barcode TEXT NOT NULL, product_name TEXT NOT NULL, brand_name TEXT NOT NULL,
        serving_size TEXT NOT NULL, supplement_form TEXT NOT NULL,
        suggested_use TEXT NOT NULL, other_ingredients TEXT NOT NULL DEFAULT '', amount_serving_id INTEGER
      );
      CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
      CREATE TABLE dv_groups (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
      CREATE TABLE servings (id INTEGER PRIMARY KEY, name TEXT NOT NULL);
      CREATE TABLE facts (
        id INTEGER PRIMARY KEY, dsld_id INTEGER NOT NULL, ingredient TEXT NOT NULL,
        category_id INTEGER NOT NULL, amount TEXT NOT NULL, unit TEXT NOT NULL,
        dv_group_id INTEGER NOT NULL, form TEXT NOT NULL DEFAULT '', level INTEGER DEFAULT 0, serving_id INTEGER
      );
      CREATE VIRTUAL TABLE products_fts USING fts5(
        product_name, brand_name, content='products', content_rowid='dsld_id'
      );
      INSERT INTO meta VALUES ('dsld-1', 'test', '2026-11-29', 1, 1);
      INSERT INTO products VALUES (268234, '023249012344', 'Vitamin D3 + K2', 'Sports Research', '1 Softgel',
        'Softgel', 'Take 1 daily', 'Coconut oil', NULL);
      INSERT INTO categories VALUES (1, 'vitamin');
      INSERT INTO dv_groups VALUES (1, 'Adults');
      INSERT INTO facts (dsld_id, ingredient, category_id, amount, unit, dv_group_id)
        VALUES (268234, 'Vitamin D', 1, '125', 'mcg', 1);
      INSERT INTO products_fts(products_fts) VALUES ('rebuild');
    ''')
    ..close();
  return path;
}

int _double(int x) => x * 2;

Never _fail(int _) => throw const FormatException('lỗi trong isolate');

void main() {
  test('BackgroundHost: chạy lời gọi ở isolate nền, lỗi giữ nguyên kiểu, đóng rồi thì không gọi được', () async {
    final host = await BackgroundHost.spawn(() => 21);
    expect(await host.run(_double), 42);
    await expectLater(host.run(_fail), throwsA(isA<FormatException>()));
    await host.close();
    await expectLater(host.run(_double), throwsStateError);
  });

  test('thư viện món ở isolate nền: kiểm SHA-256, tìm, lấy chi tiết', () async {
    final path = _foodDb(_tempDir());
    final sha = await computeFileSha256(path);
    await expectLater(
      IsolateFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: '0' * 64),
      throwsA(isA<FoodLibraryIntegrityException>()),
    );
    final repo = await IsolateFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha);
    addTearDown(repo.close);
    expect(repo.meta.libraryVersion, 'lib-1');
    final found = await repo.search('pho');
    expect(found.single.nameVi, 'Phở bò');
    expect(found.single.energyKcalPer100g, 100);
    final detail = await repo.getById('recipe:pho-bo');
    expect(detail?.portions.single.grams, 450);
    expect(await repo.getById('khong-co'), isNull);
    // Nguyên liệu món mẫu (đặc tả home-recipe-from-template) đi qua isolate nền.
    final ings = await repo.recipeIngredients('recipe:pho-bo');
    expect([for (final i in ings) (i.foodRef, i.nameVi, i.grams)], [('usda:1', 'Gạo', 450.0)]);
  });

  test('thư viện DSLD ở isolate nền: mã vạch, tìm theo tên, chi tiết', () async {
    final path = _dsldDb(_tempDir());
    final sha = await computeDsldFileSha256(path);
    await expectLater(
      IsolateDsldLibraryRepository.openVerifiedPath(path: path, expectedSha256: '0' * 64),
      throwsA(isA<DsldLibraryIntegrityException>()),
    );
    final repo = await IsolateDsldLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha);
    addTearDown(repo.close);
    expect(repo.meta.productCount, 1);
    expect((await repo.findByBarcode('0 23249 01234 4')).single.facts.single.ingredient, 'Vitamin D');
    expect((await repo.searchByName('vitamin')).single.dsldId, 268234);
    expect((await repo.getDetail(268234))?.brandName, 'Sports Research');
  });
}
