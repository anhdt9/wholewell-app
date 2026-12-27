/// Bản giả của `ActivityRepository`: giữ hoạt động tự thêm trong bộ nhớ, ghi lỗi theo ý test.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/activity_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';
import 'package:wholewell/domain/models/journal_entry_ref.dart';

class FakeActivityRepository implements ActivityRepository {
  FakeActivityRepository([List<CustomActivity> initial = const []]) : _items = [...initial];

  List<CustomActivity> _items;
  final _handles = <_FakeHandle>[];

  /// Lỗi trả cho lần ghi kế tiếp (null: ghi được).
  Exception? nextWriteError;

  List<CustomActivity> get items => _items;

  set items(List<CustomActivity> v) {
    _items = v;
    for (final h in _handles.toList()) {
      h.onChange();
    }
  }

  Result<T> _write<T>(T Function() write) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    return Result.ok(write());
  }

  CustomActivity _of(int id, CustomActivityInput input, {bool archived = false}) => CustomActivity(
    id: id,
    name: input.name.trim(),
    kcalPerHour: input.kcalPerHour,
    intensity: input.intensity,
    muscleStrengthening: input.muscleStrengthening,
    aerobic: input.aerobic,
    archived: archived,
  );

  void _set(int id, CustomActivity Function(CustomActivity a) change) =>
      items = [for (final a in _items) a.id == id ? change(a) : a];

  @override
  CacheHandle<List<CustomActivity>> watchCustom(VoidCallback onChange) {
    final h = _FakeHandle(this, onChange);
    _handles.add(h);
    return h;
  }

  @override
  Future<Result<int>> add(CustomActivityInput input) async => _write(() {
    final id = _items.fold(0, (m, a) => a.id > m ? a.id : m) + 1;
    items = [..._items, _of(id, input)];
    return id;
  });

  @override
  Future<Result<void>> update(int id, CustomActivityInput input) async =>
      _write(() => _set(id, (a) => _of(id, input, archived: a.archived)));

  @override
  Future<Result<Undoable>> delete(int id) async => _write(() {
    _set(id, (a) => _archived(a, true));
    return _Undo(this, id);
  });

  CustomActivity _archived(CustomActivity a, bool archived) => CustomActivity(
    id: a.id,
    name: a.name,
    kcalPerHour: a.kcalPerHour,
    intensity: a.intensity,
    muscleStrengthening: a.muscleStrengthening,
    aerobic: a.aerobic,
    archived: archived,
  );

  @override
  Future<void> dispose() async {}
}

class _Undo implements Undoable {
  _Undo(this._repo, this._id);

  final FakeActivityRepository _repo;
  final int _id;

  @override
  Future<Result<void>> undo() async => _repo._write(() => _repo._set(_id, (a) => _repo._archived(a, false)));
}

class _FakeHandle implements CacheHandle<List<CustomActivity>> {
  _FakeHandle(this._repo, this.onChange);

  final FakeActivityRepository _repo;
  final VoidCallback onChange;

  @override
  List<CustomActivity> get value => _repo._items;

  @override
  bool get loaded => true;

  @override
  Object? get error => null;

  @override
  Future<List<CustomActivity>> refresh() async => _repo._items;

  @override
  void cancel() => _repo._handles.remove(this);
}
