/// Bản giả của `JournalDayRepository` (refactor-plan 3.6): dữ liệu theo ngày trong bộ nhớ; xóa được hoặc lỗi theo ý test.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show WorkoutEntry;
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';

class FakeJournalDayRepository implements JournalDayRepository {
  final _byDay = <DateTime, DayJournalData>{};
  final _handles = <_FakeHandle>[];

  /// Lỗi trả cho lần xóa kế tiếp (null: xóa được).
  Exception? nextDeleteError;

  /// Mã đã xóa, theo thứ tự (`dose:1`, `workout:2`).
  final deleted = <String>[];

  /// Ngày đang có người nghe.
  List<DateTime> get watchedDays => [for (final h in _handles) h.day];

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DayJournalData dataOf(DateTime day) => _byDay[_dateOnly(day)] ?? DayJournalData.empty;

  /// Đặt dữ liệu của [day] như khi bảng bị ghi; báo người nghe ngày đó.
  void setDay(DateTime day, DayJournalData data) {
    final d = _dateOnly(day);
    _byDay[d] = data;
    for (final h in _handles.toList()) {
      if (h.day == d) h.onChange();
    }
  }

  @override
  CacheHandle<DayJournalData> watchDay(DateTime day, VoidCallback onChange) {
    final h = _FakeHandle(this, _dateOnly(day), onChange);
    _handles.add(h);
    return h;
  }

  @override
  Future<DayJournalData> readDay(DateTime day) async => dataOf(day);

  @override
  Future<Result<void>> deleteDose(int id) async => _delete('dose', id, (d) {
    return DayJournalData(
      foods: d.foods,
      doses: [
        for (final x in d.doses)
          if (x.id != id) x,
      ],
      workouts: d.workouts,
      waters: d.waters,
      last7: d.last7,
      workouts7: d.workouts7,
    );
  });

  @override
  Future<Result<void>> deleteWorkout(int id) async => _delete('workout', id, (d) {
    return DayJournalData(
      foods: d.foods,
      doses: d.doses,
      workouts: [
        for (final x in d.workouts)
          if (x.id != id) x,
      ],
      waters: d.waters,
      last7: d.last7,
      workouts7: d.workouts7,
    );
  });

  /// Lần ghi nước, buổi tập đã nhận (`water:add:250.0@08:30`, `workout:update:3:walk:30.0`).
  final writes = <String>[];

  /// Lỗi trả cho lần ghi kế tiếp (nước, buổi tập).
  Exception? nextWriteError;

  /// Lượng của lần ghi nước gần nhất.
  double? lastWater;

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

  @override
  Future<Result<double?>> lastWaterMl() async => Result.ok(lastWater);

  @override
  Future<Result<void>> addWorkout(DateTime startAt, WorkoutEntry workout) async =>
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
  Future<void> dispose() async => _handles.clear();
}

class _FakeHandle implements CacheHandle<DayJournalData> {
  _FakeHandle(this._repo, this.day, this.onChange);

  final FakeJournalDayRepository _repo;
  final DateTime day;
  final VoidCallback onChange;

  @override
  DayJournalData get value => _repo.dataOf(day);

  @override
  bool get loaded => true;

  @override
  Object? get error => null;

  @override
  Future<DayJournalData> refresh() async => value;

  @override
  void cancel() => _repo._handles.remove(this);
}
