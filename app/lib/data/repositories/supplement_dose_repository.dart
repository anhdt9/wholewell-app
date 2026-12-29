/// Ghi, sửa lần uống bổ sung kèm phản hồi (giới hạn an toàn, thiếu kho) (PR 6.6b, 6.7d).
///
/// Bản thật `JournalSupplementDoseRepository` (PR 6.9a).
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/dose_lines.dart';
import '../../domain/models/dose_link.dart';
import '../../domain/models/dose_log_outcome.dart';
import '../../domain/models/food_log_feedback.dart';
import '../../domain/ul_preview.dart';
import '../services/journal_db_service.dart';
import 'day_journal_data.dart';
import 'ul_seen_store.dart';
import '../../domain/schedule_phase.dart';

export '../../domain/models/dose_link.dart';
export '../../domain/models/dose_log_outcome.dart';
export '../../domain/models/food_log_feedback.dart';
export '../../domain/ul_preview.dart';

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
  /// (alerts-improve-1, mục D). [atScheduleTime]: mỗi lần ghi đúng giờ lịch của chính nó trên ngày của nó (đánh dấu bù
  /// cả một ngày ở màn Chưa đánh dấu, đặc tả ux-thao-tac-2026-12-18, mục 1); [at] khi đó chỉ chọn ngày để so báo cáo.
  Future<Result<DoseLogOutcome?>> recordScheduledDoses({
    required List<({Schedule schedule, String day})> items,
    required DateTime at,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    bool feedbackShown = true,
    bool atScheduleTime = false,
  });

  /// Lần theo lịch mà một lần uống tay của [productId] lúc [at] có thể tính cho: lần chưa đánh dấu gần nhất cách không
  /// quá 2 giờ (xét cả ngày trước); null khi không có. [editingDoseId]: lần uống đang sửa, lần nó đang được tính cho
  /// được ưu tiên khi giờ không đổi hoặc còn trong khung. [target]: lần theo lịch muốn ghi bù, ưu tiên khi trong khung.
  Future<Result<DoseLinkCandidate?>> linkCandidate({
    required int productId,
    required DateTime at,
    int? editingDoseId,
    DoseSlot? target,
  });

  /// Ghi lần uống tay: của sản phẩm [productId] (tính theo [link]) hoặc ghi một lần ([productId] null).
  /// [summaryLabel]: tên hiện trong phản hồi.
  Future<Result<DoseLogOutcome>> recordDose({
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
    DoseLink link = const DoseLinkAuto(),
  });

  /// Sửa lần uống [doseId] (giờ, số khẩu phần, dòng chất); tính lại với lần theo lịch theo [link].
  Future<Result<DoseLogOutcome>> updateDose({
    required int doseId,
    int? productId,
    String? name,
    required double servings,
    required DateTime at,
    required List<IntakeLine> lines,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    required String summaryLabel,
    DoseLink link = const DoseLinkAuto(),
  });

  /// Xem trước (không ghi gì): cờ vượt giới hạn an toàn trong ngày của [at] nếu thêm lần uống [lines], bỏ lần uống
  /// [replacingDoseId] đang sửa. Chỉ trả cờ của chất mà [lines] góp vào (đặc tả alerts-improve-1, mục B). Rỗng khi
  /// chưa có hồ sơ.
  Future<Result<List<UlFlag>>> previewUl({required DateTime at, required List<IntakeLine> lines, int? replacingDoseId});
}

/// Bản thật (PR 6.9a): ghi qua [JournalDbService]; lần uống tay gần giờ lịch (±2 giờ, xét cả ngày trước) tính theo
/// lịch hay uống thêm theo lựa chọn; phản hồi so báo cáo của ngày được ghi trước và sau lần ghi.
class JournalSupplementDoseRepository implements SupplementDoseRepository {
  JournalSupplementDoseRepository({required JournalDbService db, required this.pack}) : _db = db;

