/// Dữ liệu ghi theo ngày: món, lần uống, nước, buổi tập của một ngày và cửa sổ 7 ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày (`TableCache`): ViewModel hoặc use case đọc ngày từ `ViewedDayRepository` rồi truyền vào. Nước có
/// cache riêng chỉ đọc bảng nước (PR 7): ghi nước không đọc lại phần còn lại, nên màn không tính lại báo cáo ngày.
library;

export '../../domain/models/journal_entry_ref.dart';
export 'day_journal_data.dart' show DayJournalData;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/activity_weeks.dart' show activityWeeksRange, mondayOf;
import '../../domain/models/journal_entry_ref.dart';
import '../../domain/water_quick_add.dart';
import '../services/journal_db_service.dart';
import 'day_journal_data.dart';
import 'journal_write.dart';
import 'table_cache.dart';

/// Buổi tập và số ngày có mục nhật ký bất kỳ của 7 ngày tới một ngày (gợi ý mức vận động).
typedef ActivityWeek = ({List<WorkoutEntry> workouts, int loggedDays});

const ActivityWeek _noActivityWeek = (workouts: [], loggedDays: 0);

/// Món, lần uống và các mục engine của một ngày (lịch sử nhiều ngày, đặc tả nutrient-history-30d).
typedef DayIntake = ({DateTime day, List<FoodEntry> foods, List<DoseEntry> doses, List<IntakeItem> items});

/// Đọc [days] ngày tới [endDay] (2 truy vấn), cũ trước, đủ mọi ngày kể cả ngày không ghi.
Future<List<DayIntake>> loadIntakeWindow(JournalRepository journal, DateTime endDay, int days) async {
  final end = DateTime(endDay.year, endDay.month, endDay.day);
  final start = DateTime(end.year, end.month, end.day - (days - 1));
  final fromDay = dayKey(start);
  final toDay = dayKey(end);
  final foods = await journal.foodsBetween(fromDay, toDay);
  final doses = await journal.dosesBetween(fromDay, toDay);
  final foodsByDay = <String, List<FoodEntry>>{};
  for (final f in foods) {
    (foodsByDay[f.day] ??= []).add(f);
  }
  final dosesByDay = <String, List<DoseEntry>>{};
  for (final d in doses) {
    (dosesByDay[d.day] ??= []).add(d);
  }
  return [
    for (var i = 0; i < days; i++)
      () {
        final d = DateTime(start.year, start.month, start.day + i);
        final k = dayKey(d);
        final f = foodsByDay[k] ?? const <FoodEntry>[];
        final ds = dosesByDay[k] ?? const <DoseEntry>[];
        return (day: d, foods: f, doses: ds, items: intakeItemsFor(f, ds));
      }(),
  ];
}

Future<ActivityWeek> _loadActivityWeek(JournalRepository journal, DateTime day) async {
  final toDay = dayKey(day);
  final fromDay = dayKey(DateTime(day.year, day.month, day.day - 6));
  final workouts = await journal.workoutsBetween(fromDay, toDay);
  final loggedDays = await journal.entryDayCount(fromDay: fromDay, toDay: toDay);
  return (workouts: [for (final w in workouts) w.workout], loggedDays: loggedDays);
}

abstract interface class JournalDayRepository {
  /// Bảng mà [watchDay] đọc.
  static const reads = {
    JournalTables.foodEntries,
    JournalTables.doseEntries,
    JournalTables.intakeLines,
    JournalTables.doseBoxDeductions,
    JournalTables.workoutEntries,
    // Buổi tập đọc kèm số của hoạt động tự thêm: sửa số thì tính lại.
    JournalTables.customActivities,
  };

  /// Bảng mà [watchWater] đọc (dấu của thời gian biểu uống nước cho biết lần nào ghi theo lịch).
  static const waterReads = {JournalTables.waterEntries, JournalTables.waterOccurrences};

