/// Dữ liệu ghi theo ngày: món, lần uống, nước, buổi tập của một ngày và cửa sổ 7 ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày (`TableCache`): ViewModel hoặc use case đọc ngày từ `ViewedDayRepository` rồi truyền vào. Nước có
/// cache riêng chỉ đọc bảng nước (PR 7): ghi nước không đọc lại phần còn lại, nên màn không tính lại báo cáo ngày.
library;

export 'day_journal_data.dart' show DayJournalData, loadDayJournalData;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'day_journal_data.dart';
import 'journal_write.dart';
import 'table_cache.dart';

abstract interface class JournalDayRepository {
  /// Bảng mà [watchDay] đọc.
  static const reads = {
    JournalTables.foodEntries,
    JournalTables.doseEntries,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
    JournalTables.workoutEntries,
  };

  /// Bảng mà [watchWater] đọc.
  static const waterReads = {JournalTables.waterEntries};

  /// Nghe món, lần uống, buổi tập của [day] (chỉ ngày) và 7 ngày tới [day].
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange);

  /// Nghe các lần uống nước của [day] (chỉ ngày).
  CacheHandle<List<WaterRecord>> watchWater(DateTime day, VoidCallback onChange);

  /// Đọc một lần, không vào cache (vd. báo cáo của ngày khác khi dời món sang ngày đó).
  Future<DayJournalData> readDay(DateTime day);

  /// Xóa một lần uống bổ sung (kèm dòng chất và phần đã trừ kho).
  Future<Result<void>> deleteDose(int id);

  /// Xóa cả nhóm lần uống trong một giao dịch (Hoàn tác khi ghi cả khung giờ, đặc tả audit-ux-2026-12, mục A).
  Future<Result<void>> deleteDoses(List<int> ids);

  /// Xóa một buổi tập.
  Future<Result<void>> deleteWorkout(int id);

  /// Ghi một lần uống nước; trả mã của nó (để hoàn tác).
  Future<Result<int>> addWater(DateTime at, double ml);

  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml});

  Future<Result<void>> deleteWater(int id);

  /// Lượng nước của lần ghi gần nhất (đọc một lần); null khi chưa ghi lần nào.
  Future<Result<double?>> lastWaterMl();

  /// Ghi một buổi tập bắt đầu lúc [startAt].
  Future<Result<void>> addWorkout(DateTime startAt, WorkoutEntry workout);

  Future<Result<void>> updateWorkout(int id, DateTime startAt, WorkoutEntry workout);

  Future<void> dispose();
}

class CachedJournalDayRepository implements JournalDayRepository {
  CachedJournalDayRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(
        db: db,
        reads: JournalDayRepository.reads,
        load: loadDayJournalData,
        empty: DayJournalData.empty,
      ),
      _water = TableCache(
        db: db,
        reads: JournalDayRepository.waterReads,
        load: (j, day) => j.waterOn(dayKey(day)),
        empty: const [],
      );

  final JournalDbService _db;
  final TableCache<DateTime, DayJournalData> _cache;
  final TableCache<DateTime, List<WaterRecord>> _water;

  @override
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange) => _cache.listen(_dateOnly(day), onChange);

  @override
  CacheHandle<List<WaterRecord>> watchWater(DateTime day, VoidCallback onChange) =>
      _water.listen(_dateOnly(day), onChange);

  @override
  Future<DayJournalData> readDay(DateTime day) => _cache.read(_dateOnly(day));

  @override
  Future<Result<void>> deleteDose(int id) => writeJournal(_db, (j) => j.deleteDose(id));

  @override
  Future<Result<void>> deleteDoses(List<int> ids) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      for (final id in ids) {
        await j.deleteDose(id);
      }
    }),
  );

  @override
  Future<Result<void>> deleteWorkout(int id) => writeJournal(_db, (j) => j.deleteWorkout(id));

  @override
  Future<Result<int>> addWater(DateTime at, double ml) => writeJournal(_db, (j) => j.addWater(at, ml));

  @override
  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml}) =>
      writeJournal(_db, (j) => j.updateWater(id, at: at, ml: ml));

  @override
  Future<Result<void>> deleteWater(int id) => writeJournal(_db, (j) => j.deleteWater(id));

  @override
  Future<Result<double?>> lastWaterMl() async {
    final j = _db.journal;
    if (j == null) return const Result.ok(null);
    try {
      return Result.ok(await j.lastWaterMl());
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<void>> addWorkout(DateTime startAt, WorkoutEntry workout) =>
      writeJournal(_db, (j) => j.addWorkout(startAt, workout));

  @override
  Future<Result<void>> updateWorkout(int id, DateTime startAt, WorkoutEntry workout) =>
      writeJournal(_db, (j) => j.updateWorkout(id, startAt, workout));

  @override
  Future<void> dispose() async {
    await _cache.dispose();
    await _water.dispose();
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
