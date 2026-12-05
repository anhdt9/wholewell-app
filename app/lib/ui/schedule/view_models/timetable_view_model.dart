/// ViewModel của màn Thời gian biểu uống (đặc tả planner, đợt 1): lịch cả ngày theo giờ, lịch đang tạm dừng, cảnh báo
/// giới hạn và lưu ý theo lịch hôm nay; tạo ViewModel cho màn một giờ và các bảng tạm dừng.
library;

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
import '../../common/view_models/schedule_pause_view_model.dart';
import 'edit_schedule_view_model.dart';
import 'time_slot_view_model.dart';

export '../../../domain/timetable.dart';
export '../../common/view_models/schedule_pause_view_model.dart';
export 'time_slot_view_model.dart';

class TimetableViewModel extends ChangeNotifier {
  TimetableViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required this.pack,
  }) : _schedulesRepo = schedules,
       _supplementsRepo = supplements,
       _settingsRepo = settings,
       _safety = ScheduleSafetyUseCase(pack) {
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
    _bindDay(dayKey(clock.now()));
  }

  final ScheduleRepository _schedulesRepo;
  final SupplementRepository _supplementsRepo;
  final SettingsRepository _settingsRepo;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Hôm nay (`YYYY-MM-DD`); đổi khi qua nửa đêm ([refresh]).
  late String today;

  late CacheHandle<List<Schedule>> _upcoming;
  late CacheHandle<ScheduleDay> _day;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  bool _disposed = false;

  void _bindDay(String day) {
    today = day;
    _upcoming = _schedulesRepo.watchFrom(day, notifyListeners);
    _day = _schedulesRepo.watchDay(day, notifyListeners);
  }

  /// App trở lại: qua ngày thì chuyển sang lịch của ngày mới.
  void refresh() {
    if (_disposed) return;
    final day = dayKey(clock.now());
    if (day != today) {
      _upcoming.cancel();
      _day.cancel();
      _bindDay(day);
    }
    notifyListeners();
  }

  bool get loaded => _upcoming.loaded && _catalog.loaded && _settings.loaded;
  bool get failed => _upcoming.error != null || _catalog.error != null;

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    try {
      await _catalog.refresh();
      await _upcoming.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    if (!_disposed) notifyListeners();
  }

  Timetable get timetable => buildTimetable(_upcoming.value, today);

  bool get hasProducts => _catalog.value.products.isNotEmpty;

  Product? productOf(int id) {
    for (final s in _catalog.value.products) {
      if (s.product.id == id) return s.product;
    }
    return null;
  }

  bool get caution => _settings.value.caution;

  /// Đã xác nhận giờ trong ngày (trước lần đặt lịch đầu tiên phải xác nhận).
  bool get dayTimesConfirmed => _settings.value.dayTimes.dayTimesConfirmed;

  /// Chất vượt giới hạn an toàn theo tổng lịch hôm nay.
  List<UlFlag> get ulFlags => _safety.ulFlags(
    profile: _settings.value.profile,
    schedules: _day.value.schedules,
    products: _catalog.value.products,
    ingredients: _catalog.value.ingredients,
  );

  /// Lưu ý theo lịch hôm nay (không gồm gợi ý), mỗi quy tắc một mục.
  List<GroupedScheduleNotice> get notices => ScheduleSafetyUseCase.group([
    for (final n in _safety.notices(
      schedules: _day.value.schedules,
      ingredients: _catalog.value.ingredients,
      dayTimes: _settings.value.dayTimes,
    ))
      if (n.severity == 'notice') n,
  ]);

  List<ScheduleNoticePart> noticeDetail(GroupedScheduleNotice notice) => notice.parts((id) => productOf(id)?.name);

  /// Màn Đặt lịch của sản phẩm để sửa lịch [schedule]; null khi sản phẩm không còn. Bên gọi hủy ViewModel khi màn đóng.
  EditScheduleViewModel? createEditSchedule(Schedule schedule) {
    final product = productOf(schedule.productId);
    if (product == null) return null;
    return EditScheduleViewModel(
      schedules: _schedulesRepo,
      supplements: _supplementsRepo,
      settings: _settingsRepo,
      pack: pack,
      product: product,
      existing: schedule,
    );
  }

  /// Màn Thêm giờ (hoặc Sửa giờ [timeOfDay]). Bên gọi hủy ViewModel khi màn đóng.
  TimeSlotViewModel createSlot([int? timeOfDay]) => TimeSlotViewModel(
    schedules: _schedulesRepo,
    supplements: _supplementsRepo,
    settings: _settingsRepo,
    pack: pack,
    originalTime: timeOfDay,
  );

  /// Bảng tạm dừng. Bên gọi hủy ViewModel khi bảng đóng.
  SchedulePauseViewModel createPause() => SchedulePauseViewModel(
    schedules: _schedulesRepo,
    supplements: _supplementsRepo,
    settings: _settingsRepo,
    pack: pack,
  );

  @override
  void dispose() {
    _disposed = true;
    _upcoming.cancel();
    _day.cancel();
    _catalog.cancel();
    _settings.cancel();
    super.dispose();
  }
}
