/// Đọc thư viện NIH DSLD từ tệp SQLite chỉ đọc có FTS5 và kiểm toàn vẹn SHA-256.
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import 'brand_search.dart';
import 'fake_repository.dart';
import 'models.dart';
import 'repository.dart';

/// Tính SHA-256 hex chữ thường của một tệp trên ổ đĩa.
Future<String> computeDsldFileSha256(String path) async {
  final f = File(path);
  if (!await f.exists()) {
    throw DsldLibraryIntegrityException('Không tìm thấy tệp thư viện nhãn tại $path');
  }
  final digest = await sha256.bind(f.openRead()).first;
  return digest.toString();
}

/// Xây truy vấn MATCH an toàn cho FTS5 từ chuỗi tìm kiếm.
String? buildSafeDsldFts5Query(String raw) {
  final cleaned = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').trim();
  if (cleaned.isEmpty) return null;
  final tokens = [
    for (final t in cleaned.split(RegExp(r'\s+')))
      if (t.isNotEmpty) '"$t"*',
  ];
  if (tokens.isEmpty) return null;
  return tokens.join(' ');
}

class SqliteDsldLibraryRepository implements DsldLibraryRepository {
  final Database _db;
  @override
  final DsldLibraryMeta meta;

  /// Chữ của loại thành phần và nhóm giá trị hằng ngày theo mã (lược đồ gọn, đặc tả dsld-slim): vài chục dòng, đọc một
  /// lần khi mở.
  final Map<int, String> _categories;
  final Map<int, String> _dvGroups;

  SqliteDsldLibraryRepository._(this._db, this.meta)
    : _categories = _names(_db, 'categories'),
      _dvGroups = _names(_db, 'dv_groups'),
      _netColumns = _db.select("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'net_units'").isEmpty
          ? 'NULL AS net_qty, NULL AS net_unit'
          : 'net_qty, (SELECT name FROM net_units WHERE id = net_unit_id) AS net_unit',
      _percentColumn = _db.select("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'fact_percents'").isEmpty
          ? 'NULL AS percent'
          : '(SELECT percent FROM fact_percents WHERE fact_id = facts.id) AS percent';

  /// Số lượng tịnh và chữ đơn vị (bảng `net_units`, đặc tả ux-thao-tac-2026-12-18, mục 6); thư viện chưa có bảng này
  /// (bản cũ, bản dựng trong test) thì trả null.
  final String _netColumns;

  /// % của dòng nhãn không ghi lượng (bảng `fact_percents`, đặc tả dong-nhan-khong-ghi-luong); thư viện chưa có bảng này
  /// thì trả null.
  final String _percentColumn;

  static const _detailColumns =
      'dsld_id, barcode, product_name, brand_name, serving_size, supplement_form, suggested_use, other_ingredients, '
      '(SELECT name FROM servings WHERE id = amount_serving_id) AS amount_serving';

  static Map<int, String> _names(Database db, String table) => {
    for (final r in db.select('SELECT id, name FROM $table')) r['id'] as int: r['name'] as String,
  };

