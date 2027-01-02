/// Bản giả của `ScheduleRepository`, `SupplementRepository`, `SupplementDoseRepository` (refactor-plan 3.6): dữ liệu trong bộ nhớ, ghi lại lời gọi.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show IntakeLine, UlFlag;
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/repositories/supplement_dose_repository.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/data/repositories/table_cache.dart';
import 'package:wholewell/domain/models/journal_entry_ref.dart';

/// Người nghe giả của một giá trị trong bộ nhớ (đã đọc xong ngay).
class FakeHandle<V> implements CacheHandle<V> {
  FakeHandle(this._read, this.onChange, this._onCancel, [this._error]);

  final V Function() _read;
  final VoidCallback onChange;
  final void Function(FakeHandle<V>) _onCancel;

  /// Lỗi đọc giả lập (đọc lại lúc gọi); khác null thì handle chưa có giá trị.
  final Object? Function()? _error;

  @override
  V get value => _read();

  @override
  bool get loaded => error == null;

  @override
  Object? get error => _error?.call();

  @override
  Future<V> refresh() async => value;

  @override
  void cancel() => _onCancel(this);
}

class FakeScheduleRepository implements ScheduleRepository {
  final _byDay = <String, ScheduleDay>{};
  final _handles = <String, List<FakeHandle<ScheduleDay>>>{};
  final _fromByDay = <String, List<Schedule>>{};
  final _fromHandles = <String, List<FakeHandle<List<Schedule>>>>{};
  final _unmarked = <UnmarkedDose>[];
  final _unmarkedHandles = <FakeHandle<List<UnmarkedDose>>>[];
  final _setsHandles = <FakeHandle<ScheduleSetsData>>[];

  /// Lỗi giả lập khi đọc lịch của một ngày ([watchDay]); null là đọc được.
  Object? dayReadError;

  /// Các thời gian biểu và lịch bị tắt; mặc định có thời gian biểu đầu tiên đang bật như CSDL mới.
  ScheduleSetsData _sets = (
    sets: const [ScheduleSet(defaultScheduleSetId, defaultScheduleSetName)],
    suspended: const [],
  );
  int _nextSetId = defaultScheduleSetId + 1;

  /// Đặt các thời gian biểu và lịch bị tắt; báo mọi người nghe.
  void setSets(List<ScheduleSet> sets, {List<Schedule> suspended = const []}) {
    _sets = (sets: sets, suspended: suspended);
    // Thời gian biểu tạo sau không trùng mã với cái đã đặt.
    for (final s in sets) {
      if (s.id >= _nextSetId) _nextSetId = s.id + 1;
    }
    for (final h in [..._setsHandles]) {
      h.onChange();
    }
  }

  /// Dữ liệu trả cho [deleteSet] (Hoàn tác thử được).
  ScheduleSetDeletion? lastDeletion;

  @override
  CacheHandle<ScheduleSetsData> watchSets(VoidCallback onChange) {
    final h = FakeHandle<ScheduleSetsData>(() => _sets, onChange, _setsHandles.remove);
    _setsHandles.add(h);
    return h;
  }

  @override
  Future<Result<int>> createSet(String name, {int? copyFrom, required String today}) async {
    final id = _nextSetId;
    final result = _write('createSet:$name${copyFrom == null ? '' : ':copy$copyFrom'}', id);
    if (result is Ok<int>) {
      _nextSetId++;
      // Chỉ một thời gian biểu chạy: cái mới chạy, các cái khác tắt.
      setSets([
        for (final s in _sets.sets) ScheduleSet(s.id, s.name, enabled: false),
        ScheduleSet(id, name.trim()),
      ], suspended: _sets.suspended);
    }
    return result;
  }

  @override
  Future<Result<void>> renameSet(int id, String name) async {
    final result = _write<void>('renameSet:$id:$name', null);
    if (result is Ok<void>) {
      setSets([
        for (final s in _sets.sets) s.id == id ? ScheduleSet(id, name.trim(), enabled: s.enabled) : s,
      ], suspended: _sets.suspended);
    }
    return result;
  }

  @override
  Future<Result<void>> setSetEnabled(int id, bool enabled, {required String today}) async {
    final result = _write<void>('${enabled ? 'enableSet' : 'disableSet'}:$id', null);
    if (result is Ok<void>) {
      // Bật một cái thì các cái khác tắt (chỉ một thời gian biểu chạy).
      setSets([
        for (final s in _sets.sets)
          s.id == id
              ? ScheduleSet(id, s.name, enabled: enabled)
              : (enabled ? ScheduleSet(s.id, s.name, enabled: false) : s),
      ], suspended: _sets.suspended);
    }
    return result;
  }

