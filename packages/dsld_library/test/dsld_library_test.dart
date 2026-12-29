import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

Future<String> _createSampleDb(String dir, {bool percents = true}) async {
  final dbPath = p.join(dir, 'sample_dsld.db');
  final db = sqlite3.open(dbPath);
  db.execute('''
    CREATE TABLE meta (
      library_version TEXT NOT NULL,
      dsld_release TEXT NOT NULL,
      built_at TEXT NOT NULL,
      product_count INTEGER NOT NULL,
      fact_count INTEGER NOT NULL
    );
  ''');
  db.execute("INSERT INTO meta VALUES ('2026.01.16-test', 'test', '2026-11-26', 2, 2);");
  db.execute('''
    CREATE TABLE products (
      dsld_id INTEGER PRIMARY KEY,
      barcode TEXT NOT NULL,
      product_name TEXT NOT NULL,
      brand_name TEXT NOT NULL,
      serving_size TEXT NOT NULL,
      supplement_form TEXT NOT NULL,
      suggested_use TEXT NOT NULL,
      other_ingredients TEXT NOT NULL DEFAULT '',
      amount_serving_id INTEGER
    );
  ''');
  db.execute('''
    INSERT INTO products VALUES
      (268234, '023249012344', 'Vitamin D3 + K2', 'Sports Research', '1 Liquid Veggie Softgel', 'Softgel', 'Take 1 softgel daily', 'Coconut oil, tapioca starch', NULL),
      (100001, '0074312706400', 'B-2 100 mg', 'Nature''s Bounty', '1 Tablet', 'Tablet', 'Take 1 tablet daily', 'Vegetable cellulose', 1);
  ''');
  // Lược đồ gọn (đặc tả dsld-slim): loại và nhóm giá trị hằng ngày lưu mã số.
  db.execute('CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);');
  db.execute('CREATE TABLE dv_groups (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);');
  db.execute('CREATE TABLE servings (id INTEGER PRIMARY KEY, name TEXT NOT NULL);');
  db.execute("INSERT INTO categories VALUES (1, 'vitamin'), (2, 'mineral');");
  db.execute("INSERT INTO dv_groups VALUES (1, 'Adults'), (2, '');");
  db.execute("INSERT INTO servings VALUES (1, '3 Tablet(s)'), (2, '1 Softgel(s)'), (3, '2 Softgel(s)');");
  db.execute('''
    CREATE TABLE facts (
      id INTEGER PRIMARY KEY,
      dsld_id INTEGER NOT NULL,
      ingredient TEXT NOT NULL,
      category_id INTEGER NOT NULL REFERENCES categories(id),
      amount TEXT NOT NULL,
      unit TEXT NOT NULL,
      dv_group_id INTEGER NOT NULL REFERENCES dv_groups(id),
      form TEXT NOT NULL DEFAULT '',
      level INTEGER DEFAULT 0,
      serving_id INTEGER
    );
  ''');
  db.execute('''
    INSERT INTO facts (dsld_id, ingredient, category_id, amount, unit, dv_group_id, form, level, serving_id) VALUES
      (268234, 'Vitamin D', 1, '125', 'mcg', 1, 'Cholecalciferol', 0, 2),
      (268234, 'Vitamin D', 1, '250', 'mcg', 1, 'Cholecalciferol', NULL, 3),
      (268234, 'Zinc', 2, '10', 'mg', 2, '', 1, 2),
      (268234, 'Zinc', 2, '20', 'mg', 2, '', NULL, 3),
      (100001, 'Riboflavin', 1, '100', 'mg', 1, '', 0, NULL),
      (100001, 'Calcium', 2, '', '', 1, '', 0, NULL),
      (100001, 'Iron', 2, '', '', 1, '', 0, NULL);
  ''');
  if (percents) {
    db.execute('CREATE TABLE fact_percents (fact_id INTEGER PRIMARY KEY, percent TEXT NOT NULL);');
    db.execute("INSERT INTO fact_percents VALUES (6, '<2');");
  }
  db.execute('CREATE INDEX idx_products_barcode ON products(barcode);');
  db.execute('CREATE INDEX idx_facts_dsld_id ON facts(dsld_id);');
  db.execute(
    "CREATE VIRTUAL TABLE products_fts USING fts5(product_name, brand_name, content='products', content_rowid='dsld_id');",
  );
  db.execute("INSERT INTO products_fts(products_fts) VALUES('rebuild');");
  db.close();
  return dbPath;
}

