/// Món tự tạo theo nhãn (ADR 0015, PR 5a-3b). Cache theo chuỗi tìm.
library;

import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'table_cache.dart';

Future<List<CustomFood>> _search(JournalRepository journal, String query) => journal.searchCustomFoods(query);

abstract interface class CustomFoodRepository {
  static const reads = {JournalTables.customFoods, JournalTables.customFoodLines};

  /// Nghe kết quả tìm [query] (chuỗi rỗng: mọi món chưa lưu trữ, mới nhất trước).
  CacheHandle<List<CustomFood>> watchSearch(String query, VoidCallback onChange);

  Future<List<CustomFood>> search(String query);

  Future<void> dispose();
}

class CachedCustomFoodRepository implements CustomFoodRepository {
  CachedCustomFoodRepository(JournalDbService db)
    : _cache = TableCache(db: db, reads: CustomFoodRepository.reads, load: _search, empty: const []);

  final TableCache<String, List<CustomFood>> _cache;

  @override
  CacheHandle<List<CustomFood>> watchSearch(String query, VoidCallback onChange) => _cache.listen(query, onChange);

  @override
  Future<List<CustomFood>> search(String query) => _cache.read(query);

  @override
  Future<void> dispose() => _cache.dispose();
}