  @override
  Future<Result<ScheduleSetDeletion>> deleteSet(int id, {required String today}) async {
    final wasEnabled = _sets.sets.firstWhere((s) => s.id == id).enabled;
    final deletion = ScheduleSetDeletion(id, wasEnabled, const []);
    final result = _write('deleteSet:$id', deletion);
    if (result is Ok<ScheduleSetDeletion>) {
      lastDeletion = deletion;
      setSets([
        for (final s in _sets.sets)
          if (s.id != id) s,
      ], suspended: _sets.suspended);
    }
    return result;
  }

  @override
  Future<Result<void>> undoDeleteSet(ScheduleSetDeletion deletion) async {
    final result = _write<void>('undoDeleteSet:${deletion.setId}', null);
    if (result is Ok<void>) {
      setSets([
        ..._sets.sets,
        ScheduleSet(deletion.setId, 'Đã khôi phục', enabled: deletion.wasEnabled),
      ], suspended: _sets.suspended);
    }
    return result;
  }

  /// Lỗi trả cho lần ghi kế tiếp.
  Exception? nextWriteError;
  final calls = <String>[];

  /// Đặt lịch của [day]; [watchFrom] của ngày đó trả cùng lịch nếu chưa [setFrom].
  void setDay(String day, ScheduleDay data) {
    _byDay[day] = data;
    for (final h in [...?_handles[day], ...?_fromHandles[day]]) {
      h.onChange();
    }
  }

  /// Đặt lịch chưa kết thúc tính tới [day] (gồm lịch bắt đầu sau [day]).
  void setFrom(String day, List<Schedule> schedules) {
    _fromByDay[day] = schedules;
    for (final h in [...?_fromHandles[day]]) {
      h.onChange();
    }
  }

  /// Đặt các lần theo lịch chưa đánh dấu trong các ngày trước; báo mọi người nghe.
  void setUnmarked(List<UnmarkedDose> doses) {
    _unmarked
      ..clear()
      ..addAll(doses);
    for (final h in [..._unmarkedHandles]) {
      h.onChange();
    }
  }

  /// Dữ liệu của màn Xem lại lịch uống do test đặt; [adherenceError] làm handle báo lỗi.
  AdherenceData adherence = emptyAdherenceData;
  Object? adherenceError;

  @override
  CacheHandle<AdherenceData> watchAdherence(String today, VoidCallback onChange) =>
      FakeHandle<AdherenceData>(() => adherence, onChange, (_) {}, () => adherenceError);

  @override
  CacheHandle<List<UnmarkedDose>> watchUnmarked(String today, VoidCallback onChange) {
    final h = FakeHandle<List<UnmarkedDose>>(() => List.of(_unmarked), onChange, _unmarkedHandles.remove);
    _unmarkedHandles.add(h);
    return h;
  }

  @override
  CacheHandle<ScheduleDay> watchDay(String day, VoidCallback onChange) {
    final h = FakeHandle<ScheduleDay>(
      () => _byDay[day] ?? emptyScheduleDay,
      onChange,
      (h) => _handles[day]?.remove(h),
      () => dayReadError,
    );
    (_handles[day] ??= []).add(h);
    return h;
  }

  @override
  Future<ScheduleDay> readDay(String day) async => _byDay[day] ?? emptyScheduleDay;

