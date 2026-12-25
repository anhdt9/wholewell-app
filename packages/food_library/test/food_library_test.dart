import 'dart:io';

import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

final _pack = ReferencePack.fromJsonString(File('../health_engine/assets/reference_pack.json').readAsStringSync());

class _TempStore implements FoodLibraryAssetStore {
  final String path;
  _TempStore(this.path);
  @override
  Future<String> prepareDatabaseFile({required String libraryVersion, required String expectedSha256}) async => path;
}

String _createSampleLibraryDb(Directory dir) {
  final path = '${dir.path}/sample_food_library.db';
  final db = sqlite3.open(path);
  db.execute('''
    CREATE TABLE meta (
      library_version TEXT NOT NULL,
      usda_release TEXT NOT NULL,
      fped_release TEXT NOT NULL,
      built_at TEXT NOT NULL,
      pack_version TEXT NOT NULL
    );
    CREATE TABLE foods (
      id TEXT PRIMARY KEY,
      kind TEXT NOT NULL,
      name_vi TEXT NOT NULL,
      name_en TEXT,
      aliases_vi TEXT,
      search_ascii TEXT NOT NULL,
      is_estimate INTEGER NOT NULL,
      added_sugar_known INTEGER NOT NULL,
      niacin_fortified_unseparated INTEGER NOT NULL,
      folate_unseparated INTEGER NOT NULL,
      default_portion_id TEXT
    );
    CREATE TABLE food_portions (
      id TEXT PRIMARY KEY,
      food_id TEXT NOT NULL,
      label_vi TEXT NOT NULL,
      grams REAL NOT NULL
    );
    CREATE TABLE food_nutrients_per_100g (
      food_id TEXT NOT NULL,
      nutrient_id TEXT NOT NULL,
      source TEXT NOT NULL,
      form TEXT,
      amount REAL NOT NULL,
      ul_amount REAL,
      unit TEXT NOT NULL
    );
    CREATE TABLE recipe_ingredients (
      food_id TEXT NOT NULL,
      position INTEGER NOT NULL,
      ingredient_id TEXT NOT NULL,
      grams REAL NOT NULL,
      PRIMARY KEY (food_id, position)
    );
    CREATE VIRTUAL TABLE foods_fts USING fts5(
      name_vi,
      aliases_vi,
      search_ascii,
      name_en,
      content='foods',
      content_rowid='rowid'
    );
    CREATE VIRTUAL TABLE foods_fts_vi USING fts5(
      name_vi,
      aliases_vi,
      content='foods',
      content_rowid='rowid',
      tokenize='unicode61 remove_diacritics 0'
    );
  ''');

  db.execute("INSERT INTO meta VALUES ('2026.11.25-1', 'FDC 2026-10', 'FPED 2021-2023', '2026-11-25', '2026.11.25-2')");

  // 1. Công thức Phở bò (estimate)
  db.execute(
    "INSERT INTO foods VALUES ('recipe:pho-bo', 'recipe', 'Phở bò', 'Beef noodle soup', 'pho bo tai nam', "
    "'pho bo tai nam beef noodle soup', 1, 1, 0, 0, 'p_pho_bat')",
  );
  db.execute("INSERT INTO food_portions VALUES ('p_pho_bat', 'recipe:pho-bo', '1 bát vừa', 450)");
  db.execute(
    "INSERT INTO food_nutrients_per_100g VALUES ('recipe:pho-bo', 'energyKcal', 'food', NULL, 100, NULL, 'kcal')",
  );
  db.execute("INSERT INTO food_nutrients_per_100g VALUES ('recipe:pho-bo', 'addedSugar', 'food', NULL, 0, NULL, 'g')");
  db.execute(
    "INSERT INTO food_nutrients_per_100g VALUES ('recipe:pho-bo', 'totalSugar', 'food', NULL, 1.5, NULL, 'g')",
  );

  // 2. Ngũ cốc tăng cường (folicAcid + vitE ul_amount * 2)
  db.execute(
    "INSERT INTO foods VALUES ('usda:173904', 'usda_sr', 'Ngũ cốc ăn sáng tăng cường', 'Breakfast cereal fortified', "
    "'ngu coc an sang', 'ngu coc an sang tang cuong breakfast cereal fortified', 0, 1, 1, 0, 'p_cereal_chen')",
  );
  db.execute("INSERT INTO food_portions VALUES ('p_cereal_chen', 'usda:173904', '1 chén', 30)");
  db.execute(
    "INSERT INTO food_nutrients_per_100g VALUES ('usda:173904', 'folicAcid', 'fortified', 'folic_acid', 200, NULL, 'ug')",
  );
  db.execute(
    "INSERT INTO food_nutrients_per_100g VALUES ('usda:173904', 'folate', 'food', 'natural_folate', 40, NULL, 'ug_DFE')",
  );
  db.execute(
    "INSERT INTO food_nutrients_per_100g VALUES ('usda:173904', 'vitE', 'fortified', 'synthetic_2r', 15, 30, 'mg')",
  );
  db.execute("INSERT INTO food_nutrients_per_100g VALUES ('usda:173904', 'vitE', 'food', NULL, 2, NULL, 'mg')");

  // 3. Món có footnote RRR-alpha-tocopherol + folate unseparated
  db.execute(
    "INSERT INTO foods VALUES ('usda:999001', 'usda_sr', 'Sữa hạt RRR vitamin E', 'Soy milk RRR vit E', NULL, "
    "'sua hat rrr vitamin e soy milk rrr vit e', 0, 0, 0, 1, NULL)",
  );
  db.execute(
    "INSERT INTO food_nutrients_per_100g VALUES ('usda:999001', 'vitE', 'fortified', 'natural_2r', 10, NULL, 'mg')",
  );
  db.execute("INSERT INTO food_nutrients_per_100g VALUES ('usda:999001', 'folate', 'food', NULL, 50, NULL, 'ug_DFE')");

  // Nguyên liệu món mẫu (thứ tự theo position, chèn ngược để kiểm ORDER BY).
  db.execute("INSERT INTO recipe_ingredients VALUES ('recipe:pho-bo', 1, 'usda:999001', 50)");
  db.execute("INSERT INTO recipe_ingredients VALUES ('recipe:pho-bo', 0, 'usda:173904', 400)");

  db.execute("INSERT INTO foods_fts(foods_fts) VALUES ('rebuild')");
  db.execute("INSERT INTO foods_fts_vi(foods_fts_vi) VALUES ('rebuild')");
  db.close();
  return path;
}

