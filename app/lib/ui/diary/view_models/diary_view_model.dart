/// ViewModel của tab Nhật ký (PR 6.4): món, lần uống bổ sung, nước, buổi tập của ngày đang xem.
///
/// Ngày đọc từ `ViewedDayRepository`, dữ liệu từ cache của `JournalDayRepository` (đổi ngày thì nghe ngày mới), hồ sơ
/// (tính calo buổi tập) từ cache cài đặt. Chỉ bắt đầu nghe khi tab được mở (`activate`), để không thêm truy vấn lúc
/// khởi động.
///
/// Xếp theo bữa (mặc định) hoặc theo giờ (đặc tả diary-sort): lựa chọn nhớ trong trạng thái giao diện; danh sách theo
/// giờ dựng ở [DiaryViewModel.timeline].
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../food/view_models/edit_food_view_model.dart';

/// Một mục trong danh sách theo giờ của Nhật ký.
sealed class DiaryItem {
  const DiaryItem();

  /// Giờ dùng để xếp (món, nước: giờ ghi; bổ sung: giờ uống; buổi tập: giờ bắt đầu).
  DateTime get at;

  /// Thứ tự khi cùng giờ: món, bổ sung, nước, buổi tập.
  int get _kindOrder;
}

final class DiaryFoodItem extends DiaryItem {
  const DiaryFoodItem(this.entry);
  final FoodEntry entry;
  @override
  DateTime get at => entry.at;
  @override
  int get _kindOrder => 0;
}

final class DiaryDoseItem extends DiaryItem {
  const DiaryDoseItem(this.entry);
  final DoseEntry entry;
  @override
  DateTime get at => entry.at;
  @override
  int get _kindOrder => 1;
}

final class DiaryWaterItem extends DiaryItem {
  const DiaryWaterItem(this.entry);
  final WaterRecord entry;
  @override
  DateTime get at => entry.at;
  @override
  int get _kindOrder => 2;
}

final class DiaryWorkoutItem extends DiaryItem {
  const DiaryWorkoutItem(this.entry);
  final WorkoutRecord entry;
  @override
  DateTime get at => entry.startAt;
  @override
  int get _kindOrder => 3;
}

class DiaryViewModel extends ChangeNotifier {
  DiaryViewModel({
    required ViewedDayRepository viewedDay,
    required JournalDayRepository journalDay,
    required SettingsRepository settings,
    required FoodRepository food,
    required this.pack,
  }) : _viewedDay = viewedDay,
       _journalDay = journalDay,
       _food = food,
       _settingsRepo = settings {
    deletes = Command0(_flushDeletes);
  }

  final ViewedDayRepository _viewedDay;
  final JournalDayRepository _journalDay;
  final FoodRepository _food;
  final SettingsRepository _settingsRepo;

  /// Gói dữ liệu: tên hoạt động, MET để tính calo buổi tập.
  final ReferencePack pack;

  CacheHandle<DayJournalData>? _day;
  CacheHandle<List<WaterRecord>>? _water;
  CacheHandle<SettingsData>? _settings;

  /// Xóa theo hàng đợi: vuốt nhiều mục liền nhau thì không mục nào bị bỏ (Command bỏ lời gọi khi đang chạy).
  /// Kết quả là lỗi của lần xóa hỏng gần nhất trong đợt.
  late final Command0<void> deletes;
  final _pending = <({bool dose, int id})>[];
  final _hiddenDoses = <int>{};
  final _hiddenWorkouts = <int>{};
  int _failedDeletes = 0;

  /// Số lần xóa hỏng. Màn gắn vào key của mục vuốt để xóa: mục hiện lại sau khi xóa hỏng là phần tử mới, không phải
  /// `Dismissible` đã vuốt (Flutter không cho phần tử đã vuốt ở lại trong cây).
  int get failedDeletes => _failedDeletes;

  /// Bắt đầu nghe (gọi lại không sao).
  void activate() {
    if (_settings != null) return;
    _settings = _settingsRepo.watch(notifyListeners);
    _viewedDay.addListener(_onDayChanged);
    _watchDay();
  }

  void _watchDay() {
    final old = _day;
    final oldWater = _water;
    _day = _journalDay.watchDay(_viewedDay.day, _onData);
    _water = _journalDay.watchWater(_viewedDay.day, notifyListeners);
    old?.cancel();
    oldWater?.cancel();
  }

  void _onDayChanged() {
    _watchDay();
    notifyListeners();
  }

  void _onData() {
    final d = _data;
    _hiddenDoses.removeWhere((id) => !d.doses.any((x) => x.id == id));
    _hiddenWorkouts.removeWhere((id) => !d.workouts.any((x) => x.id == id));
    notifyListeners();
  }

