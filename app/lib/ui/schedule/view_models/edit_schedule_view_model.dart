/// ViewModel của màn Đặt lịch uống (PR 6.6a): giờ uống, cờ vượt giới hạn và lưu ý theo lịch, thêm, sửa, kết thúc lịch.
///
/// Lịch hôm nay thật đọc từ `ScheduleRepository`, sản phẩm và thành phần từ `SupplementRepository`, hồ sơ, giờ trong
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
    _today = schedules.watchDay(dayKey(clock.now()), _onData);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(_onData);
    _timeOfDay = existing?.timeOfDay ?? _defaultTime();
    save = Command1(_save);
    end = Command0(() => _schedules.endSchedule(existing!.id, today: dayKey(clock.now())));
  }

  final ScheduleRepository _schedules;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;
  final Product product;

  /// Lịch đang sửa; null khi đặt lịch mới.
  final Schedule? existing;

  late final CacheHandle<ScheduleDay> _today;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;

  /// Thêm hoặc sửa lịch với số khẩu phần mỗi lần.
  late final Command1<void, double> save;

  /// Kết thúc lịch đang sửa từ hôm nay.
  late final Command0<void> end;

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

  /// Giờ các lịch của sản phẩm lúc mở màn; đọc một lần để lịch vừa lưu không đổi giờ mặc định.
  Set<int>? _takenAtOpen;

  int _defaultTime() {
    if (_takenAtOpen == null && _today.loaded) {
      _takenAtOpen = {
        for (final s in _today.value.schedules)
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

  /// Lịch hôm nay nếu lưu: thay lịch đang sửa bằng lịch theo giờ đang chọn và [servings].
  List<Schedule> preview(double servings) => [
    for (final cur in _today.value.schedules)
      if (cur.id != existing?.id) cur,
    Schedule(existing?.id ?? -1, product.id, _timeOfDay, servings, dayKey(clock.now()), null),
  ];

  /// Chất vượt giới hạn an toàn theo lịch hôm nay nếu lưu.
  List<UlFlag> ulFlags(double servings) => _safety.ulFlags(
    profile: _settings.value.profile,
    schedules: preview(servings),
    products: _catalog.value.products,
    ingredients: _catalog.value.ingredients,
  );

  /// Lưu ý rồi gợi ý theo quy tắc lịch liên quan sản phẩm này, mỗi quy tắc một mục.
  List<({GroupedScheduleNotice notice, bool suggestion})> notices(double servings) {
    final relevant = [
      for (final n in _safety.notices(
        schedules: preview(servings),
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

  Future<Result<void>> _save(double servings) {
    final today = dayKey(clock.now());
    final ex = existing;
    return ex == null
        ? _schedules.addSchedule(product.id, _timeOfDay, servings, validFrom: today)
        : _schedules.updateSchedule(ex.id, timeOfDay: _timeOfDay, servings: servings, today: today);
  }

  @override
  void dispose() {
    _today.cancel();
    _catalog.cancel();
    _settings.cancel();
    save.dispose();
    end.dispose();
    super.dispose();
  }
}