  @override
  CacheHandle<List<Schedule>> watchFrom(String day, VoidCallback onChange) {
    final h = FakeHandle<List<Schedule>>(
      () => _fromByDay[day] ?? _byDay[day]?.schedules ?? const [],
      onChange,
      (h) => _fromHandles[day]?.remove(h),
    );
    (_fromHandles[day] ??= []).add(h);
    return h;
  }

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
  }) async {
    // Như kho thật: bật hay tạo thời gian biểu cùng lần ghi với lịch; bước đầu lỗi thì không ghi gì.
    var set = setId;
    if (newSetName != null) {
      switch (await createSet(newSetName, today: today!)) {
        case Ok<int>(:final value):
          set = value;
        case Err<int>(:final error):
          return Result.error(error);
      }
    } else if (enableSet && setId != null) {
      if (await setSetEnabled(setId, true, today: today!) case Err<void>(:final error)) return Result.error(error);
    }
    return _write(
      'add:$productId:$timeOfDay:$servings:$validFrom'
      '${validTo == null ? '' : ':to$validTo'}'
      '${weekdays == allWeekdays ? '' : ':w$weekdays'}'
      '${anytime ? ':any' : ''}'
      '${remind ? '' : ':quiet'}'
      '${set == null || set == defaultScheduleSetId ? '' : ':set$set'}',
      null,
    );
  }

  @override
  Future<Result<int>> addOneTime(int productId, int timeOfDay, double servings, {required String day}) async =>
      _write('once:$productId:$timeOfDay:$servings:$day', 900 + calls.length);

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
  }) async => _write(
    'update:$id:$timeOfDay:$servings:$today'
    '${weekdays == null ? '' : ':w$weekdays'}'
    '${anytime == null ? '' : (anytime ? ':any' : ':timed')}'
    '${remind == null ? '' : (remind ? ':remind' : ':quiet')}'
    '${end == null ? '' : ':end${end.validTo ?? 'none'}'}',
    ScheduleChange(1000 + id, _effectiveDay(id, today)),
  );

  @override
  Future<Result<String>> endSchedule(int id, {required String today}) async =>
      _write('end:$id:$today', _effectiveDay(id, today));

  /// Danh sách thay đổi của từng lần [applyEdits] ghi được.
  final applied = <List<ScheduleEdit>>[];

  @override
  Future<Result<int>> applyEdits(List<ScheduleEdit> edits, {required String today}) async {
    bool after(String day) => day.compareTo(today) > 0;
    var later = 0;
    for (final edit in edits) {
      final late = switch (edit) {
        StopSchedule(:final schedule) => !after(schedule.validFrom) && after(_effectiveDay(schedule.id, today)),
        ReviseSchedule(:final schedule) => after(_effectiveDay(schedule.id, today)),
        StartSchedule(:final validFrom) => after(validFrom),
      };
      if (late) later++;
    }
    final result = _write('apply:${edits.join('|')}', later);
    if (result is Ok<int>) applied.add(edits);
    return result;
  }

  @override
  Future<Result<void>> skipOccurrence(OccurrenceRef o) async => _write('skip:${o.scheduleId}:${o.day}', null);

  @override
  Future<Result<void>> clearOccurrence(OccurrenceRef o) async => _write('clear:${o.scheduleId}:${o.day}', null);

  /// Ngày thay đổi lịch [id] có hiệu lực, như CSDL: hôm nay đã đánh dấu thì ngày mai; lịch chưa bắt đầu thì không sớm
  /// hơn ngày bắt đầu.
  String _effectiveDay(int id, String today) {
    final marked = _byDay[today]?.occurrences.any((o) => o.scheduleId == id) ?? false;
    var day = marked ? nextDay(today) : today;
    for (final s in [...?_byDay[today]?.schedules, ...?_fromByDay[today]]) {
      if (s.id == id && s.validFrom.compareTo(day) > 0) day = s.validFrom;
    }
    return day;
  }

  Result<T> _write<T>(String call, T value) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    calls.add(call);
    return Result.ok(value);
  }

  @override
  Future<void> dispose() async {
    _handles.clear();
    _fromHandles.clear();
  }
}

class FakeSupplementRepository implements SupplementRepository {
  FakeSupplementRepository([this.catalog = emptySupplementCatalog]);

  SupplementCatalog catalog;
  final _details = <int, ProductDetail>{};
  final _handles = <FakeHandle<Object?>>[];

  /// Lỗi trả cho lần ghi kế tiếp.
  Exception? nextWriteError;
  final calls = <String>[];

  /// Mã trả cho sản phẩm mới.
  int nextProductId = 100;

  /// Đặt chi tiết sản phẩm như khi bảng bị ghi; báo mọi người nghe.
  void setDetail(ProductDetail detail) {
    _details[detail.product.id] = detail;
    _notifyAll();
  }

  void _notifyAll() {
    for (final h in [..._handles]) {
      h.onChange();
    }
  }

  FakeHandle<V> _handle<V>(V Function() read, VoidCallback onChange, [Object? Function()? error]) {
    late final FakeHandle<V> h;
    h = FakeHandle<V>(read, onChange, (_) => _handles.remove(h), error);
    _handles.add(h);
    return h;
  }

  /// Lỗi đọc danh sách sản phẩm giả lập (khác null thì handle chưa có giá trị).
  Object? catalogError;

