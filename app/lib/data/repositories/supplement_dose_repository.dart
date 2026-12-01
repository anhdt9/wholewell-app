/// Ghi, sửa lần uống bổ sung kèm phản hồi (giới hạn an toàn, thiếu kho) (PR 6.6b, 6.7d).
///
/// Bản thật `JournalSupplementDoseRepository` (PR 6.9a).
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/dose_lines.dart';
import '../../domain/models/dose_log_outcome.dart';
import '../../domain/models/food_log_feedback.dart';
import '../services/journal_db_service.dart';
import 'day_journal_data.dart';
import 'ul_seen_store.dart';

export '../../domain/models/dose_log_outcome.dart';
export '../../domain/models/food_log_feedback.dart';

abstract interface class SupplementDoseRepository {
  /// Ghi lần uống theo [schedule] của ngày [scheduleDay] lúc [at]. [asExtra]: lần uống thêm, không gắn với lịch.
  /// [expiredBoxes]: cách trừ kho khi chỉ còn hộp hết hạn. null khi sản phẩm không còn.
  Future<Result<DoseLogOutcome?>> recordScheduledDose({
    required Schedule schedule,
    required String scheduleDay,
    required DateTime at,
    bool asExtra = false,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
  });

  /// Ghi lần uống tay: của sản phẩm [productId] (tự gắn với lần theo lịch chưa đánh dấu gần giờ đó) hoặc ghi một lần
  /// ([productId] null). [summaryLabel]: tên hiện trong phản hồi.
  Future<Result<DoseLogOutcome>> recordDose({
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  });

  /// Sửa lần uống [doseId] (giờ, số khẩu phần, dòng chất); gắn lại với lần theo lịch theo giờ mới.
  Future<Result<DoseLogOutcome>> updateDose({
    required int doseId,
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  });

  /// Xem trước (không ghi gì): cờ vượt giới hạn an toàn trong ngày của [at] nếu thêm lần uống [lines], bỏ lần uống
  /// [replacingDoseId] đang sửa. Chỉ trả cờ của chất mà [lines] góp vào (đặc tả alerts-improve-1, mục B). Rỗng khi
  /// chưa có hồ sơ.
  Future<Result<List<UlFlag>>> previewUl({required DateTime at, required List<IntakeLine> lines, int? replacingDoseId});
}

/// Bản thật (PR 6.9a): ghi qua [JournalDbService]; tự gắn lần uống tay với lần theo lịch chưa đánh dấu trong khung
/// ±2 giờ (xét cả ngày trước); phản hồi so báo cáo của ngày được ghi trước và sau lần ghi.
class JournalSupplementDoseRepository implements SupplementDoseRepository {
  JournalSupplementDoseRepository({required JournalDbService db, required this.pack}) : _db = db;

  final JournalDbService _db;
  final ReferencePack pack;

  static const _failed = DoseLogged(FoodLogFeedback(summaryText: 'Không lưu được.', failed: true));
  static const _full = DoseLogged(
    FoodLogFeedback(summaryText: 'Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ.', failed: true),
  );

