/// ViewModel của màn Thời gian biểu uống (đặc tả planner, đợt 1): lịch cả ngày theo giờ, lịch đang tạm dừng, cảnh báo
/// giới hạn và lưu ý theo lịch hôm nay; tạo ViewModel cho màn một giờ và các bảng tạm dừng.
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
import '../../common/view_models/schedule_pause_view_model.dart';
import 'edit_schedule_view_model.dart';
import 'time_slot_view_model.dart';

export '../../../domain/timetable.dart';
export '../../common/view_models/schedule_pause_view_model.dart';
export 'time_slot_view_model.dart';

/// Vấn đề của tên thời gian biểu ([TimetableViewModel.checkSetName]).
enum SetNameProblem { empty, tooLong, taken }

/// Số ký tự tối đa của tên thời gian biểu.
const maxSetNameLength = 40;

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
    _sets = schedules.watchSets(notifyListeners);
    _bindDay(dayKey(clock.now()));
    createSet = Command1((a) => _schedulesRepo.createSet(a.name, copyFrom: a.copyFrom, today: today));
    renameSet = Command1((a) => _schedulesRepo.renameSet(a.id, a.name));
    toggleSet = Command1((a) => _schedulesRepo.setSetEnabled(a.id, a.enabled, today: today));
    deleteSet = Command1((id) => _schedulesRepo.deleteSet(id, today: today));
    undoDeleteSet = Command1(_schedulesRepo.undoDeleteSet);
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
  late final CacheHandle<ScheduleSetsData> _sets;
  bool _disposed = false;

  /// Tạo thời gian biểu `name`; `copyFrom`: chép lịch từ một thời gian biểu. Trả mã mới.
  late final Command1<int, ({String name, int? copyFrom})> createSet;

  late final Command1<void, ({int id, String name})> renameSet;

  /// Bật hoặc tắt một thời gian biểu.
  late final Command1<void, ({int id, bool enabled})> toggleSet;

  /// Xóa một thời gian biểu; trả dữ liệu để Hoàn tác.
  late final Command1<ScheduleSetDeletion, int> deleteSet;

  late final Command1<void, ScheduleSetDeletion> undoDeleteSet;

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

  bool get loaded => _upcoming.loaded && _catalog.loaded && _settings.loaded && _sets.loaded;
  bool get failed => _upcoming.error != null || _catalog.error != null || _sets.error != null;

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

  /// Đã xác nhận giờ trong ngày (trước lần đặt lịch đầu tiên phải xác nhận).
  bool get dayTimesConfirmed => _settings.value.dayTimes.dayTimesConfirmed;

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

  /// Các thời gian biểu theo thứ tự, mỗi cái kèm bản dựng giờ của nó (đặc tả timetables).
  List<ScheduleSetSection> get sections => buildScheduleSetSections(
    sets: _sets.value.sets,
    upcoming: _upcoming.value,
    suspended: _sets.value.suspended,
    today: today,
  );

  /// Thời gian biểu đang bật.
  List<ScheduleSet> get enabledSets => [
    for (final s in _sets.value.sets)
      if (s.enabled) s,
  ];

  /// Tên đã cắt khoảng trắng có dùng được không ([exceptId]: chính thời gian biểu đang đổi tên); null là dùng được.
  SetNameProblem? checkSetName(String raw, {int? exceptId}) {
    final name = raw.trim();
    if (name.isEmpty) return SetNameProblem.empty;
    if (name.runes.length > maxSetNameLength) return SetNameProblem.tooLong;
    for (final s in _sets.value.sets) {
      if (s.id != exceptId && s.name.toLowerCase() == name.toLowerCase()) return SetNameProblem.taken;
    }
    return null;
  }

  /// Tên của thời gian biểu [id] ('' khi không còn).
  String setName(int id) {
    for (final s in _sets.value.sets) {
      if (s.id == id) return s.name;
    }
    return '';
  }

  /// Các thời gian biểu đang bật khác [setId] có cùng sản phẩm và giờ với một lịch của [setId] (lượng cộng dồn); trả tên
  /// thời gian biểu trùng đầu tiên, null khi không trùng.
  String? overlapWith(int setId) {
    final all = _upcoming.value;
    final enabled = {for (final s in enabledSets) s.id};
    for (final mine in all) {
      if (mine.setId != setId || !scheduleNotEnded(mine, today)) continue;
      for (final other in all) {
        if (other.setId != setId &&
            enabled.contains(other.setId) &&
            scheduleNotEnded(other, today) &&
            other.productId == mine.productId &&
            other.timeOfDay == mine.timeOfDay &&
            other.anytime == mine.anytime) {
          return setName(other.setId);
        }
      }
    }
    return null;
  }

  /// Màn Thêm giờ (hoặc Sửa giờ [timeOfDay]) của thời gian biểu [setId]. Bên gọi hủy ViewModel khi màn đóng.
  TimeSlotViewModel createSlot([int? timeOfDay, int? setId]) => TimeSlotViewModel(
    schedules: _schedulesRepo,
    supplements: _supplementsRepo,
    settings: _settingsRepo,
    pack: pack,
    originalTime: timeOfDay,
    setId: setId,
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
    _sets.cancel();
    createSet.dispose();
    renameSet.dispose();
    toggleSet.dispose();
    deleteSet.dispose();
    undoDeleteSet.dispose();
    super.dispose();
  }
}
