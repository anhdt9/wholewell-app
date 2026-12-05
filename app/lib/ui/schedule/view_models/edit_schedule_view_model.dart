/// ViewModel của màn Đặt lịch uống (PR 6.6a): giờ uống, cờ vượt giới hạn và lưu ý theo lịch, thêm, sửa, kết thúc lịch.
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
    _timeOfDay = existing?.timeOfDay ?? _defaultTime();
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

  /// Thêm hoặc sửa lịch với số khẩu phần mỗi lần.
  late final Command1<void, double> save;

  /// Kết thúc lịch đang sửa từ hôm nay.
  late final Command0<void> end;

  /// Lần lưu hoặc xóa vừa xong chỉ có hiệu lực từ ngày mai (màn báo người dùng, đặc tả encrypted-db, quyết định 3).
  bool get appliesFromTomorrow => _appliesFromTomorrow;
  bool _appliesFromTomorrow = false;

  late int _timeOfDay;
  bool _timeChosen = false;

  bool get isEdit => existing != null;
  int get timeOfDay => _timeOfDay;

  /// Người dùng đã tự chọn giờ (giờ mặc định theo giờ trong ngày thì không tính).
  bool get timeChosen => _timeChosen;
  DayTimesSettings get dayTimes => _settings.value.dayTimes;
  bool get caution => _settings.value.caution;
  bool get notificationsEnabled => _settings.value.notificationConsent != null;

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

  /// Ngày thay đổi bắt đầu nếu lưu, theo quy tắc của CSDL: lịch mới từ hôm nay; lịch đang sửa mà hôm nay đã đánh dấu
  /// thì từ ngày mai; lịch chưa bắt đầu thì không sớm hơn ngày bắt đầu.
  String _effectiveDay(String today) {
    final ex = existing;
    if (ex == null) return today;
    final marked = _today.value.occurrences.any((o) => o.scheduleId == ex.id && o.day == today);
    final from = marked ? nextDay(today) : today;
    return from.compareTo(ex.validFrom) < 0 ? ex.validFrom : from;
  }

  /// Lịch của từng ngày bị ảnh hưởng nếu lưu: ngày thay đổi bắt đầu và, khi đó là hôm nay, cả ngày mai (các thay đổi
  /// đang chờ đã áp dụng). Lịch đang sửa được thay bằng lịch theo giờ đang chọn và [servings].
  Map<String, List<Schedule>> previews(double servings) {
    final today = dayKey(clock.now());
    final from = _effectiveDay(today);
    final draft = Schedule(existing?.id ?? -1, product.id, _timeOfDay, servings, from, null);
    return {
      for (final day in [from, if (from == today) nextDay(today)])
        day: [
          for (final s in _upcoming.value)
            if (s.id != existing?.id && _activeOn(s, day)) s,
          draft,
        ],
    };
  }

  static bool _activeOn(Schedule s, String day) =>
      s.validFrom.compareTo(day) <= 0 && (s.validTo == null || s.validTo!.compareTo(day) > 0);

  /// Chất của sản phẩm đang lưu sẽ vượt giới hạn an toàn theo tổng lịch nếu lưu, xét mọi ngày của [previews]; mỗi chất
  /// lấy ngày có lượng nhiều nhất. Chất vượt mà sản phẩm này không góp vào thì không cảnh báo ở đây.
  List<UlFlag> ulFlags(double servings) {
    final worst = <String, UlFlag>{};
    for (final schedules in previews(servings).values) {
      for (final f in _safety.ulFlags(
        profile: _settings.value.profile,
        schedules: schedules,
        products: _catalog.value.products,
        ingredients: _catalog.value.ingredients,
        forProductId: product.id,
      )) {
        final seen = worst[f.nutrientId];
        if (seen == null || f.amount > seen.amount) worst[f.nutrientId] = f;
      }
    }
    final flags = worst.values.toList();
    sortUlFlags(flags);
    return flags;
  }

  /// Lưu ý rồi gợi ý theo quy tắc lịch liên quan sản phẩm này (mọi ngày của [previews]), mỗi quy tắc một mục.
  List<({GroupedScheduleNotice notice, bool suggestion})> notices(double servings) {
    final relevant = [
      for (final schedules in previews(servings).values)
        for (final n in _safety.notices(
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
    if (ex == null) return _schedules.addSchedule(product.id, _timeOfDay, servings, validFrom: today);
    final result = await _schedules.updateSchedule(ex.id, timeOfDay: _timeOfDay, servings: servings, today: today);
    if (result case Ok(:final value)) _appliesFromTomorrow = value.effectiveFrom.compareTo(today) > 0;
    return result;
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
    save.dispose();
    end.dispose();
    super.dispose();
  }
}