  /// Bảng mà [watchActivityWeek] đọc.
  static const activityWeekReads = {
    JournalTables.foodEntries,
    JournalTables.doseEntries,
    JournalTables.waterEntries,
    JournalTables.workoutEntries,
    JournalTables.customActivities,
  };

  /// Bảng mà [watchRecentActivities] đọc.
  static const recentActivityReads = {JournalTables.workoutEntries};

  /// Bảng mà [watchActivityWeeks] đọc (buổi tập kèm số của hoạt động tự thêm).
  static const activityWeeksReads = {JournalTables.workoutEntries, JournalTables.customActivities};

  /// Nghe món, lần uống, buổi tập của [day] (chỉ ngày) và 7 ngày tới [day].
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange);

  /// Nghe các lần uống nước của [day] (chỉ ngày).
  CacheHandle<List<WaterRecord>> watchWater(DateTime day, VoidCallback onChange);

  /// Đọc một lần, không vào cache (vd. báo cáo của ngày khác khi dời món sang ngày đó).
  Future<DayJournalData> readDay(DateTime day);

  /// Đọc một lần [days] ngày tới [endDay], cũ trước, không vào cache (lịch sử 30 ngày của chất).
  Future<Result<List<DayIntake>>> readIntakeWindow(DateTime endDay, int days);

  /// Xóa ngay một mục (đặc tả ui-dong-bo: xóa ngay, có Hoàn tác): kết quả là mục để Hoàn tác, null khi mục không còn.
  Future<Result<UndoableDelete?>> deleteEntry(JournalEntryRef ref);

  /// Xóa một lần uống bổ sung (kèm dòng chất và phần đã trừ kho).
  Future<Result<void>> deleteDose(int id);

  /// Xóa cả nhóm lần uống trong một giao dịch (Hoàn tác khi ghi cả khung giờ, đặc tả audit-ux-2026-12, mục A).
  Future<Result<void>> deleteDoses(List<int> ids);

  /// Bản chụp lần uống [id] trước khi sửa, để Hoàn tác trả lại đúng như cũ (rà soát logic 03/12/2026, mục 2); null khi
  /// không còn hay không đọc được.
  Future<DoseSnapshot?> doseSnapshot(int id);

  /// Trả lần uống về [snapshot]: giờ, khẩu phần, dòng chất, lần theo lịch, phần trừ từng hộp.
  Future<Result<void>> restoreDose(DoseSnapshot snapshot);

  /// Ghi một lần uống nước; trả mã của nó (để hoàn tác).
  Future<Result<int>> addWater(DateTime at, double ml);

  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml});

  Future<Result<void>> deleteWater(int id);

  /// Ghi nhanh [ml] nước lúc [now] (đặc tả water-quick-add): lần ghi mới nhất của ngày [now] cách không quá 5 phút thì
  /// gộp vào (cộng lượng, giờ thành [now]), không thì ghi lần mới (quy tắc `waterMergeTarget`). Đọc thẳng CSDL, không qua
  /// cache, để các lần chạm liên tiếp luôn thấy lần trước. Kết quả là việc đã làm, để Hoàn tác và báo tổng của ngày.
  Future<Result<WaterQuickAdd>> quickAddWater(double ml, DateTime now);

  /// Số ngày khác nhau có mục nhật ký, tối đa [atMost] (nhắc sao lưu, đặc tả audit-decisions-2026-12, T1).
  Future<int> entryDayCount({int atMost = 3});

  /// Nghe mã các hoạt động ghi gần nhất (mới nhất trước, mỗi mã một lần, tối đa 5). Hôm nay nghe sẵn để màn buổi tập
  /// có nhóm "Gần đây" ngay khung hình đầu (đặc tả audit-ux-2026-12-04, mục 16).
  CacheHandle<List<String>> watchRecentActivities(VoidCallback onChange);

  /// Số phút của buổi tập gần nhất của [activityCode]; null khi chưa ghi lần nào hay đọc lỗi (đặc tả
  /// ux-thao-tac-2026-12-18, mục 5: điền sẵn ô phút khi chọn hoạt động).
  Future<double?> lastWorkoutMinutes(String activityCode);

  /// Nghe buổi tập và số ngày có ghi của 7 ngày tới [today] (chỉ ngày): gợi ý mức vận động ở Hồ sơ (đặc tả
  /// audit-ux-2026-12-04, mục 17).
  CacheHandle<ActivityWeek> watchActivityWeek(DateTime today, VoidCallback onChange);

  /// Nghe buổi tập của [weeks] tuần lịch (thứ hai tới chủ nhật) tới hết tuần chứa [day], một truy vấn (đặc tả
  /// activity-weekly). Chia tuần bằng `activityWeeks`.
  CacheHandle<List<WorkoutRecord>> watchActivityWeeks(DateTime day, int weeks, VoidCallback onChange);

  /// Ghi một buổi tập bắt đầu lúc [startAt].
  /// [plan]: buổi theo lịch mà buổi tập này thay cho (đặc tả planner, đợt 4).
  /// Trả mã buổi tập vừa ghi (để Hoàn tác).
  Future<Result<int>> addWorkout(DateTime startAt, WorkoutEntry workout, {WorkoutPlanSession? plan});

  Future<Result<void>> updateWorkout(int id, DateTime startAt, WorkoutEntry workout);

  Future<void> dispose();
}

