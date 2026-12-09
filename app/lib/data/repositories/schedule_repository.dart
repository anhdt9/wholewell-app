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
  final dueByDay = [
    for (final day in days)
      (
        day: day,
        due: [
          for (final s in schedules)
            // Lịch không giờ cố định không có giờ để so nên không vào danh sách chưa đánh dấu.
            if (active.contains(s.productId) && s.runsOn(day) && !s.anytime) s,
        ],
      ),
  ].where((d) => d.due.isNotEmpty).toList();
  // Các ngày đọc song song thay vì lần lượt (rà soát sâu 09/12/2026, P2-8).
  final occurrences = await Future.wait([for (final d in dueByDay) journal.occurrencesOn(d.day)]);
  final marked = [
    for (final os in occurrences) {for (final o in os) o.scheduleId},
  ];
  return [
    for (final (i, d) in dueByDay.indexed)
      for (final s in d.due.reversed)
        if (!marked[i].contains(s.id)) (schedule: s, day: d.day),
  ];
}

/// Các thời gian biểu chưa xóa và các lịch bị tắt của chúng (đặc tả timetables).
typedef ScheduleSetsData = ({List<ScheduleSet> sets, List<Schedule> suspended});

const ScheduleSetsData emptyScheduleSets = (sets: [], suspended: []);

