/// Sản phẩm bổ sung, thành phần, kho (ADR 0015, PR 5a-3b); thêm, sửa sản phẩm, thành phần, hộp (PR 6.7a).
///
/// Tóm tắt sản phẩm còn đọc lịch đang chạy và mức dùng 14 ngày, nên nghe cả bảng lịch và lần uống.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/fold_text.dart';
import '../../domain/models/journal_entry_ref.dart';
import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

/// Danh sách sản phẩm (kèm kho, lịch, mức dùng) và thành phần theo sản phẩm.
typedef SupplementCatalog = ({List<ProductSummary> products, Map<int, List<ProductIngredient>> ingredients});

const SupplementCatalog emptySupplementCatalog = (products: [], ingredients: {});

/// [includeArchived]: gồm cả sản phẩm đã lưu trữ.
Future<SupplementCatalog> loadSupplementCatalog(SupplementJournal journal, bool includeArchived) async {
  final (products, all) = await (
    journal.listProducts(includeArchived: includeArchived),
    journal.allProductIngredients(),
  ).wait;
  return (products: products, ingredients: {for (final p in products) p.product.id: all[p.product.id] ?? const []});
}

/// Sản phẩm đã lưu trữ, xếp theo tên (không phân biệt dấu, hoa thường).
Future<List<ArchivedProduct>> loadArchivedProducts(SupplementJournal journal, void _) async {
  final keyed = [for (final a in await journal.archivedProducts()) (key: foldVietnamese(a.product.name), product: a)];
  keyed.sort((a, b) => a.key.compareTo(b.key));
  return [for (final k in keyed) k.product];
}

/// Chi tiết sản phẩm [id] (thành phần, hộp); null khi không còn sản phẩm đó.
Future<ProductDetail?> loadProductDetail(SupplementJournal journal, int id) async {
  try {
    return await journal.productDetail(id);
  } on StateError {
    // Không có sản phẩm này (đã xóa hẳn). Lỗi đọc khác ném tiếp để màn hiện lỗi kèm "Thử lại".
    return null;
  }
}

abstract interface class SupplementRepository {
  /// Bảng mà chi tiết sản phẩm đọc.
  static const detailReads = {JournalTables.products, JournalTables.ingredients, JournalTables.boxes};

  /// Bảng mà danh sách sản phẩm đã lưu trữ đọc.
  static const archivedReads = {JournalTables.products, JournalTables.boxes, JournalTables.doseEntries};

  static const reads = {
    JournalTables.products,
    JournalTables.ingredients,
    JournalTables.boxes,
    JournalTables.schedules,
    JournalTables.doseEntries,
    JournalTables.doseOccurrences,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
    // Bật, tắt kho dùng chung đổi dự báo ngày hết (lịch người nhà có tính hay không).
    JournalTables.settings,
    JournalTables.scheduleSets,
  };

  CacheHandle<SupplementCatalog> watchCatalog(VoidCallback onChange, {bool includeArchived = false});

  Future<SupplementCatalog> readCatalog({bool includeArchived = false});

  /// Nghe chi tiết sản phẩm [id].
  CacheHandle<ProductDetail?> watchProduct(int id, VoidCallback onChange);

  /// Nghe các sản phẩm đã lưu trữ, kèm số còn lại và lần đã uống, xếp theo tên (đặc tả archived-products).
  CacheHandle<List<ArchivedProduct>> watchArchived(VoidCallback onChange);

  /// Sản phẩm đã lưu có mã vạch [barcode] (đọc một lần): đang dùng trước, không có thì sản phẩm đã lưu trữ
  /// (`Product.archived`); null khi chưa có.
  Future<Result<Product?>> productByBarcode(String barcode);

  /// Sản phẩm đã có hộp, lịch hoặc lần uống (đặc tả product-serving-edit).
  Future<Result<bool>> productInUse(int productId);

  /// Thêm sản phẩm với thành phần và hộp đang mở (nếu có); trả mã sản phẩm. [usualUnits]: mỗi lần uống mấy đơn vị, null là
  /// theo nhãn (đặc tả so-vien-thuc-uong).
  Future<Result<int>> addProduct({
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    double? usualUnits,
    String? barcode,
    required List<IngredientDraft> ingredients,
    double? initialBoxRemaining,
    String? initialBoxExpiryMonth,
  });

  /// Sửa sản phẩm. Có [ingredients] thì thay toàn bộ thành phần trong cùng giao dịch (đặc tả dung-nhu-nhan, mục 3); null là
  /// giữ nguyên thành phần.
  Future<Result<void>> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    double? usualUnits,
    String? barcode,
    List<IngredientDraft>? ingredients,
  });

  /// Giữ số đơn vị trên nhãn đang lưu dù khác thư viện nhãn: không nhắc lại.
  Future<Result<void>> confirmServing(int id);

  /// Cách đọc tên khi đọc to lời nhắc (đặc tả doc-to-nhac-uong): [lang] null là tự nhận tiếng, [name] null là đọc tên
  /// sản phẩm.
  Future<Result<void>> setSpeech(int id, {required NameLanguage? lang, required String? name});

  /// Ẩn sản phẩm khỏi danh sách và kết thúc lịch của nó từ hôm nay (lịch sử đã uống giữ nguyên).
  Future<Result<void>> archiveProduct(int id);

  /// "Dùng lại": đưa sản phẩm đã lưu trữ về danh sách; lịch đã kết thúc lúc lưu trữ không chạy lại.
  Future<Result<void>> unarchiveProduct(int id);

  /// Số lần uống đã ghi và số lịch đang chạy (cả của người nhà), để hỏi trước khi xóa hẳn.
  Future<Result<ProductDeleteSummary>> productDeleteSummary(int productId);

  /// Xóa hẳn sản phẩm (đặc tả product-delete): thành phần, hộp, lịch; lần uống đã ghi được giữ, mang tên sản phẩm. Không
  /// hoàn tác.
  Future<Result<void>> deleteProduct(int id);

  /// [expiryMonth]: `YYYY-MM`.
  Future<Result<void>> addBox(int productId, {required double remaining, String? expiryMonth});

  Future<Result<void>> updateBox(int boxId, {required double remaining, String? expiryMonth});

  /// Xóa ngay một hộp và các dòng trừ kho của nó; kết quả là mục để Hoàn tác, null khi hộp không còn.
  Future<Result<Undoable?>> deleteBox(int boxId);

  Future<void> dispose();
}

