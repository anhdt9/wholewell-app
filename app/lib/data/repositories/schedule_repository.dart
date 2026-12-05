/// Lịch uống và trạng thái từng lần theo lịch của một ngày (ADR 0015, PR 5a-3b).
///
/// Cache theo ngày: ngày đang xem (ViewModel nghe), hôm nay và hôm qua thật (`AppCoordinator` nghe cho nhắc giờ).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/models/dose_link.dart';
import '../../domain/models/schedule_edit.dart';
import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

export '../../domain/models/dose_link.dart' show UnmarkedDose;
export '../../domain/models/schedule_edit.dart';

/// Số ngày trước hôm nay còn đánh dấu bù được (quy tắc của app, đặc tả planner đợt 0).
const unmarkedDays = 7;

/// Lần theo lịch của [unmarkedDays] ngày trước [today] chưa đánh dấu, của sản phẩm chưa ẩn; mới nhất trước.
Future<List<UnmarkedDose>> loadUnmarkedDoses(JournalRepository journal, String today) async {
  final t = DateTime.parse(today);
  final days = [for (var i = 1; i <= unmarkedDays; i++) dayKey(DateTime(t.year, t.month, t.day - i, 12))];
  final (schedules, products) = await (journal.schedulesFrom(days.last), journal.listProducts()).wait;
  final active = {for (final p in products) p.product.id};
  final out = <UnmarkedDose>[];
  for (final day in days) {
    final due = [
      for (final s in schedules)
        if (active.contains(s.productId) && s.validFrom.compareTo(day) <= 0 && scheduleNotEnded(s, day)) s,
    ];
    if (due.isEmpty) continue;
    final marked = {for (final o in await journal.occurrencesOn(day)) o.scheduleId};
    out.addAll([
      for (final s in due.reversed)
        if (!marked.contains(s.id)) (schedule: s, day: day),
    ]);
  }
  return out;
}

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

  /// Nghe mọi lịch chưa kết thúc tính tới [day], gồm lịch bắt đầu sau [day] (nhắc giờ ở phần native).
  CacheHandle<List<Schedule>> watchFrom(String day, VoidCallback onChange);

  /// Nghe các lần theo lịch trong [unmarkedDays] ngày trước [today] chưa đánh dấu ([loadUnmarkedDoses]).
  CacheHandle<List<UnmarkedDose>> watchUnmarked(String today, VoidCallback onChange);

  /// Thêm lịch uống có hiệu lực từ [validFrom].
  Future<Result<void>> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom});

  /// Lịch một lần: chỉ hiệu lực đúng ngày [day] (đặc tả planner, đợt 2). Trả mã lịch để Hoàn tác bằng [endSchedule].
  Future<Result<int>> addOneTime(int productId, int timeOfDay, double servings, {required String day});

  /// Sửa lịch từ hôm nay (lịch cũ giữ cho các ngày trước; hôm nay đã đánh dấu thì từ ngày mai). Trả dòng mới và ngày
  /// bắt đầu áp dụng.
  Future<Result<ScheduleChange>> updateSchedule(int id, {int? timeOfDay, double? servings, required String today});

  /// Kết thúc lịch từ hôm nay (lịch sử đã uống giữ nguyên; hôm nay đã đánh dấu thì từ ngày mai). Trả ngày lịch hết
  /// hiệu lực.
  Future<Result<String>> endSchedule(int id, {required String today});

  /// Ghi cả danh sách [edits] trong một giao dịch (được hết hoặc không lưu gì). Trả số thay đổi chỉ có hiệu lực từ
  /// ngày sau [today]; bỏ một lịch chưa bắt đầu thì không tính.
  Future<Result<int>> applyEdits(List<ScheduleEdit> edits, {required String today});

  /// Bỏ qua một lần theo lịch (lần đã uống thì không bỏ qua được).
  Future<Result<void>> skipOccurrence(OccurrenceRef occurrence);

  /// Hủy đánh dấu của một lần theo lịch.
  Future<Result<void>> clearOccurrence(OccurrenceRef occurrence);

  Future<void> dispose();
}

class CachedScheduleRepository implements ScheduleRepository {
  CachedScheduleRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(db: db, reads: ScheduleRepository.reads, load: loadScheduleDay, empty: emptyScheduleDay),
      _fromCache = TableCache(
        db: db,
        reads: const {JournalTables.schedules},
        load: (j, day) => j.schedulesFrom(day),
        empty: const [],
      ),
      _unmarkedCache = TableCache(
        db: db,
        reads: const {JournalTables.schedules, JournalTables.doseOccurrences, JournalTables.products},
        load: loadUnmarkedDoses,
        empty: const [],
      );

  final JournalDbService _db;
  final TableCache<String, ScheduleDay> _cache;
  final TableCache<String, List<Schedule>> _fromCache;
  final TableCache<String, List<UnmarkedDose>> _unmarkedCache;

  @override
  CacheHandle<ScheduleDay> watchDay(String day, VoidCallback onChange) => _cache.listen(day, onChange);

  @override
  Future<ScheduleDay> readDay(String day) => _cache.read(day);

  @override
  CacheHandle<List<Schedule>> watchFrom(String day, VoidCallback onChange) => _fromCache.listen(day, onChange);

  @override
  CacheHandle<List<UnmarkedDose>> watchUnmarked(String today, VoidCallback onChange) =>
      _unmarkedCache.listen(today, onChange);

  @override
  Future<Result<void>> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom}) =>
      writeJournal(_db, (j) => j.addSchedule(productId, timeOfDay, servings, validFrom: validFrom));

  @override
  Future<Result<int>> addOneTime(int productId, int timeOfDay, double servings, {required String day}) =>
      writeJournal(_db, (j) => j.addSchedule(productId, timeOfDay, servings, validFrom: day, validTo: nextDay(day)));

  @override
  Future<Result<ScheduleChange>> updateSchedule(int id, {int? timeOfDay, double? servings, required String today}) =>
      writeJournal(_db, (j) => j.updateSchedule(id, timeOfDay: timeOfDay, servings: servings, today: today));

  @override
  Future<Result<String>> endSchedule(int id, {required String today}) =>
      writeJournal(_db, (j) => j.endSchedule(id, today: today));

  @override
  Future<Result<int>> applyEdits(List<ScheduleEdit> edits, {required String today}) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      bool after(String day) => day.compareTo(today) > 0;
      var later = 0;
      for (final edit in edits) {
        switch (edit) {
          case StopSchedule(:final schedule):
            final to = await j.endSchedule(schedule.id, today: today);
            if (!after(schedule.validFrom) && after(to)) later++;
          case ReviseSchedule(:final schedule, :final timeOfDay, :final servings):
            final change = await j.updateSchedule(schedule.id, timeOfDay: timeOfDay, servings: servings, today: today);
            if (after(change.effectiveFrom)) later++;
          case StartSchedule(:final productId, :final timeOfDay, :final servings, :final validFrom):
            await j.addSchedule(productId, timeOfDay, servings, validFrom: validFrom);
            if (after(validFrom)) later++;
        }
      }
      return later;
    }),
  );

  @override
  Future<Result<void>> skipOccurrence(OccurrenceRef occurrence) =>
      writeJournal(_db, (j) => j.skipOccurrence(occurrence));

  @override
  Future<Result<void>> clearOccurrence(OccurrenceRef occurrence) =>
      writeJournal(_db, (j) => j.clearOccurrence(occurrence));

  @override
  Future<void> dispose() async {
    await _cache.dispose();
    await _fromCache.dispose();
    await _unmarkedCache.dispose();
  }
}
