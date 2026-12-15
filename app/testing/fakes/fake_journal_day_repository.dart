/// Bản giả của `JournalDayRepository` (refactor-plan 3.6): dữ liệu theo ngày trong bộ nhớ; xóa được hoặc lỗi theo ý test.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show IntakeItem, WorkoutEntry;
import 'package:journal_db/models.dart'
    show DoseEntry, DoseSnapshot, FoodEntry, JournalEntryKind, WaterRecord, WorkoutPlanSession, WorkoutRecord;
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';
import 'package:wholewell/domain/water_quick_add.dart';

class FakeJournalDayRepository implements JournalDayRepository {
  final _byDay = <DateTime, DayJournalData>{};
  final _waterByDay = <DateTime, List<WaterRecord>>{};
  final _handles = <_FakeHandle<DayJournalData>>[];
  final _waterHandles = <_FakeHandle<List<WaterRecord>>>[];

  /// Lỗi trả cho lần xóa kế tiếp (null: xóa được).
  Exception? nextDeleteError;

  /// Mã đã xóa, theo thứ tự (`dose:1`, `workout:2`).
  final deleted = <String>[];

  /// Ngày chưa tải xong: handle báo `loaded == false` và trả dữ liệu rỗng như cache thật lúc mới mở, tới khi
  /// [finishLoading].
  final loadingDays = <DateTime>{};

  /// Ngày [day] tải xong: báo người nghe ngày đó.
  void finishLoading(DateTime day) {
    final d = _dateOnly(day);
    loadingDays.remove(d);
    for (final h in [..._handles, ..._waterHandles]) {
      if (h.day == d) h.onChange();
    }
  }

  bool _isLoading(DateTime day) => loadingDays.contains(_dateOnly(day));

  /// Ngày mà riêng nước chưa đọc xong (nước có thể đọc xong sau cùng), tới khi [finishWaterLoading].
  final loadingWaterDays = <DateTime>{};

  /// Nước của [day] đọc xong: chỉ báo người nghe nước của ngày đó.
  void finishWaterLoading(DateTime day) {
    final d = _dateOnly(day);
    loadingWaterDays.remove(d);
    for (final h in _waterHandles.toList()) {
      if (h.day == d) h.onChange();
    }
  }

  /// Ngày đang có người nghe.
  List<DateTime> get watchedDays => [for (final h in _handles) h.day];

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DayJournalData dataOf(DateTime day) => _byDay[_dateOnly(day)] ?? DayJournalData.empty;

  void _notifyAll() {
    for (final h in [..._handles, ..._waterHandles]) {
      h.onChange();
    }
  }

  /// Mã đã Hoàn tác, theo thứ tự.
  final restored = <String>[];

  /// Lỗi trả cho lần Hoàn tác kế tiếp.
  Exception? nextUndoError;

  @override
  Future<Result<UndoableDelete?>> deleteEntry(JournalEntryRef ref) async {
    final days = Map.of(_byDay);
    final waterDays = Map.of(_waterByDay);
    final r = switch (ref.kind) {
      JournalEntryKind.dose => await deleteDose(ref.id),
      JournalEntryKind.workout => await _deleteWorkout(ref.id),
      JournalEntryKind.water => _deleteWater(ref.id),
      JournalEntryKind.food => _delete('food', ref.id, (d) {
        return DayJournalData(
          foods: [
            for (final f in d.foods)
              if (f.id != ref.id) f,
          ],
          doses: d.doses,
          workouts: d.workouts,
          last7: d.last7,
          workouts7: d.workouts7,
        );
      }),
    };
    if (r case Err(:final error)) return Result.error(error);
    return Result.ok(_FakeUndo(() async => _undo(ref, days, waterDays)));
  }

  Result<void> _deleteWater(int id) {
    final e = nextDeleteError;
    if (e != null) {
      nextDeleteError = null;
      return Result.error(e);
    }
    deleted.add('water:$id');
    for (final day in _waterByDay.keys.toList()) {
      setWater(day, [
        for (final w in _waterByDay[day]!)
          if (w.id != id) w,
      ]);
    }
    return const Result.ok(null);
  }

