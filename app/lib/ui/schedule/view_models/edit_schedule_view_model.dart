/// ViewModel của màn Đặt lịch uống (PR 6.6a): giờ uống, kiểu lặp (mỗi ngày hay theo thứ), ngày bắt đầu và kết thúc,
/// không giờ cố định (đặc tả planner, đợt 3), cờ vượt giới hạn và lưu ý theo lịch, thêm, sửa, kết thúc lịch.
///
/// Lịch hôm nay thật và lịch chờ áp dụng đọc từ `ScheduleRepository`, sản phẩm và thành phần từ `SupplementRepository`, hồ sơ, giờ trong
/// ngày, đồng ý nhắc giờ từ cache cài đặt. Màn mở nó tạo khi mở và hủy khi màn đóng.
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
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import '../../../domain/repeat_range.dart';
import '../../../domain/timetable.dart';

export '../../../domain/use_cases/schedule_safety_use_case.dart' show GroupedScheduleNotice, ScheduleNoticePart;

class EditScheduleViewModel extends ChangeNotifier {
  EditScheduleViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required this.pack,
    required this.product,
    this.existing,
  }) : _schedules = schedules,
       _safety = ScheduleSafetyUseCase(pack) {
    final today = dayKey(clock.now());
    _today = schedules.watchDay(today, _onData);
    _upcoming = schedules.watchFrom(today, _onData);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(_onData);
    _sets = schedules.watchSets(notifyListeners);
    _timeOfDay = existing?.timeOfDay ?? _defaultTime();
    final ex = existing;
    if (ex != null) {
      _weekly = !ex.daily;
      _weekdays = ex.weekdays;
      _anytime = ex.anytime;
      _remind = ex.anytime && ex.remind;
      _endDay = ex.validTo == null ? null : previousDay(ex.validTo!);
    }
    _start = today;
    save = Command1(_save);
    end = Command0(_end);
  }

  final ScheduleRepository _schedules;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;
  final Product product;

  /// Lịch đang sửa; null khi đặt lịch mới.
  final Schedule? existing;

  late final CacheHandle<ScheduleDay> _today;

  /// Mọi lịch chưa kết thúc tính tới hôm nay, gồm lịch bắt đầu sau hôm nay.
  late final CacheHandle<List<Schedule>> _upcoming;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<ScheduleSetsData> _sets;

  /// Thời gian biểu người dùng chọn cho lịch mới ([_choseNew]: "Thời gian biểu mới"); chưa chọn thì cái đang chạy.
  int? _setId;
  bool _choseNew = false;

  /// Thời gian biểu đang chạy: tại một thời điểm chỉ một cái chạy, hoặc không cái nào (null).
  ScheduleSet? get runningSet {
    for (final s in _sets.value.sets) {
      if (s.enabled) return s;
    }
    return null;
  }

  /// Đặt lịch mới luôn hiện ô "Thời gian biểu" để người dùng thấy lịch đính vào đâu (chủ dự án 07/12/2026); sửa lịch có
  /// sẵn thì không (lịch đã nằm trong thời gian biểu của nó).
  bool get showsSetChoice => existing == null && _sets.loaded;

  /// Các thời gian biểu có sẵn để chọn; ngoài ra có "Thời gian biểu mới".
  List<ScheduleSet> get choiceSets => _sets.value.sets;

  /// Chưa có thời gian biểu nào: ô chỉ có "Thời gian biểu mới".
  bool get noSets => _sets.loaded && _sets.value.sets.isEmpty;

  /// Thời gian biểu đang chọn: cái người dùng chọn, không thì cái đang chạy; null là "Thời gian biểu mới" (cũng là mặc
  /// định khi không cái nào chạy).
  int? get selectedSetId {
    if (_choseNew) return null;
    if (_sets.value.sets.any((s) => s.id == _setId)) return _setId;
    return runningSet?.id;
  }

  /// Thời gian biểu đang chạy sẽ tắt nếu lưu với lựa chọn hiện tại (null: không cái nào bị tắt).
  ScheduleSet? get replacedSet {
    final running = runningSet;
    return running != null && running.id != selectedSetId ? running : null;
  }

  void chooseSet(int? id) {
    _choseNew = id == null;
    _setId = id;
    notifyListeners();
  }

  List<CacheHandle<Object?>?> get _loadHandles => [_today, _upcoming, _catalog, _settings, _sets];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại", không cho lưu khi thiếu dữ liệu để xét.
  bool get loadFailed => anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() => retryFailedLoads(_loadHandles);

  /// Lịch khác của sản phẩm đúng giờ đang chọn và có ngày cùng chạy (phần giao hai khoảng ngày, thứ chung): lưu thì
  /// uống hai lần (như màn Thêm giờ).
  Schedule? get duplicate {
    if (_anytime) return null;
    final today = dayKey(clock.now());
    final draft = _draft(1, _effectiveDay(today));
    for (final t in buildTimetable(_upcoming.value, today).rows) {
      final s = t.schedule;
      if (s.productId == product.id &&
          s.id != existing?.id &&
          s.timeOfDay == _timeOfDay &&
          !s.anytime &&
          canEditSchedule(t, today) &&
          firstSharedDay(s, draft) != null) {
        return s;
      }
    }
    return null;
  }

  /// Đặt lịch mới cho sản phẩm đang tạm dừng: ngày uống lại; null khi không tạm dừng.
  String? get pausedResumeDay {
    if (isEdit) return null;
    for (final group in buildTimetable(_upcoming.value, dayKey(clock.now())).paused) {
      if (group.productId == product.id) return group.resumeDay;
    }
    return null;
  }

  /// Thêm hoặc sửa lịch với số khẩu phần mỗi lần.
  late final Command1<void, double> save;

  /// Kết thúc lịch đang sửa từ hôm nay.
  late final Command0<void> end;

  /// Lần lưu hoặc xóa vừa xong chỉ có hiệu lực từ ngày mai (màn báo người dùng, đặc tả encrypted-db, quyết định 3).
  bool get appliesFromTomorrow => _appliesFromTomorrow;
  bool _appliesFromTomorrow = false;

  late int _timeOfDay;
  bool _timeChosen = false;

  // Kiểu lặp và ngày: mở sửa thì lấy của lịch đang sửa.
  bool _weekly = false;
  int _weekdays = 0;
  bool _anytime = false;
  bool _remind = false;
  late String _start;

  /// Ngày cuối cùng lịch còn hiệu lực (`YYYY-MM-DD`); null: không ngày kết thúc.
  String? _endDay;
  bool _touched = false;

  bool get isEdit => existing != null;
  int get timeOfDay => _timeOfDay;

  /// Theo thứ (false: mỗi ngày).
  bool get weekly => _weekly;

  /// Các thứ đã chọn khi [weekly] (mặt nạ 7 bit, bit 0 là thứ hai).
  int get weekdays => _weekdays;

  /// Theo thứ mà chưa chọn thứ nào: chưa lưu được.
  bool get weekdaysMissing => _weekly && _weekdays == 0;

  /// Mặt nạ thứ sẽ lưu: chọn đủ 7 thứ thì là mỗi ngày.
  int get effectiveWeekdays => _weekly && _weekdays != 0 ? _weekdays : allWeekdays;

  /// Không giờ cố định; khi đó [timeOfDay] là giờ nhắc nếu [remind].
  bool get anytime => _anytime;
  bool get remind => _remind;

  /// Ngày bắt đầu khi thêm lịch (khi sửa, thay đổi áp dụng từ hôm nay).
  String get startDay => _start;
  String? get endDay => _endDay;

  /// Ngày kết thúc sớm nhất chọn được: ngày bắt đầu; sửa thì ngày thay đổi áp dụng.
  String get firstEndDay => isEdit ? _effectiveDay(dayKey(clock.now())) : _start;

  /// Ngày kết thúc trước ngày áp dụng: chưa lưu được.
  bool get endBeforeStart => _endDay != null && _endDay!.compareTo(firstEndDay) < 0;

  /// Người dùng đã đổi kiểu lặp, ngày hay giờ (để hỏi "Bỏ thay đổi?" khi đóng).
  bool get touched => _touched;

  /// Lặp theo thứ có ngày kết thúc mà từ ngày áp dụng tới hết ngày kết thúc không trúng thứ nào đã chọn: lưu thì lịch
  /// không có lần nào (rà soát luồng 21/12/2026, mục 5).
  bool get noRunInRange =>
      _weekly &&
      _weekdays != 0 &&
      _endDay != null &&
      !endBeforeStart &&
      firstRunDay(effectiveWeekdays, _effectiveDay(dayKey(clock.now())), _endDay) == null;

  bool get canSave =>
      _loadHandles.every((h) => h?.loaded ?? false) && !weekdaysMissing && !endBeforeStart && !noRunInRange;

  void setWeekly(bool weekly) {
    _weekly = weekly;
    _touched = true;
    notifyListeners();
  }

  void toggleWeekday(int index) {
    _weekdays ^= 1 << index;
    _touched = true;
    notifyListeners();
  }

  void setAnytime(bool anytime) {
    _anytime = anytime;
    _touched = true;
    notifyListeners();
  }

  void setRemind(bool remind) {
    _remind = remind;
    _touched = true;
    notifyListeners();
  }

  void setStartDay(String day) {
    _start = day;
    _touched = true;
    notifyListeners();
  }

  void setEndDay(String? day) {
    _endDay = day;
    _touched = true;
    notifyListeners();
  }

  /// Người dùng đã tự chọn giờ (giờ mặc định theo giờ trong ngày thì không tính).
  bool get timeChosen => _timeChosen;
  DayTimesSettings get dayTimes => _settings.value.dayTimes;
  bool get caution => _settings.value.caution;
  bool get notificationsEnabled => _settings.value.notificationConsent != null;

  /// Mời bật nhắc giờ sau khi lưu: chỉ một lần.
  bool get inviteReminders => _settings.value.inviteReminders;

  /// Giờ mặc định: bữa chính đang bật đầu tiên chưa có lịch ([taken]) của sản phẩm, bữa nào cũng có thì bữa đầu; tắt
  /// cả ba thì giờ hiện tại (rà soát UX 04/12/2026, mục 26).
  static int defaultTimeOfDay(DayTimesSettings s, {Set<int> taken = const {}}) {
    final meals = [if (s.hasBreakfast) s.breakfast, if (s.hasLunch) s.lunch, if (s.hasDinner) s.dinner];
    if (meals.isNotEmpty) return meals.firstWhere((m) => !taken.contains(m), orElse: () => meals.first);
    final now = clock.now();
    return now.hour * 60 + now.minute;
  }

  /// Giờ các lịch của sản phẩm lúc mở màn (hôm nay và lịch chờ áp dụng); đọc một lần để lịch vừa lưu không đổi giờ
  /// mặc định.
  Set<int>? _takenAtOpen;

  int _defaultTime() {
    if (_takenAtOpen == null && _today.loaded && _upcoming.loaded) {
      _takenAtOpen = {
        for (final s in [..._today.value.schedules, ..._upcoming.value.where((s) => s.validTo == null)])
          if (s.productId == product.id) s.timeOfDay,
      };
    }
    return defaultTimeOfDay(dayTimes, taken: _takenAtOpen ?? const {});
  }

  /// Lịch mới chưa chọn giờ: giờ mặc định khi cài đặt và lịch đọc xong.
  void _onData() {
    if (existing == null && !_timeChosen && _settings.loaded) _timeOfDay = _defaultTime();
    notifyListeners();
  }

  void setTimeOfDay(int minutes) {
    _timeChosen = true;
    _timeOfDay = minutes;
    notifyListeners();
  }

  /// Ngày thay đổi bắt đầu nếu lưu, theo quy tắc của CSDL: lịch mới từ ngày bắt đầu đã chọn; lịch đang sửa mà hôm nay đã đánh dấu
  /// thì từ ngày mai; lịch chưa bắt đầu thì không sớm hơn ngày bắt đầu.
  String _effectiveDay(String today) {
    final ex = existing;
    if (ex == null) return _start.compareTo(today) > 0 ? _start : today;
    final marked = _today.value.occurrences.any((o) => o.scheduleId == ex.id && o.day == today);
    final from = marked ? nextDay(today) : today;
    return from.compareTo(ex.validFrom) < 0 ? ex.validFrom : from;
  }

  /// Lịch của từng ngày bị ảnh hưởng nếu lưu: từ ngày thay đổi bắt đầu, mỗi mốc lịch khác bắt đầu hay kết thúc (kể cả
  /// xa hơn 7 ngày), khoảng có lịch theo thứ thì đủ 7 thứ; chỉ ngày lịch này chạy. Lịch đang sửa được thay bằng lịch
  /// theo giờ đang chọn và [servings].
  Map<String, List<Schedule>> previews(double servings) {
    final today = dayKey(clock.now());
    final from = _effectiveDay(today);
    final draft = _draft(servings, from);
    final target = selectedSetId;
    final changingSet = existing == null && target != runningSet?.id;
    final schedules = changingSet
        ? [
            for (final s in _sets.value.suspended)
              if (s.setId == target) s.withValidTo(s.suspendedTo),
          ]
        : _upcoming.value;
    final others = [
      for (final s in schedules)
        if (s.id != existing?.id) s,
    ];
    return {
      for (final day in scheduleChangeDays([...others, draft], from, include: draft.runsOn))
        day: [
          for (final s in others)
            if (s.runsOn(day)) s,
          draft,
        ],
    };
  }

  /// Thành phần của sản phẩm, để ghi lượng chất dưới ô lượng.
  List<ProductIngredient> get ingredients => _catalog.value.ingredients[product.id] ?? const [];

  /// Lịch như đang nhập, bắt đầu từ [from].
  Schedule _draft(double servings, String from) => Schedule(
    existing?.id ?? -1,
    product.id,
    _timeOfDay,
    servings,
    from,
    _endDay == null ? null : nextDay(_endDay!),
    weekdays: effectiveWeekdays,
    anytime: _anytime,
    remind: _remind || !_anytime,
  );

  /// Chất của sản phẩm đang lưu sẽ vượt giới hạn an toàn theo tổng lịch nếu lưu, xét mọi ngày của [previews]; mỗi chất
  /// lấy ngày có lượng nhiều nhất. Chất vượt mà sản phẩm này không góp vào thì không cảnh báo ở đây.
  List<UlFlag> ulFlags(double servings) => ulReport(servings).map((r) => r.flag).toList();

  /// Như [ulFlags] kèm các thứ có cờ của từng chất (mặt nạ 7 bit).
  List<({UlFlag flag, int weekdays})> ulReport(double servings) => _safety.worstUlReport(
    profile: _settings.value.profile,
    days: previews(servings),
    products: _catalog.value.products,
    ingredients: _catalog.value.ingredients,
    forProductIds: {product.id},
  );

  /// Lưu ý rồi gợi ý theo quy tắc lịch liên quan sản phẩm này (mọi ngày của [previews]), mỗi quy tắc một mục.
  List<({GroupedScheduleNotice notice, bool suggestion})> notices(double servings) {
    final relevant = [
      for (final MapEntry(key: day, value: schedules) in previews(servings).entries)
        for (final n in _safety.notices(
          day: day,
          schedules: schedules,
          ingredients: _catalog.value.ingredients,
          dayTimes: dayTimes,
        ))
          if (n.productIds.contains(product.id)) n,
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
  List<ScheduleNoticePart> noticeDetail(GroupedScheduleNotice notice) => notice.parts(_productName);

  String? _productName(int id) {
    if (id == product.id) return product.name;
    for (final s in _catalog.value.products) {
      if (s.product.id == id) return s.product.name;
    }
    return null;
  }

  Future<Result<void>> _save(double servings) async {
    final today = dayKey(clock.now());
    final ex = existing;
    final validTo = _endDay == null ? null : nextDay(_endDay!);
    if (ex == null) {
      // Lịch mới luôn vào thời gian biểu đã chọn (mặc định cái đang chạy). Cái có sẵn không chạy thì bật nó (cái đang
      // chạy tắt). "Thời gian biểu mới" khi đã có thời gian biểu: tạo cái mới, chạy ngay. Chưa có cái nào thì để kho dữ
      // liệu tạo thời gian biểu mặc định. Bật hay tạo cùng một giao dịch với lịch: lưu lỗi thì cái đang chạy vẫn chạy.
      final target = selectedSetId;
      return _schedules.addSchedule(
        product.id,
        _timeOfDay,
        servings,
        // Lần hôm nay ở đúng giờ này đã đánh dấu rồi bỏ lịch: bắt đầu từ ngày mai để hôm nay không có hai lần.
        validFrom: !_anytime && _start == today
            ? newScheduleStart(_upcoming.value, product.id, _timeOfDay, today)
            : _start,
        validTo: validTo,
        weekdays: effectiveWeekdays,
        anytime: _anytime,
        remind: _remind || !_anytime,
        setId: target,
        enableSet: target != null && target != runningSet?.id,
        newSetName: target == null && !noSets && _sets.loaded ? _freeSetName() : null,
        today: today,
      );
    }
    final result = await _schedules.updateSchedule(
      ex.id,
      timeOfDay: _timeOfDay,
      servings: servings,
      weekdays: effectiveWeekdays,
      anytime: _anytime,
      remind: _remind || !_anytime,
      end: ScheduleEnd(validTo),
      today: today,
    );
    if (result case Ok(:final value)) _appliesFromTomorrow = value.effectiveFrom == nextDay(today);
    return result;
  }

  /// Tên cho thời gian biểu mới: [defaultScheduleSetName], trùng tên cái đã có (không phân biệt hoa thường) thì thêm số.
  String _freeSetName() {
    final taken = {for (final s in _sets.value.sets) s.name.trim().toLowerCase()};
    var name = defaultScheduleSetName;
    for (var n = 2; taken.contains(name.toLowerCase()); n++) {
      name = '$defaultScheduleSetName $n';
    }
    return name;
  }

  Future<Result<void>> _end() async {
    final ex = existing!;
    final today = dayKey(clock.now());
    final result = await _schedules.endSchedule(ex.id, today: today);
    // Lịch chưa bắt đầu thì xóa là mất ngay, không có gì phải chờ tới ngày mai.
    if (result case Ok(:final value)) {
      _appliesFromTomorrow = ex.validFrom.compareTo(today) <= 0 && value.compareTo(today) > 0;
    }
    return result;
  }

  @override
  void dispose() {
    _today.cancel();
    _upcoming.cancel();
    _catalog.cancel();
    _settings.cancel();
    _sets.cancel();
    save.dispose();
    end.dispose();
    super.dispose();
  }
}
