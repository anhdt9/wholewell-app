/// Dữ liệu ghi theo ngày: món, lần uống, nước, buổi tập của một ngày và cửa sổ 7 ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày (`TableCache`): ViewModel hoặc use case đọc ngày từ `ViewedDayRepository` rồi truyền vào. Nước có
/// cache riêng chỉ đọc bảng nước (PR 7): ghi nước không đọc lại phần còn lại, nên màn không tính lại báo cáo ngày.
library;

export '../../domain/models/journal_entry_ref.dart';
export 'day_journal_data.dart' show DayJournalData, loadDayJournalData;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/models/journal_entry_ref.dart';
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

  /// Xóa có Hoàn tác (đặc tả audit-decisions-2026-12, T2): ẩn [ref] ngay khỏi mọi màn đọc nhật ký ngày; xóa thật khi
  /// gọi `commit` của mục trả về (hoặc [commitPendingDeletes]), hiện lại khi `undo`.
  PendingDelete deleteSoon(JournalEntryRef ref);

  /// Xóa thật mọi mục đang chờ (app vào nền).
  Future<void> commitPendingDeletes();

  /// Xóa một lần uống bổ sung (kèm dòng chất và phần đã trừ kho).
  Future<Result<void>> deleteDose(int id);

  /// Xóa cả nhóm lần uống trong một giao dịch (Hoàn tác khi ghi cả khung giờ, đặc tả audit-ux-2026-12, mục A).
  Future<Result<void>> deleteDoses(List<int> ids);

  /// Bản chụp lần uống [id] trước khi sửa, để Hoàn tác trả lại đúng như cũ (rà soát logic 03/12/2026, mục 2); null khi
  /// không còn hay không đọc được.
  Future<DoseSnapshot?> doseSnapshot(int id);

  /// Trả lần uống về [snapshot]: giờ, khẩu phần, dòng chất, lần theo lịch, phần trừ từng hộp.
  Future<Result<void>> restoreDose(DoseSnapshot snapshot);

  /// Xóa một buổi tập.
  Future<Result<void>> deleteWorkout(int id);

  /// Ghi một lần uống nước; trả mã của nó (để hoàn tác).
  Future<Result<int>> addWater(DateTime at, double ml);

  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml});

  Future<Result<void>> deleteWater(int id);

  /// Số ngày khác nhau có mục nhật ký, tối đa [atMost] (nhắc sao lưu, đặc tả audit-decisions-2026-12, T1).
  Future<int> entryDayCount({int atMost = 3});

  /// Lượng nước của lần ghi gần nhất (đọc một lần); null khi chưa ghi lần nào.
  Future<Result<double?>> lastWaterMl();

  /// Ghi một buổi tập bắt đầu lúc [startAt].
  Future<Result<void>> addWorkout(DateTime startAt, WorkoutEntry workout);

  Future<Result<void>> updateWorkout(int id, DateTime startAt, WorkoutEntry workout);

  Future<void> dispose();
}

/// Một mục đang chờ xóa: [undo] hiện lại, [commit] xóa thật (gọi lần hai không làm gì).
class PendingDelete implements UndoableDelete {
  PendingDelete(this.ref, {required void Function() onUndo, required Future<Result<void>> Function() onCommit})
    : _onUndo = onUndo,
      _onCommit = onCommit;

  @override
  final JournalEntryRef ref;
  final void Function() _onUndo;
  final Future<Result<void>> Function() _onCommit;
  bool _done = false;

  bool get done => _done;

  @override
  void undo() {
    if (_done) return;
    _done = true;
    _onUndo();
  }

  @override
  Future<Result<void>> commit() {
    if (_done) return Future.value(const Result.ok(null));
    _done = true;
    return _onCommit();
  }
}

class CachedJournalDayRepository implements JournalDayRepository {
  CachedJournalDayRepository(JournalDbService db) : _db = db {
    _cache = TableCache(
      db: db,
      reads: JournalDayRepository.reads,
      load: (j, day) => loadDayJournalData(j, day, hidden: _hidden.contains),
      empty: DayJournalData.empty,
    );
    _water = TableCache(
      db: db,
      reads: JournalDayRepository.waterReads,
      load: (j, day) async => [
        for (final w in await j.waterOn(dayKey(day)))
          if (!_hidden.contains((kind: JournalEntryKind.water, id: w.id))) w,
      ],
      empty: const [],
    );
  }

  final JournalDbService _db;
  late final TableCache<DateTime, DayJournalData> _cache;
  late final TableCache<DateTime, List<WaterRecord>> _water;

  /// Mục đang chờ xóa (ẩn khỏi cache) và mục chờ của từng mục.
  final _hidden = <JournalEntryRef>{};
  final _pending = <JournalEntryRef, PendingDelete>{};

  void _reload(JournalEntryRef ref) => (ref.kind == JournalEntryKind.water ? _water : _cache).invalidateAll();

  @override
  PendingDelete deleteSoon(JournalEntryRef ref) {
    _pending.remove(ref)?.undo();
    _hidden.add(ref);
    _reload(ref);
    late final PendingDelete pending;
    pending = PendingDelete(
      ref,
      onUndo: () {
        _pending.remove(ref);
        _hidden.remove(ref);
        _reload(ref);
      },
      onCommit: () async {
        _pending.remove(ref);
        final r = await writeJournal(_db, (j) => _deleteNow(j, ref));
        // Xóa được: CSDL không còn mục, bỏ khỏi danh sách ẩn. Hỏng: hiện lại.
        _hidden.remove(ref);
        if (r is Err) _reload(ref);
        return r;
      },
    );
    _pending[ref] = pending;
    return pending;
  }

  static Future<void> _deleteNow(JournalRepository j, JournalEntryRef ref) => switch (ref.kind) {
    JournalEntryKind.food => j.deleteFood(ref.id),
    JournalEntryKind.dose => j.deleteDose(ref.id),
    JournalEntryKind.water => j.deleteWater(ref.id),
    JournalEntryKind.workout => j.deleteWorkout(ref.id),
  };

  @override
  Future<void> commitPendingDeletes() async {
    for (final p in _pending.values.toList()) {
      await p.commit();
    }
  }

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
  Future<Result<void>> deleteWorkout(int id) => writeJournal(_db, (j) => j.deleteWorkout(id));

  @override
  Future<Result<int>> addWater(DateTime at, double ml) => writeJournal(_db, (j) => j.addWater(at, ml));

  @override
  Future<Result<void>> updateWater(int id, {required DateTime at, required double ml}) =>
      writeJournal(_db, (j) => j.updateWater(id, at: at, ml: ml));

  @override
  Future<Result<void>> deleteWater(int id) => writeJournal(_db, (j) => j.deleteWater(id));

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
