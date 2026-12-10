/// Thời gian biểu uống nước (đặc tả water-schedule): thời gian biểu và dấu của một ngày, các thao tác ghi.
///
/// Cache theo ngày (ADR 0015): màn thời gian biểu và thẻ Nước nghe hôm nay; nhắc giờ (PR 3) nghe hôm nay và hôm qua.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';
import 'journal_write.dart';
import 'table_cache.dart';

/// Thời gian biểu uống nước (null: chưa tạo) và dấu của các giờ trong một ngày.
typedef WaterScheduleDay = ({WaterSchedule? schedule, List<WaterOccurrence> occurrences});

const WaterScheduleDay emptyWaterScheduleDay = (schedule: null, occurrences: []);

Future<WaterScheduleDay> loadWaterScheduleDay(JournalRepository journal, String day) async {
  final (schedule, occurrences) = await (journal.waterSchedule(), journal.waterOccurrencesOn(day)).wait;
  return (schedule: schedule, occurrences: occurrences);
}

abstract interface class WaterScheduleRepository {
  /// Bảng mà [watchDay] đọc.
  static const reads = {JournalTables.waterSchedule, JournalTables.waterSlots, JournalTables.waterOccurrences};

  /// Nghe thời gian biểu và dấu của [day] (`YYYY-MM-DD`).
  CacheHandle<WaterScheduleDay> watchDay(String day, VoidCallback onChange);

  /// Tạo thời gian biểu, đang bật (Tạo nhanh hay Thêm từng giờ). Giờ đã qua lúc [now] tính từ ngày mai.
  Future<Result<void>> create(List<WaterSlotInput> slots, {required DateTime now});

  /// Tạo lại nhanh: thay mọi giờ, giữ công tắc; dấu cũ mất, nước đã ghi giữ.
  Future<Result<void>> replaceSlots(List<WaterSlotInput> slots, {required DateTime now});

  /// Bật hoặc tắt; bật thì giờ đã qua chưa đánh dấu tính từ ngày mai.
  Future<Result<void>> setEnabled(bool enabled, {required DateTime now});

  /// Thêm một giờ; trả mã.
  Future<Result<int>> addSlot(int timeOfDay, double ml, {required DateTime now});

  Future<Result<void>> updateSlot(int id, {required int timeOfDay, required double ml, required DateTime now});

  /// Bỏ một giờ cùng dấu của nó.
  Future<Result<void>> removeSlot(int id);

  /// Xóa thời gian biểu; kết quả là dữ liệu cho [undoDelete] (null khi chưa có).
  Future<Result<WaterScheduleDeletion?>> delete();

  Future<Result<void>> undoDelete(WaterScheduleDeletion deletion);

  /// Ghi lượng của giờ [slotId] cho ngày [day] lúc [at] (lần nước và dấu đã uống); kết quả là mã lần nước để Hoàn tác,
  /// null khi giờ đó đã đánh dấu đã uống (không ghi thêm).
  Future<Result<int?>> logSlot(int slotId, {required String day, required DateTime at});

  /// Bỏ qua giờ [slotId] của [day].
  Future<Result<void>> skip(int slotId, String day);

  /// Hủy bỏ qua giờ [slotId] của [day].
  Future<Result<void>> clearSkip(int slotId, String day);

  Future<void> dispose();
}

class CachedWaterScheduleRepository implements WaterScheduleRepository {
  CachedWaterScheduleRepository(JournalDbService db)
    : _db = db,
      _cache = TableCache(
        db: db,
        reads: WaterScheduleRepository.reads,
        load: loadWaterScheduleDay,
        empty: emptyWaterScheduleDay,
      );

  final JournalDbService _db;
  final TableCache<String, WaterScheduleDay> _cache;

  /// Ghi qua nhật ký. Sai quy tắc của thời gian biểu (đã có hay chưa có, trùng giờ, đủ 24 giờ, giờ không còn, giờ hay
  /// lượng sai) trả lỗi thay vì ném, để màn báo "Chưa lưu được" như lỗi ghi khác; màn kiểm trước các lỗi người dùng gõ.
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
  CacheHandle<WaterScheduleDay> watchDay(String day, VoidCallback onChange) => _cache.listen(day, onChange);

  @override
  Future<Result<void>> create(List<WaterSlotInput> slots, {required DateTime now}) =>
      _write((j) => j.createWaterSchedule(slots, now: now));

  @override
  Future<Result<void>> replaceSlots(List<WaterSlotInput> slots, {required DateTime now}) =>
      _write((j) => j.replaceWaterSlots(slots, now: now));

  @override
  Future<Result<void>> setEnabled(bool enabled, {required DateTime now}) =>
      _write((j) => j.setWaterScheduleEnabled(enabled, now: now));

  @override
  Future<Result<int>> addSlot(int timeOfDay, double ml, {required DateTime now}) =>
      _write((j) => j.addWaterSlot(timeOfDay, ml, now: now));

  @override
  Future<Result<void>> updateSlot(int id, {required int timeOfDay, required double ml, required DateTime now}) =>
      _write((j) => j.updateWaterSlot(id, timeOfDay: timeOfDay, ml: ml, now: now));

  @override
  Future<Result<void>> removeSlot(int id) => _write((j) => j.removeWaterSlot(id));

  @override
  Future<Result<WaterScheduleDeletion?>> delete() => _write((j) => j.deleteWaterSchedule());

  @override
  Future<Result<void>> undoDelete(WaterScheduleDeletion deletion) => _write((j) => j.undoDeleteWaterSchedule(deletion));

  @override
  Future<Result<int?>> logSlot(int slotId, {required String day, required DateTime at}) =>
      _write((j) => j.logScheduledWater(slotId, day: day, at: at));

  @override
  Future<Result<void>> skip(int slotId, String day) => _write((j) => j.skipWaterSlot(slotId, day));

  @override
  Future<Result<void>> clearSkip(int slotId, String day) => _write((j) => j.clearWaterSkip(slotId, day));

  @override
  Future<void> dispose() => _cache.dispose();
}