class CachedJournalDayRepository implements JournalDayRepository {
  CachedJournalDayRepository(JournalDbService db) : _db = db {
    _cache = TableCache(
      db: db,
      reads: JournalDayRepository.reads,
      load: loadDayJournalData,
      empty: DayJournalData.empty,
    );
    _water = TableCache(
      db: db,
      reads: JournalDayRepository.waterReads,
      load: (j, day) => j.waterOn(dayKey(day)),
      empty: const [],
    );
    _activityWeek = TableCache(
      db: db,
      reads: JournalDayRepository.activityWeekReads,
      load: _loadActivityWeek,
      empty: _noActivityWeek,
    );
    _activityWeeks = TableCache(
      db: db,
      reads: JournalDayRepository.activityWeeksReads,
      load: (j, key) {
        final (from, to) = activityWeeksRange(key.$1, key.$2);
        return j.workoutsBetween(dayKey(from), dayKey(to));
      },
      empty: const [],
    );
    _recentActivities = TableCache(
      db: db,
      reads: JournalDayRepository.recentActivityReads,
      load: (j, _) => j.recentActivityCodes(),
      empty: const [],
    );
  }

  final JournalDbService _db;
  late final TableCache<DateTime, DayJournalData> _cache;
  late final TableCache<DateTime, List<WaterRecord>> _water;
  late final TableCache<void, List<String>> _recentActivities;
  late final TableCache<DateTime, ActivityWeek> _activityWeek;
  late final TableCache<(DateTime, int), List<WorkoutRecord>> _activityWeeks;

  @override
  Future<Result<UndoableDelete?>> deleteEntry(JournalEntryRef ref) => writeJournal(_db, (j) async {
    final deleted = await j.deleteEntry(ref.kind, ref.id);
    return deleted == null ? null : _UndoDelete(_db, j, deleted);
  });

