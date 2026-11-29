/// Sản phẩm bổ sung, thành phần, kho (ADR 0015, PR 5a-3b).
///
/// Tóm tắt sản phẩm còn đọc lịch đang chạy và mức dùng 14 ngày, nên nghe cả bảng lịch và lần uống.
library;

import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'table_cache.dart';

/// Danh sách sản phẩm (kèm kho, lịch, mức dùng) và thành phần theo sản phẩm.
typedef SupplementCatalog = ({List<ProductSummary> products, Map<int, List<ProductIngredient>> ingredients});

const SupplementCatalog emptySupplementCatalog = (products: [], ingredients: {});

/// [includeArchived]: gồm cả sản phẩm đã lưu trữ.
Future<SupplementCatalog> loadSupplementCatalog(JournalRepository journal, bool includeArchived) async {
  final (products, all) = await (
    journal.listProducts(includeArchived: includeArchived),
    journal.allProductIngredients(),
  ).wait;
  return (products: products, ingredients: {for (final p in products) p.product.id: all[p.product.id] ?? const []});
}

abstract interface class SupplementRepository {
  static const reads = {
    JournalTables.products,
    JournalTables.ingredients,
    JournalTables.boxes,
    JournalTables.schedules,
    JournalTables.doseEntries,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
  };

  CacheHandle<SupplementCatalog> watchCatalog(VoidCallback onChange, {bool includeArchived = false});

  Future<SupplementCatalog> readCatalog({bool includeArchived = false});

  Future<void> dispose();
}

class CachedSupplementRepository implements SupplementRepository {
  CachedSupplementRepository(JournalDbService db)
    : _cache = TableCache(
        db: db,
        reads: SupplementRepository.reads,
        load: loadSupplementCatalog,
        empty: emptySupplementCatalog,
      );

  final TableCache<bool, SupplementCatalog> _cache;

  @override
  CacheHandle<SupplementCatalog> watchCatalog(VoidCallback onChange, {bool includeArchived = false}) =>
      _cache.listen(includeArchived, onChange);

  @override
  Future<SupplementCatalog> readCatalog({bool includeArchived = false}) => _cache.read(includeArchived);

  @override
  Future<void> dispose() => _cache.dispose();
}