  @override
  CacheHandle<SupplementCatalog> watchCatalog(VoidCallback onChange, {bool includeArchived = false}) =>
      _handle(() => catalog, onChange, () => catalogError);

  @override
  Future<SupplementCatalog> readCatalog({bool includeArchived = false}) async => catalog;

  @override
  CacheHandle<ProductDetail?> watchProduct(int id, VoidCallback onChange) => _handle(() => _details[id], onChange);

  /// Sản phẩm đã lưu trữ; đặt lại bằng [setArchived] để báo người nghe.
  List<ArchivedProduct> archived = const [];

  void setArchived(List<ArchivedProduct> products) {
    archived = products;
    _notifyAll();
  }

  @override
  CacheHandle<List<ArchivedProduct>> watchArchived(VoidCallback onChange) => _handle(() => archived, onChange);

  /// Sản phẩm đã lưu theo mã vạch.
  final byBarcode = <String, Product>{};

  @override
  Future<Result<Product?>> productByBarcode(String barcode) async => Result.ok(byBarcode[barcode]);

  /// Mã sản phẩm đã có hộp, lịch hoặc lần uống.
  final Set<int> inUse = {};

  @override
  Future<Result<bool>> productInUse(int productId) async => Result.ok(inUse.contains(productId));

  Result<T> _write<T>(String call, T value) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    calls.add(call);
    return Result.ok(value);
  }

  @override
  Future<Result<int>> addProduct({
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    double? usualUnits,
    String? barcode,
    required List<IngredientDraft> ingredients,
    double? initialBoxRemaining,
    String? initialBoxExpiryMonth,
  }) async => _write(
    'addProduct:$name:${countUnit.name}:$unitsPerServing:$barcode:${ingredients.length}:$initialBoxRemaining:'
    '$initialBoxExpiryMonth${usualUnits == null ? '' : ':usual$usualUnits'}',
    nextProductId,
  );

  @override
  Future<Result<void>> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    double? usualUnits,
    String? barcode,
    List<IngredientDraft>? ingredients,
  }) async => _write(
    'updateProduct:$id:$name:${countUnit.name}:$unitsPerServing:$barcode'
    '${usualUnits == null ? '' : ':usual$usualUnits'}${ingredients == null ? '' : ':lines${ingredients.length}'}',
    null,
  );

  @override
  Future<Result<void>> confirmServing(int id) async => _write('confirmServing:$id', null);

  @override
  Future<Result<void>> setSpeech(int id, {required NameLanguage? lang, required String? name}) async =>
      _write('speech:$id:${lang?.name ?? 'auto'}:${name ?? ''}', null);

  @override
  Future<Result<void>> archiveProduct(int id) async => _write('archive:$id', null);

  @override
  Future<Result<void>> unarchiveProduct(int id) async => _write('unarchive:$id', null);

  /// Kết quả đếm trước khi xóa hẳn; [deleteSummaryError] khác null thì đọc lỗi.
  ProductDeleteSummary deleteSummary = (doses: 0, schedules: 0, memberSchedules: 0);
  Exception? deleteSummaryError;

  @override
  Future<Result<ProductDeleteSummary>> productDeleteSummary(int productId) async {
    final e = deleteSummaryError;
    return e == null ? Result.ok(deleteSummary) : Result.error(e);
  }

  @override
  Future<Result<void>> deleteProduct(int id) async => _write('deleteProduct:$id', null);

  @override
  Future<Result<void>> addBox(int productId, {required double remaining, String? expiryMonth}) async =>
      _write('addBox:$productId:$remaining:$expiryMonth', null);

  @override
  Future<Result<void>> updateBox(int boxId, {required double remaining, String? expiryMonth}) async =>
      _write('updateBox:$boxId:$remaining:$expiryMonth', null);

  @override
  Future<Result<Undoable?>> deleteBox(int boxId) async => _write('deleteBox:$boxId', _FakeUndoBox(this, boxId));

  @override
  Future<void> dispose() async {}
}

/// Ghi lần uống trong bộ nhớ: mỗi lời gọi trả lần lượt kết quả trong [outcomes] (hết thì "đã ghi", không phản hồi).
class FakeSupplementDoseRepository implements SupplementDoseRepository {
  final calls = <String>[];

  /// Kết quả trả cho các lần ghi kế tiếp, theo thứ tự.
  final outcomes = <Result<DoseLogOutcome?>>[];

  /// Chờ trước khi trả (giả lập ghi chậm).
  Future<void>? gate;

