/// ViewModel của màn Thêm giờ uống, Sửa giờ (đặc tả planner, đợt 1): một giờ, tích nhiều sản phẩm, mỗi sản phẩm một
/// lượng, lưu mọi thay đổi trong một lần. Màn mở nó tạo khi mở và hủy khi màn đóng.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/timetable.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import 'edit_schedule_view_model.dart';

export '../../../domain/use_cases/schedule_safety_use_case.dart' show GroupedScheduleNotice, ScheduleNoticePart;

/// Một dòng của màn: sản phẩm và lịch đang uống ở giờ đang sửa (null khi sản phẩm chưa uống giờ đó).
class SlotRow {
  const SlotRow(this.product, [this.existing]);

  final Product product;
  final Schedule? existing;

  /// Số khẩu phần điền sẵn: của lịch đang có, hoặc số viên mỗi lần của sản phẩm.
  double get initialServings => existing?.servings ?? product.servingsPrefill;
}

class TimeSlotViewModel extends ChangeNotifier {
  TimeSlotViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required this.pack,
    this.originalTime,
    this.originalWeekdays = allWeekdays,
    this.setId,
    this.member,
  }) : _schedules = schedules,
       _safety = ScheduleSafetyUseCase(pack),
       _openedDay = dayKey(clock.now()) {
    _timeOfDay = originalTime ?? 0;
    _weekly = originalWeekdays != allWeekdays;
    _weekdays = _weekly ? originalWeekdays : 0;
    _upcoming = schedules.watchFrom(_openedDay, _onData);
    _day = schedules.watchDay(_openedDay, _onData);
    _catalog = supplements.watchCatalog(_onData);
    _settings = settings.watch(_onData);
    _read();
    save = Command0(() => _apply(edits()));
    removeAll = Command0(
      () => _apply([
        for (final r in rows)
          if (r.existing case final s?) StopSchedule(s),
      ]),
    );
  }

  final ScheduleRepository _schedules;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Giờ đang sửa (phút trong ngày); null khi thêm giờ mới.
  final int? originalTime;

  /// Các thứ của giờ đang sửa (mặt nạ 7 bit, bit 0 là thứ hai); mỗi ngày khi thêm giờ mới hay sửa giờ hằng ngày.
  final int originalWeekdays;

  /// Thời gian biểu của giờ này: chỉ lịch của nó nằm trong màn, lịch mới vào nó; null: không phân biệt (như trước).
  final int? setId;

  /// Giờ uống của một người nhà (đặc tả kho-dung-chung): `schedules` là repository trong phạm vi người đó; không nhắc
  /// giờ, không lưu ý theo quy tắc lịch; cảnh báo giới hạn theo tuổi, giới của người đó (chưa so giới hạn thì không).
  final HouseholdMember? member;

  /// Ngày lúc mở màn: lịch, dấu đã đọc là của ngày này (lịch đọc từ ngày này nên gồm cả lịch của ngày sau).
  final String _openedDay;

  /// Hôm nay lúc dùng: màn mở qua 0 giờ thì lưu và xem trước theo ngày mới (rà soát logic các luồng 17/12/2026, mục 9).
  String get today => dayKey(clock.now());

  /// Các lịch đã đánh dấu hôm nay; ngày đã sang thì chưa có dấu nào.
  Set<int> get _markedToday => today == _openedDay ? {for (final o in _day.value.occurrences) o.scheduleId} : const {};

  late final CacheHandle<List<Schedule>> _upcoming;
  late final CacheHandle<ScheduleDay> _day;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;

  /// Lưu mọi thay đổi của giờ này. Trả số thay đổi chỉ có hiệu lực từ ngày mai.
  late final Command0<int> save;

  /// Bỏ mọi lịch của giờ đang sửa.
  late final Command0<int> removeAll;

  List<SlotRow>? _rows;
  final _ticked = <int>{};
  final _servings = <int, double?>{};
  late int _timeOfDay;
  bool _timeChosen = false;

  /// Đang chọn "Theo thứ" và các thứ đã chọn (mặt nạ 7 bit); bỏ chọn một ô rồi chọn lại vẫn giữ các ô khác.
  late bool _weekly;
  late int _weekdays;

  bool get isEdit => originalTime != null;
  bool get loaded => _rows != null;

  List<CacheHandle<Object?>?> get _loadHandles => [_upcoming, _day, _catalog, _settings];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi.
  bool get loadFailed => !loaded && anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() => retryFailedLoads(_loadHandles);

  /// Sản phẩm trong kho, sản phẩm đang uống ở giờ này đứng trước; thứ tự cố định từ lúc mở.
  List<SlotRow> get rows => _rows ?? const [];

  int get timeOfDay => _timeOfDay;
  DayTimesSettings get dayTimes => _settings.value.dayTimes;
  bool get caution => member == null ? _settings.value.caution : (member!.profile?.caution ?? false);
  bool get notificationsEnabled => member == null && _settings.value.notificationConsent != null;

  /// Mời bật nhắc giờ sau khi lưu: chỉ một lần; người nhà không có nhắc giờ.
  bool get inviteReminders => member == null && _settings.value.inviteReminders;

  /// Người dùng giới hạn để so: hồ sơ chủ máy, hoặc tuổi, giới của người nhà.
  DriSubject? get _subject => member == null ? _settings.value.profile : member!.profile?.subjectAt(clock.now());

  void _onData() {
    _read();
    notifyListeners();
  }

  /// Dựng các dòng một lần khi dữ liệu đọc xong; giờ mặc định của giờ mới theo giờ trong ngày.
  void _read() {
    if (!_upcoming.loaded || !_catalog.loaded || !_settings.loaded) return;
    final timetable = _timetable;
    if (originalTime == null && !_timeChosen) {
      _timeOfDay = EditScheduleViewModel.defaultTimeOfDay(
        dayTimes,
        taken: {for (final slot in timetable.slots) slot.timeOfDay},
      );
    }
    if (_rows != null) return;
    final here = originalTime == null
        ? const <Schedule>[]
        : timetable.editableAt(originalTime!, weekdays: originalWeekdays);
    final built = [
      for (final s in here)
        if (_productOf(s.productId) case final product?) SlotRow(product, s),
    ];
    final listed = {for (final r in built) r.product.id};
    built.addAll([
      for (final s in _catalog.value.products)
        if (!listed.contains(s.product.id)) SlotRow(s.product),
    ]);
    for (final (i, row) in built.indexed) {
      _servings[i] = row.initialServings;
      if (row.existing != null) _ticked.add(i);
    }
    _rows = built;
  }

  Product? _productOf(int id) {
    for (final s in _catalog.value.products) {
      if (s.product.id == id) return s.product;
    }
    return null;
  }

  void setTimeOfDay(int minutes) {
    _timeChosen = true;
    _timeOfDay = minutes;
    notifyListeners();
  }

  bool isTicked(int row) => _ticked.contains(row);

  void setTicked(int row, bool ticked) {
    ticked ? _ticked.add(row) : _ticked.remove(row);
    notifyListeners();
  }

  /// Số khẩu phần của dòng; null khi ô lượng chưa hợp lệ. Bỏ tích vẫn giữ số đã gõ.
  double? servingsOf(int row) => _servings[row];

  /// Thành phần của sản phẩm ở dòng [row], để ghi lượng chất dưới ô lượng.
  List<ProductIngredient> ingredientsOf(int row) => _catalog.value.ingredients[_rows?[row].product.id] ?? const [];

  void setServings(int row, double? servings) {
    _servings[row] = servings;
    notifyListeners();
  }

  bool get weekly => _weekly;

  /// Các thứ đã chọn khi [weekly] (mặt nạ 7 bit, bit 0 là thứ hai).
  int get weekdays => _weekdays;

  /// Theo thứ mà chưa chọn thứ nào: chưa lưu được.
  bool get weekdaysMissing => _weekly && _weekdays == 0;

  /// Các thứ sẽ lưu: đã chọn đủ 7 thứ hay chưa chọn thứ nào thì là mỗi ngày.
  int get effectiveWeekdays => _weekly && _weekdays != 0 ? _weekdays : allWeekdays;

  void setWeekly(bool weekly) {
    _weekly = weekly;
    notifyListeners();
  }

  void toggleWeekday(int index) {
    _weekdays ^= 1 << index;
    notifyListeners();
  }

  /// Thêm giờ mới thì phải tích ít nhất một sản phẩm mới lưu được; Theo thứ thì phải chọn ít nhất một thứ.
  bool get canSave => !weekdaysMissing && (isEdit || _ticked.isNotEmpty);

  /// Dòng đã tích đầu tiên có lượng chưa hợp lệ.
  int? get firstInvalidRow {
    for (var i = 0; i < rows.length; i++) {
      if (_ticked.contains(i) && _servings[i] == null) return i;
    }
    return null;
  }

  /// Sửa giờ mà bỏ tích hết: lưu nghĩa là bỏ cả giờ.
  bool get removesAll => isEdit && _ticked.isEmpty;

  /// Số lịch đang có ở giờ đang sửa.
  int get existingCount => rows.where((r) => r.existing != null).length;

  bool get hasChanges =>
      (isEdit ? _timeOfDay != originalTime : _timeChosen) ||
      effectiveWeekdays != originalWeekdays ||
      weekdaysMissing ||
      firstInvalidRow != null ||
      edits().isNotEmpty;

  /// Thay đổi sẽ ghi nếu lưu; dòng có lượng chưa hợp lệ tính theo lượng lúc mở.
  List<ScheduleEdit> edits() => slotEdits(
    [
      for (final (i, r) in rows.indexed)
        (
          existing: r.existing,
          productId: r.product.id,
          servings: _ticked.contains(i) ? (_servings[i] ?? r.initialServings) : null,
        ),
    ],
    timeOfDay: _timeOfDay,
    all: _scoped,
    today: today,
    weekdays: effectiveWeekdays,
    setId: setId,
  );

  /// Lịch của thời gian biểu đang sửa (mọi lịch khi không chỉ định thời gian biểu).
  List<Schedule> get _scoped => [
    for (final s in _upcoming.value)
      if (setId == null || s.setId == setId) s,
  ];

  Timetable get _timetable => buildTimetable(_scoped, today);

  /// Giờ hay các thứ đang chọn khác lúc mở và đã có lịch đúng giờ và đúng các thứ đó: lưu thì gộp chung.
  bool get mergesIntoSlot =>
      (_timeOfDay != originalTime || effectiveWeekdays != originalWeekdays) &&
      _timetable.editableAt(_timeOfDay, weekdays: effectiveWeekdays).isNotEmpty;

  /// Lịch khác của sản phẩm ở dòng [row] (đã tích) vào giờ đang chọn và có thứ trùng với các thứ đang chọn: lưu thì
  /// uống hai lần.
  Schedule? duplicateAt(int row) {
    if (!_ticked.contains(row)) return null;
    final own = {for (final r in rows) r.existing?.id};
    for (final t in _timetable.rows) {
      final s = t.schedule;
      if (s.productId == rows[row].product.id &&
          s.timeOfDay == _timeOfDay &&
          // Cả lịch có ngày kết thúc còn xa, dù không sửa được ở màn này.
          canEditSchedule(t, today) &&
          !s.anytime &&
          s.weekdays & effectiveWeekdays != 0 &&
          !own.contains(s.id)) {
        return s;
      }
    }
    return null;
  }

  /// Ngày uống lại của sản phẩm đang tạm dừng ở dòng [row] (dòng chưa có lịch, đã tích).
  String? pausedResumeDay(int row) {
    if (!_ticked.contains(row) || rows[row].existing != null) return null;
    for (final group in _timetable.paused) {
      if (group.productId == rows[row].product.id) return group.resumeDay;
    }
    return null;
  }

  /// Tên sản phẩm có lịch kèm ngày kết thúc ở đúng giờ đang sửa: không nằm trong danh sách, sửa ở Chi tiết sản phẩm.
  List<String> get endDatedProducts => [
    if (originalTime case final time?)
      for (final t in _timetable.rows)
        if (t.schedule case final s
            when s.timeOfDay == time &&
                s.weekdays == originalWeekdays &&
                s.validTo != null &&
                !s.anytime &&
                canEditSchedule(t, today))
          ?_productOf(s.productId)?.name,
  ];

  Set<int> get _tickedProducts => {for (final i in _ticked) rows[i].product.id};

  /// Lịch của từng ngày cần xét nếu lưu (theo ngày, đủ 7 thứ khi có lịch theo thứ).
  Map<String, List<Schedule>> _previewDays() =>
      previewEdits(_upcoming.value, edits(), markedToday: _markedToday, today: today);

  /// Lịch của từng ngày cần xét nếu lưu; chưa đổi gì thì gồm cả hôm nay.
  Iterable<(String, List<Schedule>)> _previews() => [
    if (edits().isEmpty) (today, activeOn(_upcoming.value, today)),
    for (final MapEntry(key: day, value: schedules) in _previewDays().entries) (day, schedules),
  ];

  /// Chất sẽ vượt giới hạn an toàn nếu lưu, trong các chất mà sản phẩm đang tích góp vào.
  List<UlFlag> ulFlags() => ulReport().map((r) => r.flag).toList();

  /// Như [ulFlags] kèm các thứ có cờ của từng chất (mặt nạ 7 bit).
  List<({UlFlag flag, int weekdays})> ulReport() {
    if (edits().isEmpty) return const [];
    return _safety.worstUlReport(
      profile: _subject,
      days: _previewDays(),
      products: _catalog.value.products,
      ingredients: _catalog.value.ingredients,
      forProductIds: _tickedProducts,
    );
  }

  /// Lưu ý rồi gợi ý theo quy tắc lịch liên quan sản phẩm đang tích, mỗi quy tắc một mục.
  List<({GroupedScheduleNotice notice, bool suggestion})> notices() {
    final products = _tickedProducts;
    if (products.isEmpty || member != null) return const [];
    final relevant = [
      for (final (day, schedules) in _previews())
        for (final n in _safety.notices(
          day: day,
          schedules: schedules,
          ingredients: _catalog.value.ingredients,
          dayTimes: dayTimes,
        ))
          if (n.productIds.any(products.contains)) n,
    ];
    return [
      for (final (severity, suggestion) in const [('notice', false), ('suggestion', true)])
        for (final g in ScheduleSafetyUseCase.group([
          for (final n in relevant)
            if (n.severity == severity) n,
        ]))
          (notice: g, suggestion: suggestion),
    ];
  }

  /// Các lần liên quan của [notice] kèm tên sản phẩm.
  List<ScheduleNoticePart> noticeDetail(GroupedScheduleNotice notice) => notice.parts((id) => _productOf(id)?.name);

  Future<Result<int>> _apply(List<ScheduleEdit> changes) => _schedules.applyEdits(changes, today: today);

  @override
  void dispose() {
    _upcoming.cancel();
    _day.cancel();
    _catalog.cancel();
    _settings.cancel();
    save.dispose();
    removeAll.dispose();
    super.dispose();
  }
}