  Result<void> _undo(JournalEntryRef ref, Map<DateTime, DayJournalData> days, Map<DateTime, List<WaterRecord>> waters) {
    final e = nextUndoError;
    if (e != null) {
      nextUndoError = null;
      return Result.error(e);
    }
    restored.add('${ref.kind.name}:${ref.id}');
    days.forEach(setDay);
    waters.forEach(setWater);
    return const Result.ok(null);
  }

  /// Số ngày có mục nhật ký trả cho [entryDayCount].
  int entryDays = 0;

  @override
  Future<int> entryDayCount({int atMost = 3}) async => entryDays < atMost ? entryDays : atMost;

  /// Đặt dữ liệu của [day] như khi bảng bị ghi; báo người nghe ngày đó.
  void setDay(DateTime day, DayJournalData data) {
    final d = _dateOnly(day);
    _byDay[d] = data;
    for (final h in _handles.toList()) {
      if (h.day == d) h.onChange();
    }
  }

  /// Đặt nước của [day] như khi bảng nước bị ghi; chỉ báo người nghe nước của ngày đó.
  void setWater(DateTime day, List<WaterRecord> waters) {
    final d = _dateOnly(day);
    _waterByDay[d] = waters;
    for (final h in _waterHandles.toList()) {
      if (h.day == d) h.onChange();
    }
  }

