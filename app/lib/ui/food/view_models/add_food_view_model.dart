/// ViewModel của màn Ghi món (PR 6.5a): bữa, món gần đây, món đã lưu, tìm trong thư viện, ghi lại món gần đây.
///
/// Bữa mặc định theo giờ trong ngày người dùng đặt (cache cài đặt); ngày ghi là ngày đang xem.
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
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../domain/meal_times.dart';
import 'edit_food_view_model.dart';
import 'food_portion_view_model.dart';
import 'label_food_view_model.dart';

export '../../../data/repositories/food_repository.dart' show FoodDetail, FoodLogFeedback, FoodSummary, TextSummary;

class AddFoodViewModel extends ChangeNotifier {
  AddFoodViewModel({
    required FoodRepository food,
    required SettingsRepository settings,
    required ViewedDayRepository viewedDay,
    required JournalDayRepository journalDay,
    required this.pack,
  }) : _food = food,
       _journalDay = journalDay,
       _settingsRepo = settings,
       _viewedDay = viewedDay {
    _settings = settings.watch(_onSettings);
    _food.addListener(notifyListeners);
    logRecent = Command1(
      (e) => _food.logRecentFood(
        e,
        meal: _meal,
        at: defaultAtFor(_viewedDay.day, _meal, settings: dayTimes),
      ),
    );
    archiveCustom = Command1(_archiveCustom);
    libraryFood = Command1(_food.libraryFood);
    _onSettings();
    unawaited(refresh(''));
  }

  final FoodRepository _food;
  final SettingsRepository _settingsRepo;

  /// Gói dữ liệu (phản hồi sau khi ghi).
  final ReferencePack pack;
  final ViewedDayRepository _viewedDay;
  late final CacheHandle<SettingsData> _settings;

  /// Ghi lại món gần đây vào bữa đang chọn.
  late final Command1<FoodLogFeedback, FoodEntry> logRecent;

  /// Bỏ lưu món tự tạo (đối số: mã món); xong thì tải lại danh sách.
  late final Command1<void, int> archiveCustom;

  /// Chi tiết món thư viện trước khi chọn khẩu phần.
  late final Command1<FoodDetail?, String> libraryFood;

  Meal _meal = defaultMealFor(clock.now());
  bool _mealChosen = false;

  String _query = '';
  List<FoodEntry> _recents = const [];
  List<CustomFood> _customs = const [];
  List<FoodSummary> _libraryHits = const [];
  bool _loading = false;
  bool _showSpinner = false;
  int _searchGen = 0;
  Timer? _debounce;
  Timer? _spinnerDelay;
  bool _disposed = false;

  /// Bữa mặc định theo giờ đặt trong cài đặt, tới khi người dùng tự chọn bữa.
  void _onSettings() {
    if (!_mealChosen && _settings.loaded) _meal = defaultMealFor(clock.now(), dayTimes);
    notifyListeners();
  }

  Meal get meal => _meal;
  DayTimesSettings get dayTimes => _settings.value.dayTimes;

  /// Đang bật "Ẩn số calo".
  bool get hideCalories => _settings.value.hideCalories ?? false;
  DateTime get day => _viewedDay.day;
  bool get isToday => dayKey(day) == dayKey(clock.now());
  bool get libraryBroken => _food.libraryBroken;

  String get query => _query;
  List<FoodEntry> get recents => _recents;

  /// Đã đọc xong món gần đây và món tự tạo lần đầu: chỉ khi đó mới hiện gợi ý "chưa có món" (rà soát 03/12, L4).
  bool get recentsLoaded => _recentsLoaded;
  bool _recentsLoaded = false;
  List<CustomFood> get customs => _customs;
  List<FoodSummary> get libraryHits => _libraryHits;
  bool get loading => _loading;

  /// Đang tìm quá 200 ms: hiện vòng quay trong ô tìm.
  bool get showSpinner => _showSpinner;

  void setMeal(Meal m) {
    _mealChosen = true;
    _meal = m;
    notifyListeners();
  }

  /// Giờ ghi mặc định cho bữa đang chọn của ngày đang xem.
  DateTime defaultAt() => defaultAtFor(day, _meal, settings: dayTimes);

  /// ViewModel của màn Chọn khẩu phần cho món thư viện (màn hủy khi đóng).
  FoodPortionViewModel createLibraryPortion(FoodDetail detail) => FoodPortionViewModel.library(
    food: _food,
    settings: _settingsRepo,
    pack: pack,
    detail: detail,
    meal: _meal,
    at: defaultAt(),
  );

  /// ViewModel của màn Chọn khẩu phần cho món đã lưu (màn hủy khi đóng).
  FoodPortionViewModel createCustomPortion(CustomFood custom) => FoodPortionViewModel.custom(
    food: _food,
    settings: _settingsRepo,
    pack: pack,
    custom: custom,
    meal: _meal,
    at: defaultAt(),
  );