void main() {
  test('mở SQLite chỉ đọc có kiểm SHA-256, tìm không dấu FTS5 và thoát ký tự đặc biệt', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_fl_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = _createSampleLibraryDb(dir);
    final hash = await computeFileSha256(path);

    await expectLater(
      SqliteFoodLibraryRepository.open(
        store: _TempStore(path),
        libraryVersion: '2026.11.25-1',
        expectedSha256: '0' * 64,
      ),
      throwsA(isA<FoodLibraryIntegrityException>()),
    );

    final repo = await SqliteFoodLibraryRepository.open(
      store: _TempStore(path),
      libraryVersion: '2026.11.25-1',
      expectedSha256: hash,
    );
    addTearDown(repo.close);

    expect(repo.meta.packVersion, '2026.11.25-2');

    // Tìm tiếng Việt không dấu
    final pho = await repo.search('pho bo');
    expect(pho.single.id, 'recipe:pho-bo');
    expect(pho.single.isEstimate, isTrue);
    expect(pho.single.defaultPortionGrams, 450);

    // Ký tự đặc biệt FTS5 không văng lỗi
    expect(await repo.search('"*()-:'), isEmpty);
    final specialQuery = await repo.search('pho "bo" (tai) -nam*');
    expect(specialQuery.single.id, 'recipe:pho-bo');
    // Có dấu kèm ký tự đặc biệt: tầng đúng dấu cũng không văng lỗi.
    expect((await repo.search('phở "bò" (tái)*')).single.id, 'recipe:pho-bo');
  });

  test('thư viện thiếu chỉ mục tìm có dấu thì báo lỗi toàn vẹn (food-search-exact-word)', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_fl_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = _createSampleLibraryDb(dir);
    sqlite3.open(path)
      ..execute('DROP TABLE foods_fts_vi')
      ..close();
    await expectLater(
      SqliteFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: 'test', alreadyVerified: true),
      throwsA(isA<FoodLibraryIntegrityException>()),
    );
  });

  test('thư viện thiếu bảng nguyên liệu món mẫu thì báo lỗi toàn vẹn (home-recipe-from-template)', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_fl_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = _createSampleLibraryDb(dir);
    sqlite3.open(path)
      ..execute('DROP TABLE recipe_ingredients')
      ..close();
    await expectLater(
      SqliteFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: 'test', alreadyVerified: true),
      throwsA(isA<FoodLibraryIntegrityException>()),
    );
  });

  test('recipeIngredients: nguyên liệu món mẫu theo thứ tự, kèm tên; món khác trả rỗng', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_fl_');
    final path = _createSampleLibraryDb(dir);
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: path,
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(() async {
      await repo.close();
      dir.deleteSync(recursive: true);
    });
    final ings = await repo.recipeIngredients('recipe:pho-bo');
    expect(
      [for (final i in ings) (i.foodRef, i.nameVi, i.grams)],
      [('usda:173904', 'Ngũ cốc ăn sáng tăng cường', 400.0), ('usda:999001', 'Sữa hạt RRR vitamin E', 50.0)],
    );
    expect(await repo.recipeIngredients('usda:173904'), isEmpty);
    expect(await repo.recipeIngredients('recipe:khong-co'), isEmpty);
  });

  test('thư viện thật: 34 món mẫu có nguyên liệu, tổng gam bằng khẩu phần mặc định; phở bò 6 nguyên liệu', () async {
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: '../../app/assets/food_library.db',
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(repo.close);
    final pho = await repo.recipeIngredients('recipe:pho-bo');
    expect([for (final i in pho) i.grams], [180, 75, 250, 20, 20, 5]);
    final ids = sqlite3.open('../../app/assets/food_library.db', mode: OpenMode.readOnly);
    addTearDown(ids.close);
    final recipeIds = [for (final r in ids.select("SELECT id FROM foods WHERE kind = 'recipe'")) r['id'] as String];
    expect(recipeIds, hasLength(34));
    for (final id in recipeIds) {
      final ings = await repo.recipeIngredients(id);
      final detail = (await repo.getById(id))!;
      expect(ings, isNotEmpty, reason: id);
      expect(ings.fold<double>(0, (s, i) => s + i.grams), detail.defaultPortion!.grams, reason: id);
      for (final i in ings) {
        expect(await repo.getById(i.foodRef), isNotNull, reason: '$id: ${i.foodRef}');
      }
    }
  });

  test('thư viện thật: món thiếu số không mất phần đã biết (kiểm toán 24/12/2026, D08, D09)', () async {
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: '../../app/assets/food_library.db',
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(repo.close);
    Future<IntakeItem> bowl(String id, double grams) async {
      final food = (await repo.getById(id))!;
      return itemFromLines(
        label: food.nameVi,
        source: IntakeSource.food,
        lines: repo.computeLines(food, grams, pack: _pack),
        meal: MealSlot.lunch,
        at: DateTime(2026, 12, 25, 12),
        addedSugarKnown: food.addedSugarKnown,
        entryId: '$id-$grams',
      );
    }

    // Canh chua: 6 g đường trắng mỗi bát đã biết, nước dùng chưa rõ.
    final one = sugarCheck(_pack, [await bowl('recipe:canh-chua-ca', 300)]);
    expect(one.addedSugarG, closeTo(5.9976, 1e-3));
    expect(one.mealsOverLimit, isEmpty);
    expect(one.unknownSugarFoods, ['Canh chua cá'], reason: 'vẫn ghi là chưa rõ');
    final two = sugarCheck(_pack, [
      await bowl('recipe:canh-chua-ca', 300),
      await bowl('recipe:canh-chua-ca', 300.0001),
    ]);
    expect(two.mealsOverLimit.single.grams, closeTo(11.9952, 1e-3));

    // Phở bò: không nguyên liệu nào rõ là có đường, không ghi dòng 0.
    final pho = (await repo.getById('recipe:pho-bo'))!;
    expect(pho.addedSugarKnown, isFalse);
    expect(pho.nutrientsPer100g.where((n) => n.nutrientId == 'addedSugar'), isEmpty);

    // Kem tươi béo: USDA chỉ ghi retinol, tổng vitamin A ít nhất bằng lượng đó.
    final cream = await bowl('usda:2346386', 100);
    expect((cream.amount('vitA'), cream.amount('retinol')), (327, 327));
  });

  test('knows: không có dòng là 0 g khi món có đủ năng lượng, là chưa rõ khi món thiếu năng lượng (D10)', () {
    FoodDetail food(Map<String, double> amounts, {Set<String> partial = const {}}) => FoodDetail(
      id: 'x',
      kind: FoodKind.usdaSr,
      nameVi: 'x',
      isEstimate: false,
      addedSugarKnown: true,
      niacinFortifiedUnseparated: false,
      folateUnseparated: false,
      portions: const [],
      nutrientsPer100g: [
        for (final MapEntry(:key, :value) in amounts.entries)
          FoodNutrientPer100g(
            nutrientId: key,
            source: IntakeSource.food,
            amount: value,
            unit: key == 'energyKcal' ? 'kcal' : 'g',
            partial: partial.contains(key),
          ),
      ],
    );
    List<String> unknown(FoodDetail f) => [
      for (final id in mainFoodAmounts)
        if (!f.knows(id)) id,
    ];

    expect(unknown(food({'energyKcal': 900, 'fat': 100})), isEmpty);
    expect(unknown(food({'energyKcal': 0})), isEmpty);
    expect(unknown(food({'fat': 93.7})), ['energyKcal', 'protein', 'carbohydrate']);
    expect(unknown(food({'protein': 0, 'fat': 93.7, 'carbohydrate': 0})), ['energyKcal']);
    expect(unknown(food(const {})), mainFoodAmounts);
    // Món nhà nấu chỉ cộng được một phần: có dòng nhưng chưa đủ.
    final partial = food({'energyKcal': 90, 'protein': 5, 'fat': 1}, partial: {'energyKcal', 'fat'});
    expect(unknown(partial), ['energyKcal', 'fat', 'carbohydrate']);
    expect(
      [
        for (final l in computeFoodIntakeLines(partial, 200, pack: _pack))
          (l.nutrientId, l.amounts.values.single, l.uncertain),
      ],
      [('energyKcal', 180, true), ('protein', 10, false), ('fat', 2, true)],
    );
  });

  test('thư viện thật: món tìm được đều có đủ năng lượng, đạm, béo, bột đường; món thiếu năng lượng chỉ còn đọc theo '
      'mã (D10)', () async {
    final lib = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: '../../app/assets/food_library.db',
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(lib.close);
    // Dầu ô liu: tên cũ trỏ vào bản ghi không có số năng lượng, nay vào bản ghi có đủ số.
    final hits = await lib.search('dầu ô liu');
    expect(hits.first.id, 'usda:2710186');
    expect(hits.map((h) => h.id), isNot(contains('usda:748608')));
    for (final h in hits) {
      final food = (await lib.getById(h.id))!;
      expect(mainFoodAmounts.where((id) => !food.knows(id)), isEmpty, reason: '${h.id} ${h.nameVi}');
    }
    // Món nhà nấu, nhật ký đã lưu bằng mã cũ vẫn đọc được, đúng tên.
    final old = (await lib.getById('usda:748608'))!;
    expect(old.nameVi, 'Dầu ô liu');
    expect(old.knows('energyKcal'), isFalse);
  });

  test('truy vấn khớp trọn từ: bỏ dấu sao, giữ dấu khi gõ có dấu, bỏ tầng có dấu khi không cần', () {
    expect(buildSafeFts5MatchQuery('Cá  mú', prefix: false), '"ca" "mu"');
    expect(buildSafeFts5MatchQuery('Cá mú'), '"ca"* "mu"*');
    expect(buildAccentedFts5MatchQuery('Cá  MÚ'), '"cá" "mú"');
    expect(buildAccentedFts5MatchQuery('Ổi'), '"ổi"');
    expect(buildAccentedFts5MatchQuery('"bơ"*(-:'), '"bơ"');
    expect(buildAccentedFts5MatchQuery('đậu-phộng'), '"đậu" "phộng"');
    // Không có từ mang dấu: tầng có dấu trùng tầng không dấu nên bỏ.
    expect(buildAccentedFts5MatchQuery('ca mu'), isNull);
    expect(buildAccentedFts5MatchQuery('"*()-:'), isNull);
    // Dấu tổ hợp rời (NFD): để tầng không dấu lo.
    expect(buildAccentedFts5MatchQuery('bo\u031B'), isNull);
  });

  test('computeLines giữ totalSugar ngoài engine, tách folicAcid và ulAmounts của vitE', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_fl_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = _createSampleLibraryDb(dir);
    final hash = await computeFileSha256(path);
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: hash);
    addTearDown(repo.close);

    // Món có totalSugar chỉ để hiển thị
    final pho = (await repo.getById('recipe:pho-bo'))!;
    expect(pho.displayAmountPer100g('totalSugar'), 1.5);
    final phoLines = repo.computeLines(pho, 200, pack: _pack);
    expect(phoLines.any((l) => l.nutrientId == 'totalSugar'), isFalse);
    expect(phoLines.firstWhere((l) => l.nutrientId == 'energyKcal').amounts['energyKcal'], 200);

    // Cereal 50 g: folicAcid = 100 ug -> folate = 170, natural folate = 20; vitE fort = 7.5 (ul 15), food = 1
    final cereal = (await repo.getById('usda:173904'))!;
    expect(cereal.niacinFortifiedUnseparated, isTrue);
    final cLines = repo.computeLines(cereal, 50, pack: _pack);
    final faLine = cLines.firstWhere((l) => l.nutrientId == 'folicAcid');
    expect(faLine.amounts['folicAcid'], closeTo(100, 1e-9));
    expect(faLine.amounts['folate'], closeTo(170, 1e-9));

    final veFort = cLines.firstWhere((l) => l.nutrientId == 'vitE' && l.source == IntakeSource.fortified);
    expect(veFort.amounts['vitE'], closeTo(7.5, 1e-9));
    expect(veFort.ulAmounts?['vitE'], closeTo(15.0, 1e-9));

    // Ngoại lệ RRR vitE: ulAmounts == null -> tính 1x theo amounts
    final rrr = (await repo.getById('usda:999001'))!;
    expect(rrr.folateUnseparated, isTrue);
    final rrrLines = repo.computeLines(rrr, 100, pack: _pack);
    final rrrVe = rrrLines.firstWhere((l) => l.nutrientId == 'vitE');
    expect(rrrVe.amounts['vitE'], 10);
    expect(rrrVe.ulAmounts, isNull);
  });

  test('tìm trên thư viện thật: tính calo sau khi cắt N dòng cho kết quả như câu tính calo cho mọi món khớp '
      '(rà soát 09/12/2026, mục 9.2; ba tầng theo food-search-exact-word)', () async {
    const path = '../../app/assets/food_library.db';
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: path,
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(repo.close);
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    addTearDown(db.close);
    // Tính calo cho mọi món khớp rồi mới sắp xếp, cắt; ghép ba tầng như đặc tả.
    const kcal = '''COALESCE((SELECT SUM(n.amount) FROM food_nutrients_per_100g n
          WHERE n.food_id = f.id AND n.nutrient_id = 'energyKcal'), 0.0)''';
    List<(String, double)> tier(String table, String weights, String match, int limit) => [
      for (final r in db.select(
        'SELECT f.id, $kcal AS kcal FROM $table JOIN foods f ON f.rowid = $table.rowid '
        'LEFT JOIN food_portions p ON p.id = f.default_portion_id WHERE $table MATCH ? '
        "ORDER BY (f.kind = 'recipe') DESC, bm25($table, $weights), length(f.name_vi) LIMIT ?",
        [match, limit],
      ))
        (r['id'] as String, (r['kcal'] as num).toDouble()),
    ];
    List<(String, double)> reference(String query, int limit) {
      if (query.trim().isEmpty) {
        return [
          for (final r in db.select(
            'SELECT f.id, $kcal AS kcal FROM foods f LEFT JOIN food_portions p ON p.id = f.default_portion_id '
            "ORDER BY (f.kind = 'recipe') DESC, f.name_vi LIMIT ?",
            [limit],
          ))
            (r['id'] as String, (r['kcal'] as num).toDouble()),
        ];
      }
      final accented = buildAccentedFts5MatchQuery(query);
      final all = [
        if (accented != null) ...tier('foods_fts_vi', '10.0, 5.0', accented, limit),
        ...tier('foods_fts', '10.0, 5.0, 8.0, 3.0', buildSafeFts5MatchQuery(query, prefix: false)!, limit),
        ...tier('foods_fts', '10.0, 5.0, 8.0, 3.0', buildSafeFts5MatchQuery(query)!, limit),
      ];
      final seen = <String>{};
      return [
        for (final e in all)
          if (seen.add(e.$1)) e,
      ].take(limit).toList();
    }

    for (final q in ['', 'c', 'a', 'com', 'cơm gà', 'thit bo', 'sua', 'bơ', 'ổi', 'thit b']) {
      final now = await repo.search(q, limit: 50);
      expect([for (final f in now) (f.id, f.energyKcalPer100g)], reference(q, 50), reason: 'tìm "$q"');
    }
  });

  test('tìm trên thư viện thật: từ ngắn ra đúng món, có dấu không lẫn món khác dấu (food-search-exact-word)', () async {
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: '../../app/assets/food_library.db',
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(repo.close);
    Future<List<String>> top5(String q) async => [for (final f in await repo.search(q, limit: 5)) f.id];

    expect(await top5('ổi'), contains('usda:173044'));
    expect(await top5('ớt'), contains('usda:170106'));
    expect(await top5('sả'), contains('usda:168573'));
    expect(await top5('cá mú'), contains('usda:171962'));
    expect(await top5('mì ý'), contains('usda:2758998'));
    expect((await repo.search('ổi', limit: 1)).single.nameVi, 'Ổi');

    // "bơ" có dấu: quả bơ trong 5 món đầu, không món bò nào đứng trước nó.
    final bo = [for (final f in await repo.search('bơ', limit: 30)) f.nameVi];
    final avocado = bo.indexOf('Quả bơ');
    expect(avocado, inInclusiveRange(0, 4));
    expect(bo.take(avocado).where((n) => n.toLowerCase().contains('bò')), isEmpty);
    // "bo" không dấu vẫn ra cả bò và bơ.
    final boAscii = [for (final f in await repo.search('bo', limit: 30)) f.nameVi];
    expect(boAscii, contains('Phở bò'));
    expect(boAscii, contains('Quả bơ'));
    // Gõ dở vẫn ra như khớp đầu từ.
    expect(await repo.search('thit b', limit: 5), isNotEmpty);
  });

  test('tìm trên thư viện thật: tên tiếng Việt, không dấu, cách gọi Bắc và Nam ra cùng món (food-names-vi)', () async {
    final repo = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: '../../app/assets/food_library.db',
      expectedSha256: 'test',
      alreadyVerified: true,
    );
    addTearDown(repo.close);
    Future<List<String>> top5(String q) async => [for (final f in await repo.search(q, limit: 5)) f.id];

    expect(await top5('rau muong'), contains('usda:169301'));
    expect(await top5('rau muống'), contains('usda:169301'));
    // Thịt heo (Nam) và thịt lợn (Bắc).
    expect(await top5('thịt heo xay'), contains('usda:2514745'));
    expect(await top5('thit lon xay'), contains('usda:2514745'));
    // Đậu phộng (Nam) và lạc (Bắc).
    expect(await top5('đậu phộng rang'), contains('usda:173806'));
    expect(await top5('lạc rang'), contains('usda:173806'));
    // Dứa (Bắc) và thơm, khóm (Nam).
    expect(await top5('trái thơm'), contains('usda:2346398'));
    expect(await top5('khóm'), contains('usda:2346398'));

    final muong = (await repo.search('rau muống', limit: 1)).single;
    expect(muong.nameVi, 'Rau muống (sống)');
    expect(muong.nameEn, 'Water convolvulus,raw');
  });
}