void main() {
  test('SqliteDsldLibraryRepository verifies sha256, barcode variants, FTS5 and getDetail', () async {
    final tmp = await Directory.systemTemp.createTemp('dsld_lib_test_');
    addTearDown(() => tmp.delete(recursive: true));

    final dbPath = await _createSampleDb(tmp.path);
    final sha = await computeDsldFileSha256(dbPath);

    await expectLater(
      () => SqliteDsldLibraryRepository.openVerifiedPath(path: dbPath, expectedSha256: '0' * 64),
      throwsA(isA<DsldLibraryIntegrityException>()),
    );

    final repo = await SqliteDsldLibraryRepository.openVerifiedPath(path: dbPath, expectedSha256: sha);
    addTearDown(repo.close);

    expect(repo.meta.productCount, 2);
    expect(repo.meta.factCount, 2);

    // 12-digit UPC-A and 13-digit EAN-13 with leading 0 both match.
    final by12 = await repo.findByBarcode('0 23249 01234 4');
    expect(by12, hasLength(1));
    expect(by12.first.productName, 'Vitamin D3 + K2');
    expect(by12.first.otherIngredients, 'Coconut oil, tapioca starch');
    // Loại và nhóm giá trị hằng ngày đọc ra đúng chữ từ bảng mã, theo thứ tự dòng trên nhãn.
    expect(
      [
        for (final f in by12.first.facts)
          if (!f.sameRow) (f.ingredient, f.category, f.dvGroup, f.form),
      ],
      [('Vitamin D', 'vitamin', 'Adults', 'Cholecalciferol'), ('Zinc', 'mineral', '', '')],
    );
    // Cấp của hàng, khẩu phần của từng cột; lượng khác của cùng hàng mang cấp của hàng đó.
    expect(
      [for (final f in by12.first.facts) (f.amount, f.level, f.sameRow, f.serving)],
      [
        ('125', 0, false, '1 Softgel(s)'),
        ('250', 0, true, '2 Softgel(s)'),
        ('10', 1, false, '1 Softgel(s)'),
        ('20', 1, true, '2 Softgel(s)'),
      ],
    );
    expect(by12.first.amountServing, isEmpty);

    final by13 = await repo.findByBarcode('0023249012344');
    expect(by13, hasLength(1));
    expect(by13.first.dsldId, 268234);

    // 13-digit in DB matched by 12-digit scan without leading 0.
    final by12For13 = await repo.findByBarcode('074312706400');
    expect(by12For13, hasLength(1));
    expect(by12For13.first.dsldId, 100001);

    // FTS5 search by brand & product name, safe with special chars.
    final fts = await repo.searchByName('Sports Research "D3"*');
    expect(fts, hasLength(1));
    expect(fts.first.dsldId, 268234);

    final detail = await repo.getDetail(100001);
    expect(detail, isNotNull);
    expect(detail!.facts.first.amount, '100');
    expect(detail.facts.first.form, isEmpty);
    // Dòng nhãn không ghi lượng: % in trên nhãn, chỉ khi có.
    expect(
      [for (final f in detail.facts) (f.ingredient, f.amount, f.percent)],
      [('Riboflavin', '100', ''), ('Calcium', '', '<2'), ('Iron', '', '')],
    );
    // Nhãn ghi uống 1-3 viên: lượng của bảng tính theo 3 viên.
    expect((detail.servingSize, detail.amountServing), ('1 Tablet', '3 Tablet(s)'));
    expect((detail.facts.first.level, detail.facts.first.sameRow, detail.facts.first.serving), (0, false, ''));
  });

  test('thư viện chưa có bảng fact_percents vẫn đọc được, không có %', () async {
    final tmp = await Directory.systemTemp.createTemp('dsld_lib_test_');
    addTearDown(() => tmp.delete(recursive: true));
    final dbPath = await _createSampleDb(tmp.path, percents: false);
    final repo = await SqliteDsldLibraryRepository.openVerifiedPath(
      path: dbPath,
      expectedSha256: await computeDsldFileSha256(dbPath),
    );
    addTearDown(repo.close);
    final detail = await repo.getDetail(100001);
    expect([for (final f in detail!.facts) f.percent], ['', '', '']);
  });

  test('FakeDsldLibraryRepository supports barcode variants and search', () async {
    final repo = FakeDsldLibraryRepository(
      products: const [
        DsldProductDetail(
          dsldId: 1,
          barcode: '023249012344',
          productName: 'Vitamin D3 + K2',
          brandName: 'Sports Research',
          servingSize: '1 Softgel',
          supplementForm: 'Softgel',
          suggestedUse: '1 daily',
          otherIngredients: 'Coconut oil',
          facts: [
            DsldFact(ingredient: 'Vitamin D', category: 'vitamin', amount: '125', unit: 'mcg', dvGroup: 'Adults'),
          ],
        ),
      ],
    );

    expect(await repo.findByBarcode('0023249012344'), hasLength(1));
    expect(await repo.searchByName('sports d3'), hasLength(1));
    expect(await repo.getDetail(1), isNotNull);
  });

  group('gợi ý tên hãng (đặc tả brand-suggest)', () {
    final index = DsldBrandIndex([
      'Sports Research',
      'SportsResearch',
      'Sport Formula 99',
      'Research Labs',
      'Vitamin Research Products',
      'NOW',
      'Now',
      'NOW Foods',
      'MET-Rx',
      'Met-RX',
      'Nature’s Truth',
      "Nature's Bounty",
      'Global Healing',
      '',
      '  ',
    ]);

    List<String> brands(String q, {int limit = 6}) => [for (final m in index.search(q, limit: limit)) m.brand];

    test('bỏ dấu giữ nguyên độ dài; nháy cong thành nháy thẳng', () {
      expect(foldBrandText('Spórts ĐẠI'), 'sports dai');
      expect(foldBrandText('Nature’s'), "nature's");
      expect(foldBrandText('Spórts ĐẠI').length, 'Spórts ĐẠI'.length);
      expect(foldBrandQuery('  SPORTS   research  '), 'sports research');
      // Dấu rời (NFD): "o" + dấu sắc U+0301.
      expect(foldBrandQuery('spórts'), 'sports');
    });

    test('không phân biệt hoa thường, dấu: đầu tên trước, rồi đầu một từ; mỗi nhóm theo bảng chữ cái', () {
      for (final q in ['sports', 'SPORTS', 'spórts']) {
        expect(brands(q), ['Sports Research', 'SportsResearch'], reason: q);
      }
      expect(brands('sport'), ['Sport Formula 99', 'Sports Research', 'SportsResearch']);
      expect(brands('research'), ['Research Labs', 'Sports Research', 'Vitamin Research Products']);
      expect(brands('sports res'), ['Sports Research']);
      // Đầu từ sau dấu gạch: "rx" khớp "MET-Rx"; giữa từ thì không ("ealing" không ra "Global Healing").
      expect(brands('rx'), ['MET-Rx']);
      expect(brands('ealing'), isEmpty);
    });

    test('tên chỉ khác chữ hoa/thường giữ một; tên khác chữ giữ cả hai; bỏ tên rỗng', () {
      expect(brands('now'), ['NOW', 'NOW Foods']);
      expect(brands('met'), ['MET-Rx']);
      expect(brands('nature'), ["Nature's Bounty", 'Nature’s Truth']);
      expect(brands("nature's t"), ['Nature’s Truth'], reason: 'gõ nháy thẳng vẫn ra tên có nháy cong');
      expect(index.length, 11);
    });

    test('vị trí phần khớp, trùng hẳn, giới hạn số dòng, dưới 2 ký tự', () {
      final word = index.search('research').firstWhere((m) => m.brand == 'Sports Research');
      expect((word.matchStart, word.matchLength, word.exact), (7, 8, false));
      expect(word.brand.substring(word.matchStart, word.matchStart + word.matchLength), 'Research');
      final exact = index.search('now').first;
      expect((exact.brand, exact.matchStart, exact.exact), ('NOW', 0, true));
      expect(index.search('now foods').single.exact, isTrue);
      expect(brands('r', limit: 6), isEmpty);
      expect(brands('  '), isEmpty);
      expect(brands('research', limit: 2), ['Research Labs', 'Sports Research']);
      expect(brands('khong co hang nay'), isEmpty);
    });

    test('SqliteDsldLibraryRepository.searchBrands đọc cột brand_name', () async {
      final tmp = await Directory.systemTemp.createTemp('dsld_brand_test_');
      addTearDown(() => tmp.delete(recursive: true));
      final dbPath = await _createSampleDb(tmp.path);
      final repo = await SqliteDsldLibraryRepository.openVerifiedPath(
        path: dbPath,
        expectedSha256: await computeDsldFileSha256(dbPath),
      );
      addTearDown(repo.close);
      expect([for (final m in await repo.searchBrands('SPORTS')) m.brand], ['Sports Research']);
      expect([for (final m in await repo.searchBrands('nature’s')) m.brand], ["Nature's Bounty"]);
      expect(await repo.searchBrands('s'), isEmpty);
      expect(await repo.searchBrands('sports', limit: 0), isEmpty);
    });

    test('FakeDsldLibraryRepository.searchBrands lấy hãng từ sản phẩm giả', () async {
      final repo = FakeDsldLibraryRepository(
        products: const [
          DsldProductDetail(
            dsldId: 1,
            barcode: '1',
            productName: 'Creatine',
            brandName: 'Sports Research',
            servingSize: '1 Scoop',
            supplementForm: 'Powder',
            suggestedUse: '',
            otherIngredients: '',
            facts: [],
          ),
        ],
      );
      expect([for (final m in await repo.searchBrands('research')) m.brand], ['Sports Research']);
    });
  });
}