  DayJournalData get _data => _day?.value ?? DayJournalData.empty;

  /// Đã đọc xong nhật ký, nước và cài đặt của ngày đang xem (rà soát 03/12, L4).
  bool get loaded => (_day?.loaded ?? false) && (_water?.loaded ?? false) && (_settings?.loaded ?? false);

  DateTime get day => _viewedDay.day;

  /// Đang bật "Ẩn số calo".
  bool get hideCalories => _settings?.value.hideCalories ?? false;
  List<FoodEntry> get foods => _data.foods;
  List<DoseEntry> get doses => [
    for (final d in _data.doses)
      if (!_hiddenDoses.contains(d.id)) d,
  ];
  List<WaterRecord> get waters => _water?.value ?? const [];
  double get waterTotalMl => waters.fold<double>(0, (s, w) => s + w.ml);
  List<WorkoutRecord> get workouts => [
    for (final w in _data.workouts)
      if (!_hiddenWorkouts.contains(w.id)) w,
  ];

  bool? _sortOverride;

  /// Đang xếp theo giờ (đặc tả diary-sort); mặc định theo bữa.
  bool get sortByTime => _sortOverride ?? (_settings?.value.uiState[UiStateKeys.diarySort] == 'time');

  /// Đổi cách xếp: đổi ngay trên màn và nhớ cho lần sau; ghi lỗi thì vẫn giữ trong phiên này.
  Future<void> setSortByTime(bool byTime) async {
    if (byTime == sortByTime) return;
    _sortOverride = byTime;
    notifyListeners();
    await _settingsRepo.setDiarySort(byTime: byTime);
  }

  /// Các mục đang hiện theo bộ lọc, xếp theo giờ tăng dần; cùng giờ thì món, bổ sung, nước, buổi tập, rồi theo thứ
  /// tự ghi.
  List<DiaryItem> timeline({required bool food, required bool supplement, required bool water, required bool workout}) {
    final items = <DiaryItem>[
      if (food)
        for (final f in foods) DiaryFoodItem(f),
      if (supplement)
        for (final d in doses) DiaryDoseItem(d),
      if (water)
        for (final w in waters) DiaryWaterItem(w),
      if (workout)
        for (final w in workouts) DiaryWorkoutItem(w),
    ];
    final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
    indexed.sort((a, b) {
      final c = a.$2.at.compareTo(b.$2.at);
      if (c != 0) return c;
      final k = a.$2._kindOrder.compareTo(b.$2._kindOrder);
      return k != 0 ? k : a.$1.compareTo(b.$1);
    });
    return [for (final (_, it) in indexed) it];
  }

  /// ViewModel của màn Sửa món (màn hủy khi đóng).
  EditFoodViewModel createEditFood(FoodEntry entry) =>
      EditFoodViewModel(food: _food, settings: _settingsRepo, entry: entry);

  /// Tên hoạt động theo gói (chưa có thì mã hoạt động).
  String activityName(String code) => pack.activities[code]?.nameVi ?? code;

  /// Calo tiêu hao của buổi tập; null khi chưa có hồ sơ cơ thể.
  double? kcalFor(WorkoutEntry w) {
    final p = _settings?.value.profile;
    return p == null ? null : workoutKcal(pack, p, w);
  }

  /// Xóa lần uống bổ sung: ẩn ngay, xóa lỗi thì hiện lại (lỗi ở [deletes]).
  void deleteDose(int id) => _enqueueDelete(dose: true, id: id);

  /// Xóa buổi tập: ẩn ngay, xóa lỗi thì hiện lại (lỗi ở [deletes]).
  void deleteWorkout(int id) => _enqueueDelete(dose: false, id: id);

  void _enqueueDelete({required bool dose, required int id}) {
    (dose ? _hiddenDoses : _hiddenWorkouts).add(id);
    _pending.add((dose: dose, id: id));
    notifyListeners();
    unawaited(deletes.execute());
  }

  Future<Result<void>> _flushDeletes() async {
    Result<void> last = const Result.ok(null);
    while (_pending.isNotEmpty) {
      final p = _pending.removeAt(0);
      final r = p.dose ? await _journalDay.deleteDose(p.id) : await _journalDay.deleteWorkout(p.id);
      if (r is Err<void>) {
        (p.dose ? _hiddenDoses : _hiddenWorkouts).remove(p.id);
        _failedDeletes++;
        last = r;
        notifyListeners();
      }
    }
    return last;
  }

  @override
  void dispose() {
    _day?.cancel();
    _water?.cancel();
    _settings?.cancel();
    if (_settings != null) _viewedDay.removeListener(_onDayChanged);
    deletes.dispose();
    super.dispose();
  }
}
