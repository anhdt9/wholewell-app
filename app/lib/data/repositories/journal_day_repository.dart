/// Dữ liệu ghi theo ngày: món, lần uống, nước, buổi tập của một ngày và cửa sổ 7 ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày (`TableCache`): ViewModel hoặc use case đọc ngày từ `ViewedDayRepository` rồi truyền vào.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

class DayJournalData {
  final List<FoodEntry> foods;
  final List<DoseEntry> doses;
  final List<WorkoutRecord> workouts;
  final List<WaterRecord> waters;
  final List<List<IntakeItem>> last7;
  final List<({DateTime day, List<IntakeItem> items})> window7Days;
  final List<WorkoutEntry> workouts7;

  const DayJournalData({
    required this.foods,
    required this.doses,
    required this.workouts,
    required this.waters,
    required this.last7,
    this.window7Days = const [],
    required this.workouts7,
  });

  static const empty = DayJournalData(
    foods: [],
    doses: [],
    workouts: [],
    waters: [],
    last7: [],
    window7Days: [],
    workouts7: [],
  );
}

/// Món, lần uống, buổi tập của 7 ngày tới [day] và nước của [day] (4 truy vấn).
Future<DayJournalData> loadDayJournalData(JournalRepository repo, DateTime day) async {
  final toDay = dayKey(day);
  final fromDay = dayKey(day.subtract(const Duration(days: 6)));

  final results = await Future.wait([
    repo.foodsBetween(fromDay, toDay),
    repo.dosesBetween(fromDay, toDay),
    repo.workoutsBetween(fromDay, toDay),
    repo.waterOn(toDay),
  ]);

  final allFoods = results[0] as List<FoodEntry>;
  final allDoses = results[1] as List<DoseEntry>;
  final allWorkouts = results[2] as List<WorkoutRecord>;
  final waters = results[3] as List<WaterRecord>;

  final foodsByDay = <String, List<FoodEntry>>{};
  for (final f in allFoods) {
    (foodsByDay[f.day] ??= []).add(f);
  }
  final dosesByDay = <String, List<DoseEntry>>{};
  for (final d in allDoses) {
    (dosesByDay[d.day] ??= []).add(d);
  }

  final last7 = <List<IntakeItem>>[];
  final window7 = <({DateTime day, List<IntakeItem> items})>[];
  for (var i = 6; i >= 0; i--) {
    final d = _dateOnly(day.subtract(Duration(days: i)));
    final k = dayKey(d);
    final items = intakeItemsFor(foodsByDay[k] ?? const [], dosesByDay[k] ?? const []);
    window7.add((day: d, items: items));
    if (items.isNotEmpty) last7.add(items);
  }

  return DayJournalData(
    foods: foodsByDay[toDay] ?? const [],
    doses: dosesByDay[toDay] ?? const [],
    workouts: [
      for (final w in allWorkouts)
        if (w.day == toDay) w,
    ],
    waters: waters,
    last7: last7,
    window7Days: window7,
    workouts7: [for (final w in allWorkouts) w.workout],
  );
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

abstract interface class JournalDayRepository {
  /// Bảng mà truy vấn của repository đọc.
  static const reads = {
    JournalTables.foodEntries,
    JournalTables.doseEntries,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
    JournalTables.waterEntries,
    JournalTables.workoutEntries,
  };

  /// Nghe dữ liệu của [day] (chỉ ngày) và 7 ngày tới [day].
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange);

  /// Đọc một lần, không vào cache (vd. báo cáo của ngày khác khi dời món sang ngày đó).
  Future<DayJournalData> readDay(DateTime day);

  /// Xóa một lần uống bổ sung (kèm dòng chất và phần đã trừ kho).
  Future<Result<void>> deleteDose(int id);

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
      );

  final JournalDbService _db;
  final TableCache<DateTime, DayJournalData> _cache;

  @override
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange) => _cache.listen(_dateOnly(day), onChange);

  @override
  Future<DayJournalData> readDay(DateTime day) => _cache.read(_dateOnly(day));

  @override
  Future<Result<void>> deleteDose(int id) => writeJournal(_db, (j) => j.deleteDose(id));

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
  Future<void> dispose() => _cache.dispose();
}
