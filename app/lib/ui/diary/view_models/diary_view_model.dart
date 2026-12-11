/// ViewModel của Nhật ký ngày và mục "Đã ghi hôm nay" (PR 6.4, today-diary-merge): món, lần uống bổ sung, nước, buổi tập của ngày đang xem.
///
/// Ngày đọc từ `ViewedDayRepository`, dữ liệu từ cache của `JournalDayRepository` (đổi ngày thì nghe ngày mới), hồ sơ
/// (tính calo buổi tập) từ cache cài đặt, sản phẩm (đơn vị của lượng uống) từ cache kho bổ sung. Chỉ bắt đầu nghe khi
/// tab được mở (`activate`), để không thêm truy vấn lúc khởi động.
///
/// Xếp theo bữa (mặc định) hoặc theo giờ (đặc tả diary-sort): lựa chọn nhớ trong trạng thái giao diện; danh sách theo
/// giờ dựng ở [DiaryViewModel.timeline].
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/activity_choice.dart';
import '../../food/view_models/edit_food_view_model.dart';

/// Một mục trong danh sách theo giờ của Nhật ký.
sealed class DiaryItem {
  const DiaryItem();

  /// Giờ dùng để xếp (món, nước: giờ ghi; bổ sung: giờ uống; buổi tập: giờ bắt đầu).
  DateTime get at;