  @override
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange) {
    final h = _FakeHandle<DayJournalData>(_handles, _dateOnly(day), onChange, dataOf, _isLoading, DayJournalData.empty);
    _handles.add(h);
    return h;
  }

  @override
  CacheHandle<List<WaterRecord>> watchWater(DateTime day, VoidCallback onChange) {
    final h = _FakeHandle<List<WaterRecord>>(
      _waterHandles,
      _dateOnly(day),
      onChange,
      (d) => _waterByDay[_dateOnly(d)] ?? const <WaterRecord>[],
      (d) => _isLoading(d) || loadingWaterDays.contains(_dateOnly(d)),
      const [],
    );
    _waterHandles.add(h);
    return h;
  }

  @override
  Future<DayJournalData> readDay(DateTime day) async => dataOf(day);

  /// Món, lần uống, mục engine theo ngày cho [readIntakeWindow]; ngày không có thì trống.
  final intakeByDay = <DateTime, DayIntake>{};

  /// Số lần gọi [readIntakeWindow].
  int intakeWindowReads = 0;

  /// Lỗi trả cho lần đọc cửa sổ kế tiếp.
  Exception? nextWindowError;

  /// Đặt mục của [day] cho [readIntakeWindow] (không báo người nghe; dùng [notifyIntakeChanged] khi cần).
  void setIntake(
    DateTime day, {
    List<FoodEntry> foods = const [],
    List<DoseEntry> doses = const [],
    required List<IntakeItem> items,
  }) {
    final d = _dateOnly(day);
    intakeByDay[d] = (day: d, foods: foods, doses: doses, items: items);
  }

  /// Báo người nghe mọi ngày như khi bảng nhật ký bị ghi.
  void notifyIntakeChanged() => _notifyAll();

  @override
  Future<Result<List<DayIntake>>> readIntakeWindow(DateTime endDay, int days) async {
    intakeWindowReads++;
    final e = nextWindowError;
    if (e != null) {
      nextWindowError = null;
      return Result.error(e);
    }
    final end = _dateOnly(endDay);
    return Result.ok([
      for (var i = days - 1; i >= 0; i--)
        intakeByDay[DateTime(end.year, end.month, end.day - i)] ??
            (day: DateTime(end.year, end.month, end.day - i), foods: const [], doses: const [], items: const []),
    ]);
  }

  /// Mã lần uống đã trả về bản chụp, theo thứ tự.
  final restoredDoses = <int>[];

  @override
  Future<DoseSnapshot?> doseSnapshot(int id) async {
    for (final d in _byDay.values) {
      final dose = d.doses.where((x) => x.id == id).firstOrNull;
      if (dose != null) return DoseSnapshot(dose, null);
    }
    return null;
  }

  @override
  Future<Result<void>> restoreDose(DoseSnapshot snapshot) async {
    restoredDoses.add(snapshot.entry.id);
    for (final e in _byDay.entries.toList()) {
      final d = e.value;
      if (!d.doses.any((x) => x.id == snapshot.entry.id)) continue;
      _byDay[e.key] = DayJournalData(
        foods: d.foods,
        doses: [for (final x in d.doses) x.id == snapshot.entry.id ? snapshot.entry : x],
        workouts: d.workouts,
        last7: d.last7,
        window7Days: d.window7Days,
        workouts7: d.workouts7,
      );
    }
    _notifyAll();
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteDoses(List<int> ids) async {
    for (final id in ids) {
      final r = await deleteDose(id);
      if (r is Err) return r;
    }
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteDose(int id) async => _delete('dose', id, (d) {
    return DayJournalData(
      foods: d.foods,
      doses: [
        for (final x in d.doses)
          if (x.id != id) x,
      ],
      workouts: d.workouts,
      last7: d.last7,
      workouts7: d.workouts7,
    );
  });

  Future<Result<void>> _deleteWorkout(int id) async => _delete('workout', id, (d) {
    return DayJournalData(
      foods: d.foods,
      doses: d.doses,
      workouts: [
        for (final x in d.workouts)
          if (x.id != id) x,
      ],
      last7: d.last7,
      workouts7: d.workouts7,
    );
  });

  /// Lần ghi nước, buổi tập đã nhận (`water:add:250.0@08:30`, `workout:update:3:walk:30.0`).
  final writes = <String>[];

  /// Lỗi trả cho lần ghi kế tiếp (nước, buổi tập).
  Exception? nextWriteError;

  int _nextWaterId = 50;

  static String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Result<T> _write<T>(String call, T value) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    writes.add(call);
    return Result.ok(value);
  }

  @override
  Future<Result<int>> addWater(DateTime at, double ml) async => _write('water:add:$ml@${_hhmm(at)}', _nextWaterId++);

  @override
  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml}) async =>
      _write('water:update:$id:$ml@${_hhmm(at)}', null);

  @override
  Future<Result<void>> deleteWater(int id) async => _write('water:delete:$id', null);

  /// Như bản thật: gộp vào lần mới nhất của ngày trong 5 phút, không thì thêm lần mới; đổi luôn nước của ngày (để màn
  /// thấy tổng mới) và ghi lại lời gọi (`water:quick:50.0@09:00`).
  @override
  Future<Result<WaterQuickAdd>> quickAddWater(double ml, DateTime now) async {
    final day = _dateOnly(now);
    final records = _waterByDay[day] ?? const <WaterRecord>[];
    final before = records.fold<double>(0, (sum, r) => sum + r.ml);
    final target = waterMergeTarget(records, now, ml);
    final WaterQuickAdd done;
    if (target == null) {
      done = WaterAdded(id: _nextWaterId++, ml: ml, dayTotalMl: before + ml);
    } else {
      done = WaterMerged(id: target.id, ml: ml, dayTotalMl: before + ml, previousMl: target.ml, previousAt: target.at);
    }
    final result = _write('water:quick:$ml@${_hhmm(now)}', done);
    if (result is Ok<WaterQuickAdd>) {
      setWater(day, [
        for (final r in records)
          if (r.id != target?.id) r,
        WaterRecord(done.id, now, (target?.ml ?? 0) + ml),
      ]);
    }
    return result;
  }

  /// Buổi tập và số ngày có ghi trả cho [watchActivityWeek].
  ActivityWeek activityWeek = (workouts: const [], loggedDays: 0);

  /// Ngày được hỏi ở [watchActivityWeek], theo thứ tự.
  final activityWeekDays = <DateTime>[];

  @override
  CacheHandle<ActivityWeek> watchActivityWeek(DateTime today, VoidCallback onChange) {
    activityWeekDays.add(_dateOnly(today));
    final h = _FakeHandle<ActivityWeek>([], _dateOnly(today), onChange, (_) => activityWeek, (_) => false, (
      workouts: const [],
      loggedDays: 0,
    ));
    return h;
  }

  /// Buổi tập trả cho [watchActivityWeeks] (mọi khoảng, màn tự chia tuần).
  List<WorkoutRecord> weekWorkouts = const [];

  /// Đọc buổi tập theo tuần lỗi; [weekWorkoutsLoading] là chưa đọc xong.
  Object? weekWorkoutsError;
  bool weekWorkoutsLoading = false;

  /// (ngày, số tuần) được hỏi ở [watchActivityWeeks], theo thứ tự; handle đang nghe.
  final activityWeeksCalls = <(DateTime, int)>[];
  final activityWeeksHandles = <_WeeksHandle>[];

  @override
  CacheHandle<List<WorkoutRecord>> watchActivityWeeks(DateTime day, int weeks, VoidCallback onChange) {
    activityWeeksCalls.add((_dateOnly(day), weeks));
    final h = _WeeksHandle(this, onChange);
    activityWeeksHandles.add(h);
    return h;
  }

  /// Báo buổi tập đổi (như ghi, sửa, xóa buổi tập) cho mọi handle đang nghe.
  void notifyWeekWorkouts() {
    for (final h in [...activityWeeksHandles]) {
      h.onChange();
    }
  }

  /// Mã hoạt động ghi gần nhất trả cho [watchRecentActivities].
  List<String> recentActivities = const [];

  /// Danh sách gần đây chưa đọc xong, tới khi [finishRecentActivitiesLoading].
  bool recentActivitiesLoading = false;
  final _recentHandles = <_FakeHandle<List<String>>>[];

  void finishRecentActivitiesLoading() {
    recentActivitiesLoading = false;
    _notifyRecent();
  }

  /// Đổi danh sách như khi bảng buổi tập bị ghi.
  void setRecentActivities(List<String> codes) {
    recentActivities = codes;
    _notifyRecent();
  }

  void _notifyRecent() {
    for (final h in _recentHandles.toList()) {
      h.onChange();
    }
  }

  @override
  CacheHandle<List<String>> watchRecentActivities(VoidCallback onChange) {
    final h = _FakeHandle<List<String>>(
      _recentHandles,
      DateTime(0),
      onChange,
      (_) => recentActivities,
      (_) => recentActivitiesLoading,
      const [],
    );
    _recentHandles.add(h);
    return h;
  }

  @override
  Future<Result<void>> addWorkout(DateTime startAt, WorkoutEntry workout, {WorkoutPlanSession? plan}) async =>
      _write('workout:add:${workout.activityCode}:${workout.minutes}@${_hhmm(startAt)}', null);

  @override
  Future<Result<void>> updateWorkout(int id, DateTime startAt, WorkoutEntry workout) async =>
      _write('workout:update:$id:${workout.activityCode}:${workout.minutes}@${_hhmm(startAt)}', null);

  Result<void> _delete(String kind, int id, DayJournalData Function(DayJournalData) without) {
    final e = nextDeleteError;
    if (e != null) {
      nextDeleteError = null;
      return Result.error(e);
    }
    deleted.add('$kind:$id');
    for (final day in _byDay.keys.toList()) {
      setDay(day, without(_byDay[day]!));
    }
    return const Result.ok(null);
  }

  @override
  Future<void> dispose() async {
    _handles.clear();
    _waterHandles.clear();
    _recentHandles.clear();
  }
}

