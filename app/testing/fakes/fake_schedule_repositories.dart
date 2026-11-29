/// Bản giả của `ScheduleRepository` và `SupplementRepository` (refactor-plan 3.6): dữ liệu trong bộ nhớ, ghi lại lời gọi.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';

/// Người nghe giả của một giá trị trong bộ nhớ (đã đọc xong ngay).
class FakeHandle<V> implements CacheHandle<V> {
  FakeHandle(this._read, this.onChange, this._onCancel);

  final V Function() _read;
  final VoidCallback onChange;
  final void Function(FakeHandle<V>) _onCancel;

  @override
  V get value => _read();

  @override
  bool get loaded => true;

  @override
  Object? get error => null;

  @override
  Future<V> refresh() async => value;

  @override
  void cancel() => _onCancel(this);
}

class FakeScheduleRepository implements ScheduleRepository {
  final _byDay = <String, ScheduleDay>{};
  final _handles = <String, List<FakeHandle<ScheduleDay>>>{};

  /// Lỗi trả cho lần ghi kế tiếp.
  Exception? nextWriteError;
  final calls = <String>[];

  void setDay(String day, ScheduleDay data) {
    _byDay[day] = data;
    for (final h in [...?_handles[day]]) {
      h.onChange();
    }
  }

  @override
  CacheHandle<ScheduleDay> watchDay(String day, VoidCallback onChange) {
    final h = FakeHandle<ScheduleDay>(() => _byDay[day] ?? emptyScheduleDay, onChange, (h) => _handles[day]?.remove(h));
    (_handles[day] ??= []).add(h);
    return h;
  }

  @override
  Future<ScheduleDay> readDay(String day) async => _byDay[day] ?? emptyScheduleDay;

  @override
  Future<Result<void>> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom}) async =>
      _write('add:$productId:$timeOfDay:$servings:$validFrom');

  @override
  Future<Result<void>> updateSchedule(int id, {int? timeOfDay, double? servings, required String today}) async =>
      _write('update:$id:$timeOfDay:$servings:$today');

  @override
  Future<Result<void>> endSchedule(int id, {required String today}) async => _write('end:$id:$today');

  Result<void> _write(String call) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    calls.add(call);
    return const Result.ok(null);
  }

  @override
  Future<void> dispose() async => _handles.clear();
}

class FakeSupplementRepository implements SupplementRepository {
  FakeSupplementRepository([this.catalog = emptySupplementCatalog]);

  SupplementCatalog catalog;

  @override
  CacheHandle<SupplementCatalog> watchCatalog(VoidCallback onChange, {bool includeArchived = false}) =>
      FakeHandle(() => catalog, onChange, (_) {});

  @override
  Future<SupplementCatalog> readCatalog({bool includeArchived = false}) async => catalog;

  @override
  Future<void> dispose() async {}
}