  /// ViewModel của màn Nhập theo nhãn với bữa đang chọn; [name] là chữ ở ô tìm (màn hủy khi đóng).
  LabelFoodViewModel createLabelFood(String? name) => LabelFoodViewModel(
    food: _food,
    settings: _settingsRepo,
    viewedDay: _viewedDay,
    pack: pack,
    initialMeal: _meal,
    initialName: name,
  );

  /// ViewModel của màn Sửa món (mở từ phản hồi sau khi ghi; màn hủy khi đóng).
  EditFoodViewModel createEditFood(FoodEntry entry) =>
      EditFoodViewModel(food: _food, settings: _settingsRepo, journalDay: _journalDay, entry: entry);

  final JournalDayRepository _journalDay;

  /// Hoàn tác và sửa món [foodId] vừa ghi từ bảng phản hồi. Màn đã đóng (ViewModel đã hủy) khi phản hồi hiện, nên đối
  /// tượng này chỉ giữ repository, không giữ ViewModel (rà soát chất lượng 02/12/2026, P1-1).
  FoodLogFollowUp followUpFor(int foodId) => FoodLogFollowUp._(_food, _settingsRepo, _journalDay, foodId);

  /// Gõ tìm: đợi 120 ms sau lần gõ cuối rồi mới tìm.
  ///
  /// Chỉ báo dựng lại màn khi ô tìm chuyển giữa trống và có chữ (đổi bố cục danh sách, nút xóa); các lần gõ khác
  /// đợi kết quả về rồi mới dựng lại (PR 7b: dựng lại mỗi lần gõ làm trễ khung hình trên S24).
  void search(String value) {
    final wasSearching = _query.isNotEmpty;
    _query = value.trim();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), () => unawaited(refresh(value)));
    if (wasSearching != _query.isNotEmpty) notifyListeners();
  }

  /// Đóng màn tìm: bỏ lần tìm đang đợi, về món gần đây và món đã lưu.
  Future<void> clearSearch() {
    _debounce?.cancel();
    return refresh('');
  }

  /// Tải lại theo [query]: trống thì món gần đây và món đã lưu; có chữ thì món đã lưu và thư viện.
  Future<void> refresh(String query) async {
    _query = query.trim();
    final gen = ++_searchGen;
    _loading = true;
    _spinnerDelay?.cancel();
    _spinnerDelay = Timer(const Duration(milliseconds: 200), () {
      if (_loading && !_disposed) {
        _showSpinner = true;
        notifyListeners();
      }
    });

    final q = _query;
    if (q.isEmpty) {
      final (recents, customs) = await (_food.recentFoods(limit: 8), _food.searchCustomFoods('', limit: 20)).wait;
      if (_disposed || gen != _searchGen) return;
      _recents = _listOrEmpty(recents);
      _customs = _listOrEmpty(customs);
      _libraryHits = const [];
      _recentsLoaded = true;
    } else {
      final (customs, hits) = await (_food.searchCustomFoods(q, limit: 20), _food.searchLibrary(q, limit: 30)).wait;
      if (_disposed || gen != _searchGen) return;
      _customs = _listOrEmpty(customs);
      _libraryHits = _listOrEmpty(hits);
    }
    _loading = false;
    _showSpinner = false;
    _spinnerDelay?.cancel();
    notifyListeners();
  }

  /// Đọc lỗi thì danh sách trống (như trước: không báo lỗi khi tìm).
  static List<T> _listOrEmpty<T>(Result<List<T>> r) => switch (r) {
    Ok(:final value) => value,
    Err() => const [],
  };

  Future<Result<void>> _archiveCustom(int id) async {
    final r = await _food.archiveCustomFood(id);
    if (r is Ok<void>) await refresh(_query);
    return r;
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _spinnerDelay?.cancel();
    _settings.cancel();
    _food.removeListener(notifyListeners);
    logRecent.dispose();
    archiveCustom.dispose();
    libraryFood.dispose();
    super.dispose();
  }
}

/// Hoàn tác, sửa món vừa ghi sau khi màn thêm món đã đóng (xem [AddFoodViewModel.followUpFor]).
class FoodLogFollowUp {
  FoodLogFollowUp._(this._food, this._settings, this._journalDay, this.foodId);

  final FoodRepository _food;
  final SettingsRepository _settings;
  final JournalDayRepository _journalDay;
  final int foodId;

  /// Xóa món vừa ghi (Hoàn tác).
  Future<void> undo() async {
    await _food.deleteFood(foodId);
  }

  /// Món vừa ghi; null khi không đọc được hoặc đã xóa.
  Future<FoodEntry?> load() async => switch (await _food.foodById(foodId)) {
    Ok<FoodEntry?>(:final value) => value,
    _ => null,
  };

  /// ViewModel màn sửa món; bên gọi hủy khi màn đóng.
  EditFoodViewModel createEditFood(FoodEntry entry) =>
      EditFoodViewModel(food: _food, settings: _settings, journalDay: _journalDay, entry: entry);
}
