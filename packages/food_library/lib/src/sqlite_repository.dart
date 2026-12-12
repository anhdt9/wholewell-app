/// Đọc thư viện món từ tệp SQLite chỉ đọc có FTS5 và kiểm toàn vẹn SHA-256.
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:health_engine/health_engine.dart';
import 'package:sqlite3/sqlite3.dart';

import 'models.dart';
import 'repository.dart';

/// Tính SHA-256 hex chữ thường của một tệp trên ổ đĩa.
Future<String> computeFileSha256(String path) async {
  final f = File(path);
  if (!await f.exists()) {
    throw FoodLibraryIntegrityException('Không tìm thấy tệp thư viện tại $path');
  }
  final digest = await sha256.bind(f.openRead()).first;
  return digest.toString();
}

/// Xây truy vấn MATCH an toàn cho FTS5 từ chuỗi tìm kiếm bất kỳ, trên các từ đã bỏ dấu.
/// [prefix]: khớp đầu từ (`"tu"*`); false thì khớp trọn từ (`"tu"`).
/// Trả null nếu chuỗi không có token chữ-số nào.
String? buildSafeFts5MatchQuery(String raw, {bool prefix = true}) {
  final ascii = normalizeSearchAscii(raw);
  if (ascii.isEmpty) return null;
  final tokens = [
    for (final t in ascii.split(' '))
      if (t.isNotEmpty) t,
  ];
  if (tokens.isEmpty) return null;
  // Bọc ngoặc kép từng token để tránh mọi ký tự cú pháp FTS5 (", *, -, (, ), :).
  final star = prefix ? '*' : '';
  return [for (final t in tokens) '"$t"$star'].join(' ');
}

/// Truy vấn MATCH khớp trọn từ, giữ dấu, cho bảng `foods_fts_vi` (đặc tả food-search-exact-word).
/// Từ là chuỗi liền các chữ cái, chữ số tiếng Việt (chữ thường, như bàn phím gửi vào). Trả null khi không có từ nào
/// mang dấu (tầng này không thêm gì so với tìm không dấu) hoặc chuỗi có dấu tổ hợp rời (NFD; Dart không có hàm chuẩn
/// hóa, nên để tầng không dấu lo).
String? buildAccentedFts5MatchQuery(String raw) {
  final tokens = <String>[];
  final current = StringBuffer();
  void flush() {
    if (current.isNotEmpty) tokens.add(current.toString());
    current.clear();
  }

  for (final rune in raw.toLowerCase().runes) {
    if (rune >= 0x0300 && rune <= 0x036F) return null;
    final ch = String.fromCharCode(rune);
    if (normalizeSearchAscii(ch).isNotEmpty) {
      current.write(ch);
    } else {
      flush();
    }
  }
  flush();
  if (!tokens.any((t) => normalizeSearchAscii(t) != t)) return null;
  return [for (final t in tokens) '"$t"'].join(' ');
}

FoodKind _kindOf(String s) => switch (s) {
  'usda_foundation' => FoodKind.usdaFoundation,
  'usda_sr' => FoodKind.usdaSr,
  'usda_fndds' => FoodKind.usdaFndds,
  'recipe' => FoodKind.recipe,
  _ => throw FoodLibraryIntegrityException('Loại món không hợp lệ: $s'),
};

IntakeSource _foodSourceOf(String s) => switch (s) {
  'food' => IntakeSource.food,
  'fortified' => IntakeSource.fortified,
  _ => throw FoodLibraryIntegrityException('Nguồn món không hợp lệ: $s'),
};

class SqliteFoodLibraryRepository implements FoodLibraryRepository {
  final Database _db;
  @override
  final FoodLibraryMeta meta;

  SqliteFoodLibraryRepository._(this._db, this.meta);

  /// Chuẩn bị tệp qua [store], kiểm SHA-256 trên tệp cục bộ rồi mở chỉ đọc.
  static Future<SqliteFoodLibraryRepository> open({
    required FoodLibraryAssetStore store,
    required String libraryVersion,
    required String expectedSha256,
  }) async {
    final path = await store.prepareDatabaseFile(libraryVersion: libraryVersion, expectedSha256: expectedSha256);
    return openVerifiedPath(path: path, expectedSha256: expectedSha256);
  }