class CachedSupplementRepository implements SupplementRepository {
  CachedSupplementRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(
        db: db,
        reads: SupplementRepository.reads,
        load: loadSupplementCatalog,
        empty: emptySupplementCatalog,
      ),
      _details = TableCache(db: db, reads: SupplementRepository.detailReads, load: loadProductDetail, empty: null),
      _archived = TableCache(
        db: db,
        reads: SupplementRepository.archivedReads,
        load: loadArchivedProducts,
        empty: const [],
      );

  final JournalDbService _db;
  final TableCache<bool, SupplementCatalog> _cache;
  final TableCache<int, ProductDetail?> _details;
  final TableCache<void, List<ArchivedProduct>> _archived;

  @override
  CacheHandle<SupplementCatalog> watchCatalog(VoidCallback onChange, {bool includeArchived = false}) =>
      _cache.listen(includeArchived, onChange);

  @override
  Future<SupplementCatalog> readCatalog({bool includeArchived = false}) => _cache.read(includeArchived);

  @override
  CacheHandle<ProductDetail?> watchProduct(int id, VoidCallback onChange) => _details.listen(id, onChange);

  @override
  CacheHandle<List<ArchivedProduct>> watchArchived(VoidCallback onChange) => _archived.listen(null, onChange);

  @override
  Future<Result<Product?>> productByBarcode(String barcode) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(null);
    try {
      return Result.ok(await j.productByBarcode(barcode));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<bool>> productInUse(int productId) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(false);
    try {
      return Result.ok(await j.productInUse(productId));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<int>> addProduct({
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    double? usualUnits,
    String? barcode,
    required List<IngredientDraft> ingredients,
    double? initialBoxRemaining,
    String? initialBoxExpiryMonth,
  }) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      final id = await j.addProduct(name, countUnit, unitsPerServing, barcode: barcode, usualUnits: usualUnits);
      await j.saveProductIngredients(id, ingredients);
      if (initialBoxRemaining != null && initialBoxRemaining >= 0) {
        await j.addBox(id, initialBoxRemaining, expiryMonth: initialBoxExpiryMonth);
      }
      return id;
    }),
  );

  @override
  Future<Result<void>> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    double? usualUnits,
    String? barcode,
    List<IngredientDraft>? ingredients,
  }) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      await j.updateProduct(
        id,
        name: name,
        countUnit: countUnit,
        unitsPerServing: unitsPerServing,
        barcode: barcode,
        usualUnits: usualUnits,
      );
      if (ingredients != null) await j.saveProductIngredients(id, ingredients);
    }),
  );

  @override
  Future<Result<void>> confirmServing(int id) => writeJournal(_db, (j) => j.confirmProductServing(id));

  @override
  Future<Result<void>> setSpeech(int id, {required NameLanguage? lang, required String? name}) =>
      writeJournal(_db, (j) => j.setProductSpeech(id, lang: lang, name: name));

  @override
  Future<Result<void>> archiveProduct(int id) => writeJournal(_db, (j) => j.archiveProduct(id));

  @override
  Future<Result<void>> unarchiveProduct(int id) => writeJournal(_db, (j) => j.unarchiveProduct(id));

  @override
  Future<Result<ProductDeleteSummary>> productDeleteSummary(int productId) async {
    final j = _db.journal;
    if (j == null) return const Result.error(StorageException('CSDL chưa mở'));
    try {
      return Result.ok(await j.productDeleteSummary(productId));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<void>> deleteProduct(int id) => writeJournal(_db, (j) => j.deleteProduct(id));

  @override
  Future<Result<void>> addBox(int productId, {required double remaining, String? expiryMonth}) =>
      writeJournal(_db, (j) => j.addBox(productId, remaining, expiryMonth: expiryMonth));

  @override
  Future<Result<void>> updateBox(int boxId, {required double remaining, String? expiryMonth}) =>
      writeJournal(_db, (j) => j.updateBox(boxId, remaining: remaining, expiryMonth: expiryMonth));

  @override
  Future<Result<Undoable?>> deleteBox(int boxId) => writeJournal(_db, (j) async {
    final deleted = await j.deleteBox(boxId);
    return deleted == null ? null : _UndoDeleteBox(_db, j, deleted);
  });

  @override
  Future<void> dispose() async {
    await _cache.dispose();
    await _details.dispose();
    await _archived.dispose();
  }
}

/// Hoàn tác xóa hộp, chỉ trên đúng kết nối đã xóa: khôi phục hay xóa toàn bộ dữ liệu thay kết nối thì thôi.
class _UndoDeleteBox implements Undoable {
  _UndoDeleteBox(this._db, this._journal, this._deleted);

  final JournalDbService _db;
  final JournalRepository _journal;
  final DeletedBox _deleted;

  @override
  Future<Result<void>> undo() async {
    if (!identical(_db.journal, _journal)) return const Result.error(StorageException('Dữ liệu đã được thay.'));
    return writeJournal(_db, (j) => j.restoreBox(_deleted));
  }
}