  @override
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange) => _cache.listen(_dateOnly(day), onChange);

  @override
  CacheHandle<List<WaterRecord>> watchWater(DateTime day, VoidCallback onChange) =>
      _water.listen(_dateOnly(day), onChange);

  @override
  Future<DayJournalData> readDay(DateTime day) => _cache.read(_dateOnly(day));

  @override
  Future<Result<List<DayIntake>>> readIntakeWindow(DateTime endDay, int days) async {
    final j = _db.journal;
    if (j == null) return const Result.error(StorageException('Chưa mở dữ liệu.'));
    try {
      return Result.ok(await loadIntakeWindow(j, endDay, days));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  Future<Result<void>> deleteDose(int id) => writeJournal(_db, (j) => j.deleteDose(id));

  @override
  Future<DoseSnapshot?> doseSnapshot(int id) async {
    try {
      return await _db.journal?.doseSnapshot(id);
    } on Exception {
      return null;
    }
  }

  @override
  Future<Result<void>> restoreDose(DoseSnapshot snapshot) => writeJournal(_db, (j) => j.restoreDose(snapshot));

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
  Future<Result<int>> addWater(DateTime at, double ml) => writeJournal(_db, (j) => j.addWater(at, ml));

  @override
  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml}) =>
      writeJournal(_db, (j) => j.updateWater(id, at: at, ml: ml));

  @override
  Future<Result<void>> deleteWater(int id) => writeJournal(_db, (j) => j.deleteWater(id));

  @override
  Future<Result<WaterQuickAdd>> quickAddWater(double ml, DateTime now) => writeJournal(_db, (j) async {
    final records = await j.waterOn(dayKey(now));
    final before = records.fold<double>(0, (sum, r) => sum + r.ml);
    final target = waterMergeTarget(records, now, ml);
    if (target == null) {
      final id = await j.addWater(now, ml);
      return WaterAdded(id: id, ml: ml, dayTotalMl: before + ml);
    }
    await j.updateWater(target.id, at: now, ml: target.ml + ml);
    return WaterMerged(id: target.id, ml: ml, dayTotalMl: before + ml, previousMl: target.ml, previousAt: target.at);
  });

  @override
  Future<int> entryDayCount({int atMost = 3}) async {
    final j = _db.journal;
    if (j == null) return 0;
    try {
      return await j.entryDayCount(atMost: atMost);
    } on Exception {
      return 0;
    }
  }

  @override
  CacheHandle<List<String>> watchRecentActivities(VoidCallback onChange) => _recentActivities.listen(null, onChange);

  @override
  Future<double?> lastWorkoutMinutes(String activityCode) async {
    final j = _db.journal;
    if (j == null) return null;
    try {
      return await j.lastWorkoutMinutes(activityCode);
    } on Exception {
      return null;
    }
  }

  @override
  CacheHandle<ActivityWeek> watchActivityWeek(DateTime today, VoidCallback onChange) =>
      _activityWeek.listen(_dateOnly(today), onChange);

  @override
  CacheHandle<List<WorkoutRecord>> watchActivityWeeks(DateTime day, int weeks, VoidCallback onChange) =>
      _activityWeeks.listen((mondayOf(day), weeks), onChange);

  @override
  Future<Result<int>> addWorkout(DateTime startAt, WorkoutEntry workout, {WorkoutPlanSession? plan}) =>
      writeJournal(_db, (j) => j.addWorkout(startAt, workout, plan: plan));

  @override
  Future<Result<void>> updateWorkout(int id, DateTime startAt, WorkoutEntry workout) =>
      writeJournal(_db, (j) => j.updateWorkout(id, startAt, workout));

  @override
  Future<void> dispose() async {
    await _cache.dispose();
    await _water.dispose();
    await _recentActivities.dispose();
    await _activityWeek.dispose();
    await _activityWeeks.dispose();
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Hoàn tác một lần xóa, chỉ trên đúng kết nối đã xóa: khôi phục hay xóa toàn bộ dữ liệu thay kết nối thì thôi.
class _UndoDelete implements UndoableDelete {
  _UndoDelete(this._db, this._journal, this._deleted);

  final JournalDbService _db;
  final JournalRepository _journal;
  final DeletedEntry _deleted;

  @override
  Future<Result<void>> undo() async {
    if (!identical(_db.journal, _journal)) return const Result.error(StorageException('Dữ liệu đã được thay.'));
    return writeJournal(_db, (j) => j.restoreEntry(_deleted));
  }
}
