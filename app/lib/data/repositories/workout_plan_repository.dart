/// Lịch tập (đặc tả planner, đợt 4; thiết kế planner, "Đợt 4. Lịch tập"): lịch, dấu bỏ qua và buổi tập đã ghi theo lịch
/// quanh một ngày; thêm, sửa, xóa lịch; ghi, bỏ qua, Hoàn tác một buổi theo lịch.
///
/// Cache theo ngày (ADR 0015): màn Lịch tập, thẻ ở Hôm nay và nhắc giờ nghe hôm nay; màn Sửa buổi tập nghe ngày của
/// buổi đó (để biết buổi thuộc lịch nào).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/workout_plans.dart' show shiftDay;
import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

/// Số ngày trước hôm nay mà buổi chưa đánh dấu còn hiện (đánh dấu bù; như lần uống).
const workoutPlanBackfillDays = 7;

/// Dữ liệu lịch tập quanh một ngày: lịch chưa kết thúc tính tới 7 ngày trước (gồm cả lịch sắp bắt đầu), dấu bỏ qua và
/// buổi tập thuộc buổi theo lịch của 7 ngày trước tới ngày đó, hoạt động tự thêm (kể cả đã ẩn, để có tên và mức gắng sức).
typedef WorkoutPlanData = ({
  List<WorkoutPlan> plans,
  List<WorkoutPlanSkip> skips,
  List<WorkoutRecord> logged,
  List<CustomActivity> custom,
});

const WorkoutPlanData emptyWorkoutPlanData = (plans: [], skips: [], logged: [], custom: []);

Future<WorkoutPlanData> loadWorkoutPlanData(JournalRepository journal, String day) async {
  final from = shiftDay(day, -workoutPlanBackfillDays);
  final (plans, skips, workouts, custom) = await (
    journal.workoutPlansFrom(from),
    journal.workoutPlanSkipsBetween(from, day),
    journal.workoutsBetween(from, day),
    journal.customActivities(includeArchived: true),
  ).wait;
  return (
    plans: plans,
    skips: skips,
    logged: [
      for (final w in workouts)
        if (w.plan != null) w,
    ],
    custom: custom,
  );
}

abstract interface class WorkoutPlanRepository {
  /// Bảng mà [watch] đọc.
  static const reads = {
    JournalTables.workoutPlans,
    JournalTables.workoutPlanItems,
    JournalTables.workoutPlanSkips,
    JournalTables.workoutEntries,
    JournalTables.customActivities,
  };

  /// Nghe dữ liệu lịch tập quanh [day] (`YYYY-MM-DD`).
  CacheHandle<WorkoutPlanData> watch(String day, VoidCallback onChange);

  /// Thêm lịch; trả mã.
  Future<Result<int>> add(WorkoutPlanInput input);

  /// Sửa lịch từ [today] (buổi hôm nay đã đánh dấu thì từ ngày mai).
  Future<Result<WorkoutPlanChange>> update(int id, WorkoutPlanInput input, {required String today});

  /// Xóa lịch (kết thúc từ hôm nay); kết quả là dữ liệu để Hoàn tác.
  Future<Result<WorkoutPlanDeletion>> end(int id, {required String today});

  Future<Result<void>> undoEnd(WorkoutPlanDeletion deletion);

  /// Ghi buổi theo lịch; kết quả là mã các buổi tập vừa ghi (để Hoàn tác), null khi buổi đó đã tập.
  Future<Result<List<int>?>> logSession(
    WorkoutPlanSession session, {
    required List<WorkoutPlanItem> items,
    required DateTime startAt,
  });

  /// Hoàn tác [logSession]: xóa các buổi tập [workoutIds] trong một giao dịch (buổi theo lịch trở lại chưa đánh dấu).
  Future<Result<void>> undoLog(List<int> workoutIds);

  Future<Result<void>> skip(WorkoutPlanSession session);

  /// Hủy bỏ qua ("Đánh dấu lại").
  Future<Result<void>> clearSkip(WorkoutPlanSession session);

  Future<void> dispose();
}

class CachedWorkoutPlanRepository implements WorkoutPlanRepository {
  CachedWorkoutPlanRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(
        db: db,
        reads: WorkoutPlanRepository.reads,
        load: loadWorkoutPlanData,
        empty: emptyWorkoutPlanData,
      );

  final JournalDbService _db;
  final TableCache<String, WorkoutPlanData> _cache;

  /// Sai quy tắc của lịch (không còn lịch, lịch đã hết, dữ liệu sai) trả lỗi thay vì ném, để màn báo "Chưa lưu được" như
  /// lỗi ghi khác; màn kiểm trước các lỗi người dùng gõ.
  Future<Result<T>> _write<T>(Future<T> Function(JournalRepository journal) write) async {
    try {
      return await writeJournal(_db, write);
    } on StateError catch (e) {
      return Result.error(ValidationException(e.message, cause: e));
    } on ArgumentError catch (e) {
      return Result.error(ValidationException('${e.message}', cause: e));
    }
  }

  @override
  CacheHandle<WorkoutPlanData> watch(String day, VoidCallback onChange) => _cache.listen(day, onChange);

  @override
  Future<Result<int>> add(WorkoutPlanInput input) => _write((j) => j.addWorkoutPlan(input));

  @override
  Future<Result<WorkoutPlanChange>> update(int id, WorkoutPlanInput input, {required String today}) =>
      _write((j) => j.updateWorkoutPlan(id, input, today: today));

  @override
  Future<Result<WorkoutPlanDeletion>> end(int id, {required String today}) =>
      _write((j) => j.endWorkoutPlan(id, today: today));

  @override
  Future<Result<void>> undoEnd(WorkoutPlanDeletion deletion) => _write((j) => j.undoEndWorkoutPlan(deletion));

  @override
  Future<Result<List<int>?>> logSession(
    WorkoutPlanSession session, {
    required List<WorkoutPlanItem> items,
    required DateTime startAt,
  }) => _write((j) => j.logWorkoutPlanSession(session, items: items, startAt: startAt));

  @override
  Future<Result<void>> undoLog(List<int> workoutIds) => _write(
    (j) => j.transaction(() async {
      for (final id in workoutIds) {
        await j.deleteWorkout(id);
      }
    }),
  );

  @override
  Future<Result<void>> skip(WorkoutPlanSession session) => _write((j) => j.skipWorkoutPlanSession(session));

  @override
  Future<Result<void>> clearSkip(WorkoutPlanSession session) => _write((j) => j.clearWorkoutPlanSkip(session));

  @override
  Future<void> dispose() => _cache.dispose();
}