  final JournalDbService _db;
  final ReferencePack pack;

  static const _failed = DoseLogged(FoodLogFeedback(summary: SaveFailedSummary(), failed: true));
  static const _full = DoseLogged(FoodLogFeedback(summary: StorageFullSummary(), failed: true));

  /// Không đọc được sản phẩm trước khi ghi lần theo lịch. Sản phẩm vừa bị xóa (lịch đi theo): null, không còn gì để
  /// ghi. Bộ nhớ đầy hay lỗi đọc: "chưa lưu", nhật ký giữ nguyên, bấm lại được (kiểm toán S24 22/12/2026, mục 6).
  static DoseLogOutcome? _readFailure(Object e, StackTrace st) {
    if (e is StateError) return null;
    if (e is StorageFullException) return _full;
    ErrorReporter.report(e, st, source: 'supplement_dose_repository');
    return _failed;
  }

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
    } on Object catch (e, st) {
      return Result.ok(_readFailure(e, st));
    }
    return Result.ok(
      await _record(
        productId: detail.product.id,
        name: detail.product.name,
        servings: schedule.servings,
        at: at,
        lines: doseLinesFromIngredients(pack, detail.ingredients, schedule.servings),
        expiredBoxes: expiredBoxes,
        link: asExtra ? const DoseLinkExtra() : DoseLinkScheduled((scheduleId: schedule.id, day: scheduleDay)),
        summary: (stock, near, occurrence) => ScheduledLoggedSummary(asExtra ? null : schedule.timeOfDay, stock: stock),
      ),
    );
  }

  @override
  Future<Result<DoseLogOutcome?>> recordScheduledDoses({
    required List<({Schedule schedule, String day})> items,
    required DateTime at,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    bool feedbackShown = true,
    bool atScheduleTime = false,
  }) async {
    DateTime whenOf(({Schedule schedule, String day}) it) =>
        atScheduleTime ? scheduledAt(it.day, it.schedule.timeOfDay) : at;
    final j = _db.journal;
    if (j == null || items.isEmpty) return const Result.ok(null);
    final details = <int, ProductDetail>{};
    for (final it in items) {
      final pid = it.schedule.productId;
      try {
        details[pid] ??= await j.productDetail(pid);
      } on Object catch (e, st) {
        // Chưa ghi lần nào: đọc hết sản phẩm của nhóm trước khi mở giao dịch.
        return Result.ok(_readFailure(e, st));
      }
    }
    if (expiredBoxes == ExpiredBoxChoice.ask && _groupNeedsExpiredChoice(items, details, whenOf)) {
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
              at: whenOf(it),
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
      noBoxes: recorded.every((r) => r.$2.shortfall <= 0 || r.$2.noBoxes),
      productId: short.length == 1 ? short.single : null,
      summary: (stock) => ScheduledGroupSummary(recorded.length, stock: stock),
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
      shortfallNoBoxes: base.shortfallNoBoxes,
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
    DateTime Function(({Schedule schedule, String day})) whenOf,
  ) {
    final boxes = <int, List<StockBox>>{};
    for (final it in items) {
      final d = details[it.schedule.productId]!;
      final current = boxes[d.product.id] ??= d.boxes;
      final plan = planStockDeduction(
        boxes: current,
        need: doseUnits(it.schedule.servings, d.product.unitsPerServing),
        at: whenOf(it),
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
    DoseLink link = const DoseLinkAuto(),
  }) async => Result.ok(
    await _record(
      productId: productId,
      name: name,
      servings: servings,
      at: at,
      lines: lines,
      expiredBoxes: expiredBoxes,
      link: link,
      summary: (stock, near, occurrence) => near == null
          ? LoggedSummary(summaryLabel, stock: stock)
          : LinkedLoggedSummary(
              summaryLabel,
              occurrence == null ? null : near.timeOfDay,
              anytime: near.anytime,
              stock: stock,
            ),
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
    required DoseLink link,
    required FeedbackSummary Function(StockNotice stock, DoseLinkCandidate? near, OccurrenceRef? occurrence) summary,
  }) async {
    final j = _db.journal;
    if (j == null) return _failed;
    late final DailyReport? before;
    late final DoseResult res;
    // [near]: lần theo lịch trong khung khi chưa ai chọn cách tính (ghi nhanh), để phản hồi nói rõ.
    DoseLinkCandidate? near;
    OccurrenceRef? occ;
    try {
      switch (link) {
        case DoseLinkScheduled(:final slot):
          occ = OccurrenceRef(slot.scheduleId, slot.day);
        case DoseLinkExtra():
          break;
        case DoseLinkAuto():
          if (productId != null) {
            near = await _candidate(j, productId: productId, at: at);
            if (near != null && defaultsToScheduled(servings, near.servings)) {
              occ = OccurrenceRef(near.scheduleId, near.day);
            }
          }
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
      noBoxes: recorded.noBoxes,
      productId: productId,
      summary: (stock) => summary(stock, near, occ),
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
    DoseLink link = const DoseLinkAuto(),
  }) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(_failed);
    late final DailyReport? before;
    late final DoseResult res;
    try {
      before = await readDayReport(j, pack, at);
      // Sửa và gắn lại lần theo lịch trong một giao dịch: gắn lỗi thì lần sửa cũng quay lui.
      res = await j.transaction(() async {
        // Tính trước khi sửa: cần giờ và cách tính đang lưu.
        final linked = productId == null
            ? null
            : await _linkForUpdate(j, link, doseId: doseId, productId: productId, at: at, servings: servings);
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
        if (r is DoseRecorded && productId != null) await j.relinkDoseOccurrence(doseId, linked);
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
      noBoxes: recorded.noBoxes,
      productId: productId,
      summary: (stock) => DoseUpdatedSummary(summaryLabel, stock: stock),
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

  @override
  Future<Result<DoseLinkCandidate?>> linkCandidate({
    required int productId,
    required DateTime at,
    int? editingDoseId,
    DoseSlot? target,
  }) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(null);
    try {
      final editing = editingDoseId == null ? null : await j.doseSnapshot(editingDoseId);
      return Result.ok(await _candidate(j, productId: productId, at: at, editing: editing, target: target));
    } on Exception catch (e) {
      return Result.error(e);
    } on StateError catch (e) {
      // Kết nối đóng khi truy vấn còn đang chạy (vd. màn vừa đóng cùng lúc xóa dữ liệu).
      return Result.error(Exception(e.message));
    }
  }

  /// Lần theo lịch mà lần uống đang sửa được tính cho sau khi sửa.
  static Future<OccurrenceRef?> _linkForUpdate(
    JournalRepository j,
    DoseLink link, {
    required int doseId,
    required int productId,
    required DateTime at,
    required double servings,
  }) async {
    switch (link) {
      case DoseLinkScheduled(:final slot):
        return OccurrenceRef(slot.scheduleId, slot.day);
      case DoseLinkExtra():
        return null;
      case DoseLinkAuto():
        final editing = await j.doseSnapshot(doseId);
        final c = await _candidate(j, productId: productId, at: at, editing: editing);
        if (c == null) return null;
        // Giữ cách đang lưu: đang theo lịch thì theo lịch; đang uống thêm mà không đổi giờ thì vẫn uống thêm.
        final keep = c.linked || (editing != null && _sameMinute(editing.entry.at, at));
        final scheduled = keep ? c.linked : defaultsToScheduled(servings, c.servings);
        return scheduled ? OccurrenceRef(c.scheduleId, c.day) : null;
    }
  }

  static bool _sameMinute(DateTime a, DateTime b) =>
      dayKey(a) == dayKey(b) && a.toLocal().hour == b.toLocal().hour && a.toLocal().minute == b.toLocal().minute;

  static Future<DoseLinkCandidate?> _candidate(
    JournalRepository j, {
    required int productId,
    required DateTime at,
    DoseSnapshot? editing,
    DoseSlot? target,
  }) async {
    DoseLinkCandidate of(Schedule s, String day, {bool linked = false}) => (
      scheduleId: s.id,
      day: day,
      timeOfDay: s.timeOfDay,
      servings: s.servings,
      linked: linked,
      anytime: s.anytime,
      reminds: s.remind,
    );
    final day = dayKey(at);
    ScheduleMatch? match(List<(Schedule, String)> items) => matchDoseToScheduleWindow(at, productId, [
      for (final (s, day) in items)
        ScheduleCandidate(scheduleId: s.id, productId: s.productId, day: day, timeOfDay: s.timeOfDay),
    ]);
    // Lịch không giờ cố định: giờ nào trong ngày cũng được, `timeOfDay` chỉ là giờ nhắc (rà soát logic các luồng
    // 17/12/2026, mục 3).
    bool fits(Schedule s, String scheduleDay) => s.anytime ? scheduleDay == day : match([(s, scheduleDay)]) != null;

    final saved = editing?.occurrence;
    if (saved != null) {
      final s = (await j.schedulesOn(saved.day))
          .where((s) => s.id == saved.scheduleId && s.productId == productId)
          .firstOrNull;
      if (s != null && (_sameMinute(editing!.entry.at, at) || fits(s, saved.day))) {
        return of(s, saved.day, linked: true);
      }
    }
    final prev = dayKey(DateTime(at.year, at.month, at.day - 1, 12));
    final (sToday, sPrev, oToday, oPrev) = await (
      j.schedulesOn(day),
      j.schedulesOn(prev),
      j.occurrencesOn(day),
      j.occurrencesOn(prev),
    ).wait;
    Set<int> marked(List<Occurrence> os) => {
      for (final o in os)
        if (editing == null || o.doseEntryId != editing.entry.id) o.scheduleId,
    };
    final markedToday = marked(oToday);
    final markedPrev = marked(oPrev);
    final unmarked = [
      for (final s in sPrev)
        if (s.productId == productId && !markedPrev.contains(s.id)) (s, prev),
      for (final s in sToday)
        if (s.productId == productId && !markedToday.contains(s.id)) (s, day),
    ];
    if (target != null) {
      final wanted = [
        for (final (s, d) in unmarked)
          if (s.id == target.scheduleId && d == target.day) (s, d),
      ];
      if (wanted.length == 1 && fits(wanted.single.$1, wanted.single.$2)) return of(wanted.single.$1, wanted.single.$2);
    }
    // Lịch có giờ trong khung ±2 giờ trước, rồi mới tới lịch không giờ của cùng ngày.
    final best = match([
      for (final u in unmarked)
        if (!u.$1.anytime) u,
    ]);
    if (best == null) {
      final untimed = [
        for (final (s, d) in unmarked)
          if (s.anytime && d == day) s,
      ]..sort((a, b) => a.timeOfDay != b.timeOfDay ? a.timeOfDay.compareTo(b.timeOfDay) : a.id.compareTo(b.id));
      return untimed.isEmpty ? null : of(untimed.first, day);
    }
    final (s, d) = unmarked.firstWhere((u) => u.$1.id == best.scheduleId && u.$2 == best.day);
    return of(s, d);
  }

  FoodLogFeedback _feedback({
    required int doseId,
    required double shortfall,
    required bool noBoxes,
    required int? productId,
    required FeedbackSummary Function(StockNotice stock) summary,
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
      shortfallNoBoxes: shortfall > 0 && noBoxes,
      summary: summary(switch (shortfall > 0 && newFlags.isEmpty) {
        true => noBoxes ? StockNotice.noBoxes : StockNotice.empty,
        false => StockNotice.none,
      }),
      newUlFlags: newFlags,
      stillOverUl: stillOver,
    );
  }
}
