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

  /// Ghi cả nhóm lần uống theo lịch ([items], cùng giờ [at]) trong một giao dịch: một lần hỏng thì không lần nào được
  /// ghi. Có sản phẩm chỉ còn hộp hết hạn mà [expiredBoxes] là `ask` thì trả `DoseNeedsExpiredChoice`, không ghi gì.
  /// Phản hồi chung: so báo cáo trước và sau một lần (đặc tả audit-ux-2026-12, mục A). null khi sản phẩm không còn.
  /// [feedbackShown] false khi không hiện bảng phản hồi (ghi từ thông báo): chất mới vượt vẫn là chưa đọc
  /// (alerts-improve-1, mục D).
  Future<Result<DoseLogOutcome?>> recordScheduledDoses({
    required List<({Schedule schedule, String day})> items,
    required DateTime at,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    bool feedbackShown = true,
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

  static const _failed = DoseLogged(FoodLogFeedback(summary: SaveFailedSummary(), failed: true));
  static const _full = DoseLogged(FoodLogFeedback(summary: StorageFullSummary(), failed: true));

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
        summary: (outOfStock) => ScheduledLoggedSummary(asExtra ? null : schedule.timeOfDay, outOfStock: outOfStock),
      ),
    );
  }

  @override
  Future<Result<DoseLogOutcome?>> recordScheduledDoses({
    required List<({Schedule schedule, String day})> items,
    required DateTime at,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    bool feedbackShown = true,
  }) async {
    final j = _db.journal;
    if (j == null || items.isEmpty) return const Result.ok(null);
    final details = <int, ProductDetail>{};
    for (final it in items) {
      final pid = it.schedule.productId;
      try {
        details[pid] ??= await j.productDetail(pid);
      } on Object {
        return const Result.ok(null);
      }
    }
    if (expiredBoxes == ExpiredBoxChoice.ask && _groupNeedsExpiredChoice(items, details, at)) {
      return const Result.ok(DoseNeedsExpiredChoice());
    }
    late final DailyReport? before;
    late final List<(int productId, DoseRecorded)> recorded;
    try {
      before = await readDayReport(j, pack, at);
      recorded = await j.transaction(() async {
        final out = <(int productId, DoseRecorded)>[];
        for (final it in items) {
          final d = details[it.schedule.productId]!;
          final res = await j.recordDose(
            DoseInput(
              at: at,
              productId: d.product.id,
              name: d.product.name,
              kind: DoseKind.scheduled,
              servings: it.schedule.servings,
              packVersion: pack.version,
              lines: doseLinesFromIngredients(pack, d.ingredients, it.schedule.servings),
              expiredBoxes: expiredBoxes,
              occurrence: OccurrenceRef(it.schedule.id, it.day),
            ),
          );
          // Kho đổi giữa lúc kiểm và lúc ghi: hủy cả nhóm (giao dịch quay lui), báo chưa lưu được.
          if (res is! DoseRecorded) throw const FormatException('Kho đổi trong lúc ghi cả nhóm');
          out.add((d.product.id, res));
        }
        return out;
      });
    } on StorageFullException {
      return const Result.ok(_full);
    } on JournalStorageException {
      return const Result.ok(_failed);
    } on StateError {
      // Lần theo lịch vừa được đánh dấu ở nơi khác: giao dịch đã quay lui.
      return const Result.ok(_failed);
    }
    final after = await _reportAfterWrite(j, at);
    final short = {
      for (final (pid, r) in recorded)
        if (r.shortfall > 0) pid,
    };
    final base = _feedback(
      doseId: recorded.last.$2.id,
      shortfall: recorded.fold<double>(0, (s, r) => s + r.$2.shortfall),
      productId: short.length == 1 ? short.single : null,
      summary: (outOfStock) => ScheduledGroupSummary(recorded.length, outOfStock: outOfStock),
      before: before,
      after: after,
      addedLines: [
        for (final it in items)
          ...doseLinesFromIngredients(pack, details[it.schedule.productId]!.ingredients, it.schedule.servings),
      ],
    );
    final fb = FoodLogFeedback(
      savedDoseIds: [for (final (_, r) in recorded) r.id],
      stockShortfall: base.stockShortfall,
      shortfallProductId: base.shortfallProductId,
      summary: base.summary,
      newUlFlags: base.newUlFlags,
      stillOverUl: base.stillOverUl,
    );
    if (feedbackShown) {
      await _markSeenAfterWrite(j, at, fb.newUlFlags);
    } else {
      // Không có bảng phản hồi: chất mới vượt phải là chưa đọc (thẻ và huy hiệu chuông còn).
      await unmarkNewUlFlagsSeen(j, at, fb.newUlFlags);
    }
    return Result.ok(DoseLogged(fb));
  }

  /// Lần uống nào trong nhóm cần hỏi về hộp hết hạn: xem trước bằng đúng quy tắc trừ kho của giao dịch
  /// (`planStockDeduction`), lần lượt từng lần, các lần cùng sản phẩm dùng kho còn lại sau lần trước (rà soát logic
  /// 03/12/2026, mục 7).
  static bool _groupNeedsExpiredChoice(
    List<({Schedule schedule, String day})> items,
    Map<int, ProductDetail> details,
    DateTime at,
  ) {
    final boxes = <int, List<StockBox>>{};
    for (final it in items) {
      final d = details[it.schedule.productId]!;
      final current = boxes[d.product.id] ??= d.boxes;
      final plan = planStockDeduction(
        boxes: current,
        need: it.schedule.servings * d.product.unitsPerServing,
        at: at,
        choice: ExpiredBoxChoice.ask,
      );
      switch (plan) {
        case StockPlanNeedsChoice():
          return true;
        case StockPlanReady(:final deductions):
          boxes[d.product.id] = applyStockDeductions(current, deductions);
      }
    }
    return false;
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
      summary: (outOfStock) => LoggedSummary(summaryLabel, outOfStock: outOfStock),
    ),
  );

  /// Ba pha (rà soát logic 03/12/2026, mục 5): đọc trước khi ghi và ghi lỗi thì trả "chưa lưu" (nhật ký, kho giữ
  /// nguyên, màn giữ nội dung để thử lại); đã ghi xong mà đọc báo cáo lỗi thì vẫn trả lần đã ghi, chỉ thiếu phần so
  /// cảnh báo, để người dùng không ghi lần hai.
  Future<DoseLogOutcome> _record({
    required int? productId,
    required String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    required ExpiredBoxChoice expiredBoxes,
    required OccurrenceRef? occurrence,
    required bool autoMatch,
    required FeedbackSummary Function(bool outOfStock) summary,
  }) async {
    final j = _db.journal;
    if (j == null) return _failed;
    late final DailyReport? before;
    late final DoseResult res;
    try {
      var occ = occurrence;
      if (occ == null && autoMatch && productId != null) {
        final match = await _unmarkedWindowMatch(j, productId: productId, at: at);
        if (match != null) occ = OccurrenceRef(match.scheduleId, match.day);
      }
      before = await readDayReport(j, pack, at);
      res = await j.recordDose(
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
    } on StorageFullException {
      return _full;
    } on JournalStorageException {
      return _failed;
    } on StateError {
      return _failed;
    }
    if (res is NeedsExpiredChoice) return const DoseNeedsExpiredChoice();
    final recorded = res as DoseRecorded;
    final fb = _feedback(
      doseId: recorded.id,
      shortfall: recorded.shortfall,
      productId: productId,
      summary: summary,
      before: before,
      after: await _reportAfterWrite(j, at),
      addedLines: lines,
    );
    // Bảng phản hồi báo chất mới vượt: tính là đã đọc (alerts-improve-1, mục D).
    await _markSeenAfterWrite(j, at, fb.newUlFlags);
    return DoseLogged(fb);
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
    late final DailyReport? before;
    late final DoseResult res;
    try {
      before = await readDayReport(j, pack, at);
      // Sửa và gắn lại lần theo lịch trong một giao dịch: gắn lỗi thì lần sửa cũng quay lui.
      res = await j.transaction(() async {
        final r = await j.updateDose(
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
        if (r is DoseRecorded && productId != null) {
          final match = await _unmarkedWindowMatch(j, productId: productId, at: at, ignoringDoseId: doseId);
          await j.relinkDoseOccurrence(doseId, match == null ? null : OccurrenceRef(match.scheduleId, match.day));
        }
        return r;
      });
    } on StorageFullException {
      return const Result.ok(_full);
    } on JournalStorageException {
      return const Result.ok(_failed);
    } on StateError {
      return const Result.ok(_failed);
    }
    if (res is NeedsExpiredChoice) return const Result.ok(DoseNeedsExpiredChoice());
    final recorded = res as DoseRecorded;
    final fb = _feedback(
      doseId: recorded.id,
      shortfall: recorded.shortfall,
      productId: productId,
      summary: (outOfStock) => LoggedSummary(summaryLabel, outOfStock: outOfStock),
      before: before,
      after: await _reportAfterWrite(j, at),
      addedLines: lines,
    );
    await _markSeenAfterWrite(j, at, fb.newUlFlags);
    return Result.ok(DoseLogged(fb));
  }

  /// Báo cáo ngày sau khi đã ghi; lỗi đọc thì null (lần uống đã lưu, phản hồi thiếu phần so cảnh báo).
  Future<DailyReport?> _reportAfterWrite(JournalRepository j, DateTime at) async {
    try {
      return await readDayReport(j, pack, at);
    } on Exception {
      return null;
    }
  }

  /// Đánh dấu cờ đã đọc sau khi ghi; lỗi thì bỏ qua (lần uống đã lưu, màn Hôm nay vẫn hiện cờ).
  static Future<void> _markSeenAfterWrite(JournalRepository j, DateTime at, List<UlFlag> flags) async {
    try {
      await markNewUlFlagsSeen(j, at, flags);
    } on Exception {
      // Giữ kết quả đã lưu.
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
    required FeedbackSummary Function(bool outOfStock) summary,
    required DailyReport? before,
    required DailyReport? after,
    required List<IntakeLine> addedLines,
  }) {
    final beforeKeys = {for (final f in before?.ulFlags ?? const <UlFlag>[]) (f.nutrientId, f.kind)};
    final newFlags = [
      for (final f in after?.ulFlags ?? const <UlFlag>[])
        if (!beforeKeys.contains((f.nutrientId, f.kind))) f,
    ];
    final stillOver = newFlags.isEmpty && after != null
        ? stillOverUlOf(pack, after, addedLines)
        : const <StillOverUl>[];
    return FoodLogFeedback(
      savedDoseId: doseId,
      stockShortfall: shortfall,
      shortfallProductId: shortfall > 0 ? productId : null,
      summary: summary(shortfall > 0 && newFlags.isEmpty),
      newUlFlags: newFlags,
      stillOverUl: stillOver,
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