  /// Thứ tự loại: món, bổ sung, nước, buổi tập. Danh sách mới nhất trước xếp ngược thứ tự này khi cùng giờ.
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
    required SupplementRepository supplements,
    required FoodRepository food,
    required this.pack,
  }) : _viewedDay = viewedDay,
       _journalDay = journalDay,
       _supplements = supplements,
       _food = food,
       _settingsRepo = settings;

  final ViewedDayRepository _viewedDay;
  final JournalDayRepository _journalDay;
  final FoodRepository _food;
  final SettingsRepository _settingsRepo;
  final SupplementRepository _supplements;

  /// Gói dữ liệu: tên hoạt động, MET để tính calo buổi tập.
  final ReferencePack pack;

  CacheHandle<DayJournalData>? _day;
  CacheHandle<List<WaterRecord>>? _water;
  CacheHandle<SettingsData>? _settings;
  CacheHandle<SupplementCatalog>? _catalog;

  /// Mục vừa vuốt xóa: ẩn ngay (dòng đã vuốt phải rời cây ở khung hình kế tiếp), tới khi cache đã bỏ mục hoặc xóa
  /// hỏng.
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
    _catalog = _supplements.watchCatalog(notifyListeners, includeArchived: true);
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

  /// Đã đọc xong nhật ký, nước, cài đặt và kho bổ sung (rà soát 03/12, L4).
  bool get loaded =>
      (_day?.loaded ?? false) &&
      (_water?.loaded ?? false) &&
      (_settings?.loaded ?? false) &&
      (_catalog?.loaded ?? false);

  List<CacheHandle<Object?>?> get _loadHandles => [_day, _water, _settings, _catalog];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi (rà soát sâu 09/12/2026, P1-1).
  bool get loadFailed => anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    await retryFailedLoads(_loadHandles);
    if (_disposed) return;
    notifyListeners();
  }

  /// Sản phẩm [id] trong kho, kể cả đã cất; null khi không có.
  Product? product(int? id) => _catalog?.value.products.where((s) => s.product.id == id).firstOrNull?.product;

  /// Đang bật "Ẩn số calo".
  bool get hideCalories => _settings?.value.hideCalories ?? false;
  // Các mục mới nhất trước, ở mọi chế độ của Nhật ký (chủ dự án yêu cầu 10/12/2026); cùng giờ thì mục ghi sau trước.
  List<FoodEntry> get foods => _newestFirst([
    for (final f in _data.foods)
      if (_shown(JournalEntryKind.food, f.id)) f,
  ], (f) => (f.at, f.id));

  /// Món theo bữa cho chế độ "Theo bữa": bữa có món ghi gần nhất trước, kể cả bữa phụ (chủ dự án chọn 11/12/2026);
  /// trong bữa mới nhất trước. Bữa không có món thì không có trong danh sách.
  List<(Meal, List<FoodEntry>)> get foodsByMeal {
    final byMeal = <Meal, List<FoodEntry>>{};
    for (final f in foods) {
      (byMeal[f.meal] ??= []).add(f);
    }
    return [for (final MapEntry(:key, :value) in byMeal.entries) (key, value)];
  }

  List<DoseEntry> get doses => _newestFirst([
    for (final d in _data.doses)
      if (_shown(JournalEntryKind.dose, d.id)) d,
  ], (d) => (d.at, d.id));
  List<WaterRecord> get waters => _newestFirst([
    for (final w in _water?.value ?? const <WaterRecord>[])
      if (_shown(JournalEntryKind.water, w.id)) w,
  ], (w) => (w.at, w.id));
  double get waterTotalMl => waters.fold<double>(0, (s, w) => s + w.ml);
  List<WorkoutRecord> get workouts => _newestFirst([
    for (final w in _data.workouts)
      if (_shown(JournalEntryKind.workout, w.id)) w,
  ], (w) => (w.startAt, w.id));

  static List<T> _newestFirst<T>(List<T> items, (DateTime, int) Function(T) key) => items
    ..sort((a, b) {
      final (atA, idA) = key(a);
      final (atB, idB) = key(b);
      final c = atB.compareTo(atA);
      return c != 0 ? c : idB.compareTo(idA);
    });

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

  /// Các mục đang hiện theo bộ lọc, mới nhất trước (chủ dự án yêu cầu 10/12/2026); cùng giờ thì buổi tập, nước, bổ
  /// sung, món, rồi mục ghi sau trước.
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
      final c = b.$2.at.compareTo(a.$2.at);
      if (c != 0) return c;
      final k = b.$2._kindOrder.compareTo(a.$2._kindOrder);
      return k != 0 ? k : a.$1.compareTo(b.$1);
    });
    return [for (final (_, it) in indexed) it];
  }

  /// Ngày đang xem (chung mọi màn).
  DateTime get day => _viewedDay.day;

  /// Đang xem hôm nay.
  bool get viewingToday => dayKey(_viewedDay.day) == dayKey(clock.now());

  /// Đổi ngày đang xem (Nhật ký ngày mở từ Hôm nay: đổi ở đây thì Hôm nay cũng đổi theo).
  void setDay(DateTime d) => _viewedDay.setDay(d);

  /// Số lần ghi của ngày (mọi loại, trừ mục vừa vuốt xóa).
  int get entryCount => foods.length + doses.length + waters.length + workouts.length;

  /// [limit] lần ghi mới nhất của ngày, mới nhất trước (mục "Đã ghi hôm nay" ở Hôm nay, đặc tả today-diary-merge).
  List<DiaryItem> recent(int limit) =>
      timeline(food: true, supplement: true, water: true, workout: true).take(limit).toList();

  /// ViewModel của màn Sửa món (màn hủy khi đóng).
  EditFoodViewModel createEditFood(FoodEntry entry) =>
      EditFoodViewModel(food: _food, settings: _settingsRepo, journalDay: _journalDay, entry: entry);

  /// Tên hoạt động theo gói, hay tên hoạt động tự thêm [customName] (kể cả đã xóa); không có thì mã hoạt động.
  String activityName(String code, {String? customName}) => pack.activities[code]?.nameVi ?? customName ?? code;

  /// Calo tiêu hao của buổi tập: hoạt động tự thêm theo số người dùng nhập; của thư viện theo hồ sơ. Null khi chưa có
  /// hồ sơ, hoạt động tự thêm không có số calo, hay mã lạ.
  double? kcalFor(WorkoutEntry w) => workoutKcalOrNull(pack, _settings?.value.profile, w);

  /// Xóa ngay (đặc tả ui-dong-bo: xóa ngay, có Hoàn tác): mục ẩn tức thì; kết quả là mục để Hoàn tác (null khi mục
  /// không còn). Xóa hỏng thì mục hiện lại.
  Future<Result<UndoableDelete?>> deleteEntry(JournalEntryRef ref) async {
    _hidden.add(ref);
    notifyListeners();
    final r = await _journalDay.deleteEntry(ref);
    if (r is Ok) {
      // Cache đã bỏ mục rồi mới thôi ẩn, để mã được dùng lại không bị ẩn oan; đọc lại hỏng thì vẫn ẩn.
      try {
        await (ref.kind == JournalEntryKind.water ? _water?.refresh() : _day?.refresh());
      } on Exception {
        return r;
      }
    }
    _show(ref, failed: r is Err);
    return r;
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
    _catalog?.cancel();
    if (_settings != null) _viewedDay.removeListener(_onDayChanged);
    _disposed = true;
    super.dispose();
  }
}
