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
       _settingsRepo = settings;

  final ViewedDayRepository _viewedDay;
  final JournalDayRepository _journalDay;
  final FoodRepository _food;
  final SettingsRepository _settingsRepo;

  /// Gói dữ liệu: tên hoạt động, MET để tính calo buổi tập.
  final ReferencePack pack;

  CacheHandle<DayJournalData>? _day;
  CacheHandle<List<WaterRecord>>? _water;
  CacheHandle<SettingsData>? _settings;

  /// Mục vừa vuốt xóa: ẩn ngay (trước khi cache tải lại), tới khi hoàn tác hoặc xóa xong.
  final _hidden = <JournalEntryRef>{};
  int _failedDeletes = 0;
  bool _disposed = false;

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

  void _onData() => notifyListeners();

  bool _shown(JournalEntryKind kind, int id) => !_hidden.contains((kind: kind, id: id));

  DayJournalData get _data => _day?.value ?? DayJournalData.empty;

  /// Đã đọc xong nhật ký, nước và cài đặt của ngày đang xem (rà soát 03/12, L4).
  bool get loaded => (_day?.loaded ?? false) && (_water?.loaded ?? false) && (_settings?.loaded ?? false);

  DateTime get day => _viewedDay.day;

  /// Đang bật "Ẩn số calo".
  bool get hideCalories => _settings?.value.hideCalories ?? false;
  List<FoodEntry> get foods => [
    for (final f in _data.foods)
      if (_shown(JournalEntryKind.food, f.id)) f,
  ];
  List<DoseEntry> get doses => [
    for (final d in _data.doses)
      if (_shown(JournalEntryKind.dose, d.id)) d,
  ];
  List<WaterRecord> get waters => [
    for (final w in _water?.value ?? const <WaterRecord>[])
      if (_shown(JournalEntryKind.water, w.id)) w,
  ];
  double get waterTotalMl => waters.fold<double>(0, (s, w) => s + w.ml);
  List<WorkoutRecord> get workouts => [
    for (final w in _data.workouts)
      if (_shown(JournalEntryKind.workout, w.id)) w,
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
      EditFoodViewModel(food: _food, settings: _settingsRepo, journalDay: _journalDay, entry: entry);

  /// Tên hoạt động theo gói (chưa có thì mã hoạt động).
  String activityName(String code) => pack.activities[code]?.nameVi ?? code;

  /// Calo tiêu hao của buổi tập; null khi chưa có hồ sơ cơ thể.
  double? kcalFor(WorkoutEntry w) {
    final p = _settings?.value.profile;
    return p == null ? null : workoutKcal(pack, p, w);
  }

  /// Xóa có Hoàn tác (đặc tả audit-decisions-2026-12, T2): mục ẩn ngay ở đây và ở mọi màn đọc nhật ký ngày; màn
  /// hiện thông báo có Hoàn tác rồi gọi `commit` hoặc `undo`. Xóa hỏng thì mục hiện lại.
  UndoableDelete deleteEntry(JournalEntryRef ref) {
    _hidden.add(ref);
    notifyListeners();
    return _DiaryDelete(this, _journalDay.deleteSoon(ref));
  }

  void _show(JournalEntryRef ref, {bool failed = false}) {
    if (_disposed) return;
    _hidden.remove(ref);
    if (failed) _failedDeletes++;
    notifyListeners();
  }

  @override
  void dispose() {
    _day?.cancel();
    _water?.cancel();
    _settings?.cancel();
    if (_settings != null) _viewedDay.removeListener(_onDayChanged);
    _disposed = true;
    super.dispose();
  }
}

class _DiaryDelete implements UndoableDelete {
  _DiaryDelete(this._vm, this._inner);

  final DiaryViewModel _vm;
  final UndoableDelete _inner;

  @override
  JournalEntryRef get ref => _inner.ref;

  @override
  void undo() {
    _inner.undo();
    _vm._show(ref);
  }

  @override
  Future<Result<void>> commit() async {
    final r = await _inner.commit();
    // Xóa được: cache đã bỏ mục; xóa hỏng: hiện lại.
    _vm._show(ref, failed: r is Err);
    return r;
  }
}