  @override
  Future<Result<DoseLogOutcome?>> recordScheduledDose({
    required Schedule schedule,
    required String scheduleDay,
    required DateTime at,
    bool asExtra = false,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
  }) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(null);
    final ProductDetail detail;
    try {
      detail = await j.productDetail(schedule.productId);
    } on Object {
      return const Result.ok(null);
    }
    final hhmm =
        '${(schedule.timeOfDay ~/ 60).toString().padLeft(2, '0')}:${(schedule.timeOfDay % 60).toString().padLeft(2, '0')}';
    return Result.ok(
      await _record(
        productId: detail.product.id,
        name: detail.product.name,
        servings: schedule.servings,
        at: at,
        lines: doseLinesFromIngredients(pack, detail.ingredients, schedule.servings),
        expiredBoxes: expiredBoxes,
        occurrence: asExtra ? null : OccurrenceRef(schedule.id, scheduleDay),
        autoMatch: !asExtra,
        summaryLabel: asExtra ? 'lần uống thêm' : 'lần uống $hhmm theo lịch',
      ),
    );
  }

  @override
  Future<Result<DoseLogOutcome>> recordDose({
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  }) async => Result.ok(
    await _record(
      productId: productId,
      name: name,
      servings: servings,
      at: at,
      lines: lines,
      expiredBoxes: expiredBoxes,
      occurrence: null,
      autoMatch: true,
      summaryLabel: summaryLabel,
    ),
  );

  Future<DoseLogOutcome> _record({
    required int? productId,
    required String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    required ExpiredBoxChoice expiredBoxes,
    required OccurrenceRef? occurrence,
    required bool autoMatch,
    required String summaryLabel,
  }) async {
    final j = _db.journal;
    if (j == null) return _failed;
    try {
      var occ = occurrence;
      if (occ == null && autoMatch && productId != null) {
        final match = await _unmarkedWindowMatch(j, productId: productId, at: at);
        if (match != null) occ = OccurrenceRef(match.scheduleId, match.day);
      }
      final before = await readDayReport(j, pack, at);
      final res = await j.recordDose(
        DoseInput(
          at: at,
          productId: productId,
          name: name,
          kind: occ != null ? DoseKind.scheduled : (productId == null ? DoseKind.oneOff : DoseKind.extra),
          servings: servings,
          packVersion: pack.version,
          lines: lines,
          expiredBoxes: expiredBoxes,
          occurrence: occ,
        ),
      );
      if (res is NeedsExpiredChoice) return const DoseNeedsExpiredChoice();
      final recorded = res as DoseRecorded;
      final fb = _feedback(
        doseId: recorded.id,
        shortfall: recorded.shortfall,
        productId: productId,
        summaryLabel: summaryLabel,
        before: before,
        after: await readDayReport(j, pack, at),
      );
      // Bảng phản hồi báo chất mới vượt: tính là đã đọc (alerts-improve-1, mục D).
      await markNewUlFlagsSeen(j, at, fb.newUlFlags);
      return DoseLogged(fb);
    } on StorageFullException {
      return _full;
    } on JournalStorageException {
      return _failed;
    }
  }

  @override
  Future<Result<DoseLogOutcome>> updateDose({
    required int doseId,
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
  }) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(_failed);
    try {
      final before = await readDayReport(j, pack, at);
      final res = await j.updateDose(
        UpdateDoseInput(
          doseId: doseId,
          name: name,
          servings: servings,
          at: at,
          packVersion: pack.version,
          lines: lines,
          expiredBoxes: expiredBoxes,
        ),
      );
      if (res is NeedsExpiredChoice) return const Result.ok(DoseNeedsExpiredChoice());
      if (productId != null) {
        final match = await _unmarkedWindowMatch(j, productId: productId, at: at, ignoringDoseId: doseId);
        await j.relinkDoseOccurrence(doseId, match == null ? null : OccurrenceRef(match.scheduleId, match.day));
      }
      final recorded = res as DoseRecorded;
      final fb = _feedback(
        doseId: recorded.id,
        shortfall: recorded.shortfall,
        productId: productId,
        summaryLabel: summaryLabel,
        before: before,
        after: await readDayReport(j, pack, at),
      );
      await markNewUlFlagsSeen(j, at, fb.newUlFlags);
      return Result.ok(DoseLogged(fb));
    } on StorageFullException {
      return const Result.ok(_full);
    } on JournalStorageException {
      return const Result.ok(_failed);
    }
  }

  @override
  Future<Result<List<UlFlag>>> previewUl({
    required DateTime at,
    required List<IntakeLine> lines,
    int? replacingDoseId,
  }) async {
    final j = _db.journal;
    if (j == null || lines.isEmpty) return const Result.ok([]);
    try {
      final profile = await j.loadProfile();
      if (profile == null) return const Result.ok([]);
      final data = await loadDayJournalData(j, at);
      final items = intakeItemsFor(data.foods, [
        for (final d in data.doses)
          if (d.id != replacingDoseId) d,
      ]);
      return Result.ok(ulPreviewFlags(pack, profile, items, at: at, lines: lines));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  /// Lần theo lịch chưa đánh dấu (của [productId]) gần [at] nhất trong khung giờ, xét cả ngày trước.
  static Future<ScheduleMatch?> _unmarkedWindowMatch(
    JournalRepository j, {
    required int productId,
    required DateTime at,
    int? ignoringDoseId,
  }) async {
    final day = dayKey(at);
    final prev = dayKey(at.subtract(const Duration(days: 1)));
    final (sToday, sPrev, oToday, oPrev) = await (
      j.schedulesOn(day),
      j.schedulesOn(prev),
      j.occurrencesOn(day),
      j.occurrencesOn(prev),
    ).wait;
    Set<int> marked(List<Occurrence> os) => {
      for (final o in os)
        if (ignoringDoseId == null || o.doseEntryId != ignoringDoseId) o.scheduleId,
    };
    final markedToday = marked(oToday);
    final markedPrev = marked(oPrev);
    return matchDoseToScheduleWindow(at, productId, [
      for (final s in sPrev)
        if (!markedPrev.contains(s.id))
          ScheduleCandidate(scheduleId: s.id, productId: s.productId, day: prev, timeOfDay: s.timeOfDay),
      for (final s in sToday)
        if (!markedToday.contains(s.id))
          ScheduleCandidate(scheduleId: s.id, productId: s.productId, day: day, timeOfDay: s.timeOfDay),
    ]);
  }

  FoodLogFeedback _feedback({
    required int doseId,
    required double shortfall,
    required int? productId,
    required String summaryLabel,
    required DailyReport? before,
    required DailyReport? after,
  }) {
    final beforeKeys = {for (final f in before?.ulFlags ?? const <UlFlag>[]) (f.nutrientId, f.kind)};
    final newFlags = [
      for (final f in after?.ulFlags ?? const <UlFlag>[])
        if (!beforeKeys.contains((f.nutrientId, f.kind))) f,
    ];
    final stillOver = <String>[
      if (newFlags.isEmpty && after != null)
        for (final f in after.ulFlags) 'Đã vượt giới hạn ${pack.nutrients[f.nutrientId]?.nameVi ?? f.nutrientId}',
    ];
    return FoodLogFeedback(
      savedDoseId: doseId,
      stockShortfall: shortfall,
      shortfallProductId: shortfall > 0 ? productId : null,
      summaryText: shortfall > 0 && newFlags.isEmpty ? 'Đã ghi $summaryLabel · Kho đã hết' : 'Đã ghi $summaryLabel',
      newUlFlags: newFlags,
      stillOverUlLines: stillOver,
    );
  }
}

/// Cờ vượt giới hạn trong ngày (`checkUlDay` của engine) khi thêm lần uống [lines] vào [dayItems]; chỉ giữ cờ của
/// chất mà [lines] góp vào theo đúng phạm vi giới hạn (`lineCountsTowardUl`).
List<UlFlag> ulPreviewFlags(
  ReferencePack pack,
  Profile profile,
  List<IntakeItem> dayItems, {
  required DateTime at,
  required List<IntakeLine> lines,
}) {
  final bySource = <IntakeSource, List<IntakeLine>>{};
  for (final l in lines) {
    (bySource[l.source] ??= []).add(l);
  }
  final added = [
    for (final e in bySource.entries) itemFromLines(label: 'preview', source: e.key, lines: e.value, at: at),
  ];
  return [
    for (final f in checkUlDay(pack, profile, [...dayItems, ...added]))
      if (pack.nutrients[f.nutrientId] case final def?
          when lines.any((l) => lineCountsTowardUl(def, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts)))
        f,
  ];
}
