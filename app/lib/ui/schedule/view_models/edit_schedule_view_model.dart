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
    _today = schedules.watchDay(dayKey(clock.now()), notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(_onSettings);
    _timeOfDay = existing?.timeOfDay ?? defaultTimeOfDay(dayTimes);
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

  /// Giờ mặc định: bữa chính đầu tiên đang bật; tắt cả ba thì giờ hiện tại.
  static int defaultTimeOfDay(DayTimesSettings s) {
    if (s.hasBreakfast) return s.breakfast;
    if (s.hasLunch) return s.lunch;
    if (s.hasDinner) return s.dinner;
    final now = clock.now();
    return now.hour * 60 + now.minute;
  }

  /// Lịch mới chưa chọn giờ: giờ mặc định theo giờ trong ngày khi cài đặt đọc xong.
  void _onSettings() {
    if (existing == null && !_timeChosen && _settings.loaded) _timeOfDay = defaultTimeOfDay(dayTimes);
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

  /// Lưu ý và gợi ý theo quy tắc lịch, chỉ những điều liên quan sản phẩm này.
  List<ScheduleNotice> notices(double servings) => [
    for (final n in _safety.notices(
      schedules: preview(servings),
      ingredients: _catalog.value.ingredients,
      dayTimes: dayTimes,
    ))
      if (n.productIds.contains(product.id)) n,
  ];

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
