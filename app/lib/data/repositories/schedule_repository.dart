/// Lịch uống và trạng thái từng lần theo lịch của một ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày: ngày đang xem (ViewModel nghe), hôm nay và hôm qua thật (`AppCoordinator` nghe cho nhắc giờ).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

/// Lịch có hiệu lực trong ngày và trạng thái các lần theo lịch của ngày đó.
typedef ScheduleDay = ({List<Schedule> schedules, List<Occurrence> occurrences});

const ScheduleDay emptyScheduleDay = (schedules: [], occurrences: []);

Future<ScheduleDay> loadScheduleDay(JournalRepository journal, String day) async {
  final (schedules, occurrences) = await (journal.schedulesOn(day), journal.occurrencesOn(day)).wait;
  return (schedules: schedules, occurrences: occurrences);
}

abstract interface class ScheduleRepository {
  static const reads = {JournalTables.schedules, JournalTables.doseOccurrences};

  /// Nghe lịch của [day] (`YYYY-MM-DD`).
  CacheHandle<ScheduleDay> watchDay(String day, VoidCallback onChange);

  Future<ScheduleDay> readDay(String day);

  /// Nghe mọi lịch chưa kết thúc tính tới [day], gồm lịch bắt đầu sau [day] (nhắc giờ ở phần native).
  CacheHandle<List<Schedule>> watchFrom(String day, VoidCallback onChange);

  /// Thêm lịch uống có hiệu lực từ [validFrom].
  Future<Result<void>> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom});

  /// Sửa lịch từ hôm nay (lịch cũ giữ cho các ngày trước; hôm nay đã đánh dấu thì từ ngày mai). Trả dòng mới và ngày
  /// bắt đầu áp dụng.
  Future<Result<ScheduleChange>> updateSchedule(int id, {int? timeOfDay, double? servings, required String today});

  /// Kết thúc lịch từ hôm nay (lịch sử đã uống giữ nguyên; hôm nay đã đánh dấu thì từ ngày mai). Trả ngày lịch hết
  /// hiệu lực.
  Future<Result<String>> endSchedule(int id, {required String today});

  /// Bỏ qua một lần theo lịch (lần đã uống thì không bỏ qua được).
  Future<Result<void>> skipOccurrence(OccurrenceRef occurrence);

  /// Hủy đánh dấu của một lần theo lịch.
  Future<Result<void>> clearOccurrence(OccurrenceRef occurrence);

  Future<void> dispose();
}

class CachedScheduleRepository implements ScheduleRepository {
  CachedScheduleRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(db: db, reads: ScheduleRepository.reads, load: loadScheduleDay, empty: emptyScheduleDay),
      _fromCache = TableCache(
        db: db,
        reads: const {JournalTables.schedules},
        load: (j, day) => j.schedulesFrom(day),
        empty: const [],
      );

  final JournalDbService _db;
  final TableCache<String, ScheduleDay> _cache;
  final TableCache<String, List<Schedule>> _fromCache;

  @override
  CacheHandle<ScheduleDay> watchDay(String day, VoidCallback onChange) => _cache.listen(day, onChange);

  @override
  Future<ScheduleDay> readDay(String day) => _cache.read(day);

  @override
  CacheHandle<List<Schedule>> watchFrom(String day, VoidCallback onChange) => _fromCache.listen(day, onChange);

  @override
  Future<Result<void>> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom}) =>
      writeJournal(_db, (j) => j.addSchedule(productId, timeOfDay, servings, validFrom: validFrom));

  @override
  Future<Result<ScheduleChange>> updateSchedule(int id, {int? timeOfDay, double? servings, required String today}) =>
      writeJournal(_db, (j) => j.updateSchedule(id, timeOfDay: timeOfDay, servings: servings, today: today));

  @override
  Future<Result<String>> endSchedule(int id, {required String today}) =>
      writeJournal(_db, (j) => j.endSchedule(id, today: today));

  @override
  Future<Result<void>> skipOccurrence(OccurrenceRef occurrence) =>
      writeJournal(_db, (j) => j.skipOccurrence(occurrence));

  @override
  Future<Result<void>> clearOccurrence(OccurrenceRef occurrence) =>
      writeJournal(_db, (j) => j.clearOccurrence(occurrence));

  @override
  Future<void> dispose() async {
    await _cache.dispose();
    await _fromCache.dispose();
  }
}
