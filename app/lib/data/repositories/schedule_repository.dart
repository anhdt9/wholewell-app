/// Lịch uống và trạng thái từng lần theo lịch của một ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày: ngày đang xem (ViewModel nghe), hôm nay và hôm qua thật (`AppCoordinator` nghe cho nhắc giờ).
library;

import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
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

  Future<void> dispose();
}

class CachedScheduleRepository implements ScheduleRepository {
  CachedScheduleRepository(JournalDbService db)
    : _cache = TableCache(db: db, reads: ScheduleRepository.reads, load: loadScheduleDay, empty: emptyScheduleDay);

  final TableCache<String, ScheduleDay> _cache;

  @override
  CacheHandle<ScheduleDay> watchDay(String day, VoidCallback onChange) => _cache.listen(day, onChange);

  @override
  Future<ScheduleDay> readDay(String day) => _cache.read(day);

  @override
  Future<void> dispose() => _cache.dispose();
}