  @override
  Future<Result<DoseLogOutcome?>> recordScheduledDoses({
    required List<({Schedule schedule, String day})> items,
    required DateTime at,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
    bool feedbackShown = true,
    bool atScheduleTime = false,
  }) async {
    final hhmm = atScheduleTime
        ? 'giờ lịch'
        : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    calls.add('takeAll:${[for (final it in items) it.schedule.id].join(',')}:$hhmm:${expiredBoxes.name}');
    await gate;
    if (outcomes.isNotEmpty) return outcomes.removeAt(0);
    return Result.ok(
      DoseLogged(
        FoodLogFeedback(
          summary: ScheduledGroupSummary(items.length),
          savedDoseIds: [for (var i = 0; i < items.length; i++) 10 + i],
        ),
      ),
    );
  }

  @override
  Future<Result<DoseLogOutcome?>> recordScheduledDose({
    required Schedule schedule,
    required String scheduleDay,
    required DateTime at,
    bool asExtra = false,
    ExpiredBoxChoice expiredBoxes = ExpiredBoxChoice.ask,
  }) async {
    final hhmm = '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    calls.add('take:${schedule.id}:$scheduleDay:$hhmm${asExtra ? ':extra' : ''}:${expiredBoxes.name}');
    await gate;
    if (outcomes.isNotEmpty) return outcomes.removeAt(0);
    return const Result.ok(DoseLogged(FoodLogFeedback(summary: TextSummary('Đã ghi'), savedDoseId: 1)));
  }

  /// Lần theo lịch mà [linkCandidate] trả theo lời gọi; null thì không có lần nào trong khung.
  DoseLinkCandidate? Function(int productId, DateTime at, int? editingDoseId, DoseSlot? target)? candidate;

  @override
  Future<Result<DoseLinkCandidate?>> linkCandidate({
    required int productId,
    required DateTime at,
    int? editingDoseId,
    DoseSlot? target,
  }) async => Result.ok(candidate?.call(productId, at, editingDoseId, target));

  /// Cách tính của từng lần ghi tay, sửa, theo thứ tự của [manual].
  final links = <DoseLink>[];

  /// Lần ghi tay, sửa đã nhận (đủ thông tin để test so).
  final manual =
      <
        ({
          int? doseId,
          int? productId,
          String? name,
          double servings,
          DateTime at,
          List<IntakeLine> lines,
          ExpiredBoxChoice expiredBoxes,
        })
      >[];

  Future<Result<DoseLogOutcome>> _manual(
    ({
      int? doseId,
      int? productId,
      String? name,
      double servings,
      DateTime at,
      List<IntakeLine> lines,
      ExpiredBoxChoice expiredBoxes,
    })
    call,
  ) async {
    manual.add(call);
    await gate;
    final next = outcomes.isNotEmpty ? outcomes.removeAt(0) : null;
    return switch (next) {
      Ok(value: final DoseLogOutcome v) => Result.ok(v),
      Err(:final error) => Result.error(error),
      _ => const Result.ok(DoseLogged(FoodLogFeedback(summary: TextSummary('Đã ghi'), savedDoseId: 2))),
    };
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
  }) {
    links.add(link);
    return _manual((
      doseId: null,
      productId: productId,
      name: name,
      servings: servings,
      at: at,
      lines: lines,
      expiredBoxes: expiredBoxes,
    ));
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
  }) {
    links.add(link);
    return _manual((
      doseId: doseId,
      productId: productId,
      name: name,
      servings: servings,
      at: at,
      lines: lines,
      expiredBoxes: expiredBoxes,
    ));
  }

  /// Lần xem trước đã nhận.
  final previews = <({DateTime at, List<IntakeLine> lines, int? replacingDoseId})>[];

  /// Kết quả xem trước theo `lines`; null thì không vượt.
  Result<List<UlFlag>> Function(List<IntakeLine> lines)? previewResult;

  @override
  Future<Result<List<UlFlag>>> previewUl({
    required DateTime at,
    required List<IntakeLine> lines,
    int? replacingDoseId,
  }) async {
    previews.add((at: at, lines: lines, replacingDoseId: replacingDoseId));
    return previewResult?.call(lines) ?? const Result.ok([]);
  }
}

class _FakeUndoBox implements Undoable {
  _FakeUndoBox(this._repo, this._boxId);

  final FakeSupplementRepository _repo;
  final int _boxId;

  @override
  Future<Result<void>> undo() async => _repo._write('restoreBox:$_boxId', null);
}