  /// Mở trực tiếp đường dẫn tệp sau khi xác minh SHA-256 (dùng cho test và [open]). [alreadyVerified]: bên gọi đã kiểm
  /// SHA-256 của tệp này (kho tệp ghi dấu sau lần kiểm đầu), không băm lại.
  static Future<SqliteFoodLibraryRepository> openVerifiedPath({
    required String path,
    required String expectedSha256,
    bool alreadyVerified = false,
  }) async {
    final actual = alreadyVerified ? expectedSha256 : await computeFileSha256(path);
    if (actual.toLowerCase() != expectedSha256.toLowerCase()) {
      throw FoodLibraryIntegrityException('Sai SHA-256 thư viện món (kỳ vọng $expectedSha256, thực tế $actual)');
    }
    Database? db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
      final rows = db.select('SELECT * FROM meta LIMIT 1');
      if (rows.isEmpty) {
        throw const FoodLibraryIntegrityException('Thiếu bảng meta trong thư viện món');
      }
      final hasViIndex = db.select("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods_fts_vi'");
      if (hasViIndex.isEmpty) {
        throw const FoodLibraryIntegrityException('Thiếu chỉ mục tìm có dấu trong thư viện món');
      }
      final hasRecipeIngredients = db.select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'recipe_ingredients'",
      );
      if (hasRecipeIngredients.isEmpty) {
        throw const FoodLibraryIntegrityException('Thiếu bảng nguyên liệu món mẫu trong thư viện món');
      }
      final m = rows.first;
      final meta = FoodLibraryMeta(
        libraryVersion: m['library_version'] as String,
        usdaRelease: m['usda_release'] as String,
        fpedRelease: m['fped_release'] as String,
        builtAt: m['built_at'] as String,
        packVersion: m['pack_version'] as String,
        sha256: actual,
      );
      return SqliteFoodLibraryRepository._(db, meta);
    } on FoodLibraryIntegrityException {
      // Đóng tệp khi mở lỗi, không giữ khóa tệp (Windows không xóa được tệp đang mở).
      db?.close();
      rethrow;
    } on Object catch (e) {
      db?.close();
      throw FoodLibraryIntegrityException('Không mở được thư viện món: $e');
    }
  }

  /// Năng lượng /100 g của món ở bảng con `t`. Chỉ tính cho `limit` dòng đã chọn, không cho mọi món khớp (tìm một chữ
  /// cái khớp hàng nghìn món; rà soát 09/12/2026 mục 9.2: nhanh hơn 20–60%, kết quả giữ nguyên).
  static const _kcalOf = '''COALESCE((SELECT SUM(n.amount) FROM food_nutrients_per_100g n
                         WHERE n.food_id = t.id AND n.nutrient_id = 'energyKcal'), 0.0)''';

  /// Món khớp [match] trên bảng FTS5 [table], xếp món Việt soạn sẵn trước, rồi điểm bm25, rồi tên ngắn trước.
  ResultSet _searchTier(String table, String weights, String match, int limit) => _db.select(
    '''
    SELECT t.*, $_kcalOf AS kcal
    FROM (
      SELECT f.id, f.kind, f.name_vi, f.name_en, f.is_estimate, f.added_sugar_known,
             f.default_portion_id,
             p.label_vi AS portion_label, p.grams AS portion_grams,
             (f.kind = 'recipe') AS is_recipe,
             bm25($table, $weights) AS rank,
             length(f.name_vi) AS name_len
      FROM $table
      JOIN foods f ON f.rowid = $table.rowid
      LEFT JOIN food_portions p ON p.id = f.default_portion_id
      WHERE $table MATCH ?
      ORDER BY is_recipe DESC, rank, name_len
      LIMIT ?
    ) t
    ORDER BY t.is_recipe DESC, t.rank, t.name_len
    ''',
    [match, limit],
  );

  /// Tìm ba tầng (đặc tả docs/specs/food-search-exact-word.md): khớp trọn từ đúng dấu (chỉ khi gõ có dấu), khớp trọn
  /// từ không dấu, khớp đầu từ không dấu. Ghép theo thứ tự tầng, bỏ món đã có ở tầng trên, cắt ở [limit].
  @override
  Future<List<FoodSummary>> search(String query, {int limit = 30}) async {
    if (limit <= 0) return const [];
    final trimmed = query.trim();
    final List<Row> rows;
    if (trimmed.isEmpty) {
      rows = _db.select(
        '''
        SELECT t.*, $_kcalOf AS kcal
        FROM (
          SELECT f.id, f.kind, f.name_vi, f.name_en, f.is_estimate, f.added_sugar_known,
                 f.default_portion_id,
                 p.label_vi AS portion_label, p.grams AS portion_grams,
                 (f.kind = 'recipe') AS is_recipe
          FROM foods f
          LEFT JOIN food_portions p ON p.id = f.default_portion_id
          ORDER BY is_recipe DESC, f.name_vi
          LIMIT ?
        ) t
        ORDER BY t.is_recipe DESC, t.name_vi
        ''',
        [limit],
      );
    } else {
      final prefixQuery = buildSafeFts5MatchQuery(trimmed);
      if (prefixQuery == null) return const [];
      final accentedQuery = buildAccentedFts5MatchQuery(trimmed);
      final tiers = [
        if (accentedQuery != null) ('foods_fts_vi', '10.0, 5.0', accentedQuery),
        ('foods_fts', '10.0, 5.0, 8.0, 3.0', buildSafeFts5MatchQuery(trimmed, prefix: false)!),
        ('foods_fts', '10.0, 5.0, 8.0, 3.0', prefixQuery),
      ];
      final seen = <String>{};
      rows = [];
      for (final (table, weights, match) in tiers) {
        if (rows.length >= limit) break;
        for (final r in _searchTier(table, weights, match, limit)) {
          if (rows.length < limit && seen.add(r['id'] as String)) rows.add(r);
        }
      }
    }
    return [
      for (final r in rows)
        FoodSummary(
          id: r['id'] as String,
          kind: _kindOf(r['kind'] as String),
          nameVi: r['name_vi'] as String,
          nameEn: r['name_en'] as String?,
          isEstimate: (r['is_estimate'] as int) == 1,
          addedSugarKnown: (r['added_sugar_known'] as int) == 1,
          defaultPortionId: r['default_portion_id'] as String?,
          defaultPortionLabel: r['portion_label'] as String?,
          defaultPortionGrams: (r['portion_grams'] as num?)?.toDouble(),
          energyKcalPer100g: (r['kcal'] as num).toDouble(),
        ),
    ];
  }

  @override
  Future<FoodDetail?> getById(String foodRef) async {
    final rows = _db.select('SELECT * FROM foods WHERE id = ? LIMIT 1', [foodRef]);
    if (rows.isEmpty) return null;
    final r = rows.first;
    final portions = [
      for (final p in _db.select('SELECT id, label_vi, grams FROM food_portions WHERE food_id = ? ORDER BY rowid', [
        foodRef,
      ]))
        FoodPortion(id: p['id'] as String, labelVi: p['label_vi'] as String, grams: (p['grams'] as num).toDouble()),
    ];
    final nutrients = [
      for (final n in _db.select(
        'SELECT nutrient_id, source, form, amount, ul_amount, unit '
        'FROM food_nutrients_per_100g WHERE food_id = ? ORDER BY rowid',
        [foodRef],
      ))
        FoodNutrientPer100g(
          nutrientId: n['nutrient_id'] as String,
          source: _foodSourceOf(n['source'] as String),
          form: n['form'] as String?,
          amount: (n['amount'] as num).toDouble(),
          ulAmount: (n['ul_amount'] as num?)?.toDouble(),
          unit: n['unit'] as String,
        ),
    ];
    return FoodDetail(
      id: r['id'] as String,
      kind: _kindOf(r['kind'] as String),
      nameVi: r['name_vi'] as String,
      nameEn: r['name_en'] as String?,
      aliasesVi: r['aliases_vi'] as String?,
      isEstimate: (r['is_estimate'] as int) == 1,
      addedSugarKnown: (r['added_sugar_known'] as int) == 1,
      niacinFortifiedUnseparated: (r['niacin_fortified_unseparated'] as int) == 1,
      folateUnseparated: (r['folate_unseparated'] as int) == 1,
      defaultPortionId: r['default_portion_id'] as String?,
      portions: List.unmodifiable(portions),
      nutrientsPer100g: List.unmodifiable(nutrients),
    );
  }

  @override
  List<IntakeLine> computeLines(FoodDetail food, double grams, {required ReferencePack pack}) =>
      computeFoodIntakeLines(food, grams, pack: pack);

  @override
  Future<List<RecipeIngredient>> recipeIngredients(String foodRef) async => [
    for (final r in _db.select(
      'SELECT r.ingredient_id, f.name_vi, r.grams FROM recipe_ingredients r '
      'JOIN foods f ON f.id = r.ingredient_id WHERE r.food_id = ? ORDER BY r.position',
      [foodRef],
    ))
      RecipeIngredient(
        foodRef: r['ingredient_id'] as String,
        nameVi: r['name_vi'] as String,
        grams: (r['grams'] as num).toDouble(),
      ),
  ];

  @override
  Future<void> close() async => _db.close();
}