Future<ScheduleSetsData> loadScheduleSets(JournalRepository journal, void _) async {
  final (sets, suspended) = await (journal.scheduleSets(), journal.suspendedSchedules()).wait;
  return (sets: sets, suspended: suspended);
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

  /// Nghe các thời gian biểu và lịch bị tắt của chúng.
  CacheHandle<ScheduleSetsData> watchSets(VoidCallback onChange);

  /// Tạo thời gian biểu [name]; [copyFrom]: chép lịch từ một thời gian biểu. Trả mã mới. Tên trống, quá dài, hay trùng
  /// thì trả lỗi (màn kiểm tên trước).
  Future<Result<int>> createSet(String name, {int? copyFrom, required String today});

  Future<Result<void>> renameSet(int id, String name);

  /// Bật hoặc tắt thời gian biểu (tắt: lịch của nó kết thúc từ hôm nay, bật: lập lại).
  Future<Result<void>> setSetEnabled(int id, bool enabled, {required String today});

  /// Xóa thời gian biểu (lịch của nó kết thúc từ hôm nay); trả dữ liệu cho [undoDeleteSet].
  Future<Result<ScheduleSetDeletion>> deleteSet(int id, {required String today});

  Future<Result<void>> undoDeleteSet(ScheduleSetDeletion deletion);

  /// Thêm lịch uống có hiệu lực từ [validFrom] (đến trước [validTo] nếu có). [weekdays]: mặt nạ 7 thứ; [anytime]:
  /// không giờ cố định, [timeOfDay] là giờ nhắc khi [remind] (đặc tả planner, đợt 3).
  ///
  /// Chọn thời gian biểu cho lịch, cùng một giao dịch với lịch mới (lỗi ở bước nào cũng không đổi gì, rà soát
  /// 09/12/2026 mục 9.1): [enableSet] bật [setId] trước (cái đang chạy tắt); [newSetName] tạo thời gian biểu mới, chạy
  /// ngay, rồi đặt lịch vào đó. Hai cách này cần [today].
  Future<Result<void>> addSchedule(
    int productId,
    int timeOfDay,
    double servings, {
    required String validFrom,
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
    int? setId,
    bool enableSet = false,
    String? newSetName,
    String? today,
  });

  /// Lịch một lần: chỉ hiệu lực đúng ngày [day] (đặc tả planner, đợt 2). Trả mã lịch để Hoàn tác bằng [endSchedule].
  Future<Result<int>> addOneTime(int productId, int timeOfDay, double servings, {required String day});

  /// Sửa lịch từ hôm nay (lịch cũ giữ cho các ngày trước; hôm nay đã đánh dấu thì từ ngày mai). Trả dòng mới và ngày
  /// bắt đầu áp dụng.
  ///
  /// Trường không truyền giữ như cũ; [end] không truyền thì giữ ngày kết thúc cũ, `ScheduleEnd(null)` bỏ ngày kết thúc.
  Future<Result<ScheduleChange>> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  });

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
      ),
      _setsCache = TableCache(
        db: db,
        reads: const {JournalTables.scheduleSets, JournalTables.schedules},
        load: loadScheduleSets,
        empty: emptyScheduleSets,
      );

  final JournalDbService _db;
  final TableCache<String, ScheduleDay> _cache;
  final TableCache<String, List<Schedule>> _fromCache;
  final TableCache<String, List<UnmarkedDose>> _unmarkedCache;
  final TableCache<void, ScheduleSetsData> _setsCache;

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
  CacheHandle<ScheduleSetsData> watchSets(VoidCallback onChange) => _setsCache.listen(null, onChange);

  @override
  Future<Result<int>> createSet(String name, {int? copyFrom, required String today}) =>
      writeJournal(_db, (j) => j.createScheduleSet(name, copyFrom: copyFrom, today: today));

  @override
  Future<Result<void>> renameSet(int id, String name) => writeJournal(_db, (j) => j.renameScheduleSet(id, name));

  @override
  Future<Result<void>> setSetEnabled(int id, bool enabled, {required String today}) =>
      writeJournal(_db, (j) => j.setScheduleSetEnabled(id, enabled, today: today));

  @override
  Future<Result<ScheduleSetDeletion>> deleteSet(int id, {required String today}) =>
      writeJournal(_db, (j) => j.deleteScheduleSet(id, today: today));

  @override
  Future<Result<void>> undoDeleteSet(ScheduleSetDeletion deletion) =>
      writeJournal(_db, (j) => j.undoDeleteScheduleSet(deletion));

  @override
  Future<Result<void>> addSchedule(
    int productId,
    int timeOfDay,
    double servings, {
    required String validFrom,
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
    int? setId,
    bool enableSet = false,
    String? newSetName,
    String? today,
  }) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      var set = setId;
      if (newSetName != null) {
        set = await j.createScheduleSet(newSetName, today: today!);
      } else if (enableSet && setId != null) {
        await j.setScheduleSetEnabled(setId, true, today: today!);
      }
      await j.addSchedule(
        productId,
        timeOfDay,
        servings,
        validFrom: validFrom,
        validTo: validTo,
        weekdays: weekdays,
        anytime: anytime,
        remind: remind,
        setId: set,
      );
    }),
  );

  @override
  Future<Result<int>> addOneTime(int productId, int timeOfDay, double servings, {required String day}) =>
      writeJournal(_db, (j) => j.addSchedule(productId, timeOfDay, servings, validFrom: day, validTo: nextDay(day)));

  @override
  Future<Result<ScheduleChange>> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  }) => writeJournal(
    _db,
    (j) => j.updateSchedule(
      id,
      timeOfDay: timeOfDay,
      servings: servings,
      weekdays: weekdays,
      anytime: anytime,
      remind: remind,
      end: end,
      today: today,
    ),
  );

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
          case ReviseSchedule(:final schedule, :final timeOfDay, :final servings, :final weekdays):
            final change = await j.updateSchedule(
              schedule.id,
              timeOfDay: timeOfDay,
              servings: servings,
              weekdays: weekdays,
              today: today,
            );
            if (after(change.effectiveFrom)) later++;
          case StartSchedule(
            :final productId,
            :final timeOfDay,
            :final servings,
            :final validFrom,
            :final validTo,
            :final weekdays,
            :final anytime,
            :final remind,
            :final setId,
          ):
            await j.addSchedule(
              productId,
              timeOfDay,
              servings,
              validFrom: validFrom,
              validTo: validTo,
              weekdays: weekdays,
              anytime: anytime,
              remind: remind,
              setId: setId,
            );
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
    await _setsCache.dispose();
  }
}