class _FakeHandle<V> implements CacheHandle<V> {
  _FakeHandle(this._owner, this.day, this.onChange, this._read, this._isLoading, this._empty);

  final List<_FakeHandle<V>> _owner;
  final DateTime day;
  final VoidCallback onChange;
  final V Function(DateTime day) _read;
  final bool Function(DateTime day) _isLoading;
  final V _empty;

  @override
  V get value => _isLoading(day) ? _empty : _read(day);

  @override
  bool get loaded => !_isLoading(day);

  @override
  Object? get error => null;

  @override
  Future<V> refresh() async => value;

  @override
  void cancel() => _owner.remove(this);
}

class _WeeksHandle implements CacheHandle<List<WorkoutRecord>> {
  _WeeksHandle(this._repo, this.onChange);

  final FakeJournalDayRepository _repo;
  final VoidCallback onChange;

  @override
  List<WorkoutRecord> get value => loaded && error == null ? _repo.weekWorkouts : const [];

  @override
  bool get loaded => !_repo.weekWorkoutsLoading;

  @override
  Object? get error => _repo.weekWorkoutsError;

  @override
  Future<List<WorkoutRecord>> refresh() async => value;

  @override
  void cancel() => _repo.activityWeeksHandles.remove(this);
}

class _FakeUndo implements UndoableDelete {
  _FakeUndo(this._restore);

  final Future<Result<void>> Function() _restore;

  @override
  Future<Result<void>> undo() => _restore();
}