  /// Mở trực tiếp đường dẫn tệp sau khi xác minh SHA-256. [alreadyVerified]: bên gọi đã kiểm SHA-256 của tệp này (kho
  /// tệp ghi dấu sau lần kiểm đầu), không băm lại.
  static Future<SqliteDsldLibraryRepository> openVerifiedPath({
    required String path,
    required String expectedSha256,
    bool alreadyVerified = false,
  }) async {
    final actual = alreadyVerified ? expectedSha256 : await computeDsldFileSha256(path);
    if (actual.toLowerCase() != expectedSha256.toLowerCase()) {
      throw DsldLibraryIntegrityException('Sai SHA-256 thư viện nhãn (kỳ vọng $expectedSha256, thực tế $actual)');
    }
    late final Database db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
      final rows = db.select('SELECT * FROM meta LIMIT 1');
      if (rows.isEmpty) {
        throw const DsldLibraryIntegrityException('Thiếu bảng meta trong thư viện nhãn');
      }
      final m = rows.first;
      final meta = DsldLibraryMeta(
        libraryVersion: m['library_version'] as String,
        dsldRelease: m['dsld_release'] as String,
        builtAt: m['built_at'] as String,
        productCount: m['product_count'] as int,
        factCount: m['fact_count'] as int,
        sha256: actual,
      );
      return SqliteDsldLibraryRepository._(db, meta);
    } on DsldLibraryIntegrityException {
      rethrow;
    } on Object catch (e) {
      throw DsldLibraryIntegrityException('Không mở được thư viện nhãn: $e');
    }
  }

  @override
  Future<List<DsldProductDetail>> findByBarcode(String barcode) async {
    final variants = FakeDsldLibraryRepository.barcodeVariants(barcode).toList();
    if (variants.isEmpty) return const [];
    final placeholders = List.filled(variants.length, '?').join(',');
    final rows = _db.select('''
      SELECT $_detailColumns, $_netColumns
      FROM products
      WHERE barcode IN ($placeholders)
      ORDER BY dsld_id DESC
      ''', variants);
    return [for (final r in rows) _detailFromRow(r)];
  }

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) async {
    if (limit <= 0 || query.trim().length < 2) return const [];
    final matchQuery = buildSafeDsldFts5Query(query);
    if (matchQuery == null) return const [];
    final rows = _db.select(
      '''
      SELECT p.dsld_id, p.barcode, p.product_name, p.brand_name,
             p.serving_size, p.supplement_form
      FROM products_fts
      JOIN products p ON p.dsld_id = products_fts.rowid
      WHERE products_fts MATCH ?
      ORDER BY bm25(products_fts), p.dsld_id DESC
      LIMIT ?
      ''',
      [matchQuery, limit],
    );
    return [
      for (final r in rows)
        DsldProductSummary(
          dsldId: r['dsld_id'] as int,
          barcode: r['barcode'] as String,
          productName: r['product_name'] as String,
          brandName: r['brand_name'] as String,
          servingSize: r['serving_size'] as String,
          supplementForm: r['supplement_form'] as String,
        ),
    ];
  }

  /// Danh sách hãng, đọc một lần ở lần tìm đầu (khoảng 3.500 tên) rồi lọc trong bộ nhớ: so khớp bỏ dấu và khớp đầu từ
  /// mà `LIKE` của SQLite không làm được, mỗi lần gõ không phải quét bảng sản phẩm.
  DsldBrandIndex? _brandIndex;

  DsldBrandIndex _brands() => _brandIndex ??= DsldBrandIndex([
    for (final r in _db.select("SELECT DISTINCT brand_name FROM products WHERE brand_name <> ''"))
      r['brand_name'] as String,
  ]);

  @override
  Future<void> preloadBrands() async {
    _brands();
  }

  @override
  Future<List<DsldBrandMatch>> searchBrands(String query, {int limit = 6}) async {
    if (limit <= 0 || foldBrandQuery(query).length < 2) return const [];
    return _brands().search(query, limit: limit);
  }

  @override
  Future<DsldProductDetail?> getDetail(int dsldId) async {
    final rows = _db.select(
      '''
      SELECT $_detailColumns, $_netColumns
      FROM products
      WHERE dsld_id = ?
      LIMIT 1
      ''',
      [dsldId],
    );
    if (rows.isEmpty) return null;
    return _detailFromRow(rows.first);
  }

  DsldProductDetail _detailFromRow(Row r) {
    final dsldId = r['dsld_id'] as int;
    final factRows = _db.select(
      '''
      SELECT ingredient, category_id, amount, unit, dv_group_id, form, level,
             (SELECT name FROM servings WHERE id = serving_id) AS serving, $_percentColumn
      FROM facts
      WHERE dsld_id = ?
      ORDER BY id ASC
      ''',
      [dsldId],
    );
    final facts = <DsldFact>[];
    for (final f in factRows) {
      // Cấp để trống: lượng khác của cùng hàng với dòng đứng trước.
      final level = f['level'] as int?;
      facts.add(
        DsldFact(
          ingredient: f['ingredient'] as String,
          category: _categories[f['category_id'] as int] ?? '',
          amount: f['amount'] as String,
          unit: f['unit'] as String,
          dvGroup: _dvGroups[f['dv_group_id'] as int] ?? '',
          form: f['form'] as String,
          level: level ?? facts.lastOrNull?.level ?? 0,
          sameRow: level == null,
          serving: f['serving'] as String? ?? '',
          percent: f['percent'] as String? ?? '',
        ),
      );
    }
    return DsldProductDetail(
      dsldId: dsldId,
      barcode: r['barcode'] as String,
      productName: r['product_name'] as String,
      brandName: r['brand_name'] as String,
      servingSize: r['serving_size'] as String,
      supplementForm: r['supplement_form'] as String,
      suggestedUse: r['suggested_use'] as String,
      otherIngredients: r['other_ingredients'] as String,
      netQuantity: (r['net_qty'] as num?)?.toDouble(),
      netUnit: r['net_unit'] as String?,
      amountServing: r['amount_serving'] as String? ?? '',
      facts: facts,
    );
  }

  @override
  void close() => _db.close();
}
