/// ViewModel của màn Ghi món (PR 6.5a): bữa, món gần đây, món đã lưu, tìm trong thư viện, ghi lại món gần đây, mục
/// "Vừa ghi" (đặc tả food-multi-log).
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
    // Mục "Vừa ghi" đọc món của ngày đang xem từ cache chung với Hôm nay: sửa, xóa, hoàn tác ở đâu thì mục cũng tự cập
    // nhật (đặc tả food-multi-log).
    _dayData = journalDay.watchDay(viewedDay.day, _onDayData);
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

  /// Đã đọc được món gần đây: giữ nguyên danh sách tới khi rời màn.
  bool _recentsFrozen = false;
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

  final JournalDayRepository _journalDay;

  /// Hoàn tác và sửa món [foodId] vừa ghi từ bảng phản hồi. Thông báo nhỏ còn hiện sau khi màn đóng (chuyển sang màn
  /// trước, ViewModel đã hủy), nên đối tượng này chỉ giữ repository, không giữ ViewModel (rà soát chất lượng
  /// 02/12/2026, P1-1).
  FoodLogFollowUp followUpFor(int foodId) => FoodLogFollowUp._(_food, _settingsRepo, _journalDay, foodId);

  /// ViewModel màn Sửa món cho một món đã ghi (dòng "Vừa ghi"); bên gọi hủy khi màn đóng.
  EditFoodViewModel createEditFood(FoodEntry entry) =>
      EditFoodViewModel(food: _food, settings: _settingsRepo, journalDay: _journalDay, entry: entry);

  // ---------------------------------------------------------------------------------------------------------------
  // Mục "Vừa ghi" (đặc tả food-multi-log)

  late final CacheHandle<DayJournalData> _dayData;

  /// Mã các món ghi trong lần mở màn này, mới nhất ở đầu.
  final List<int> _sessionIds = [];

  /// Món đang xóa bằng vuốt: ẩn ngay tới khi cache bỏ món (như Nhật ký ngày).
  final Set<int> _hiddenIds = {};
  int _failedDeletes = 0;

  /// Đổi mỗi khi danh sách mã hay món ẩn đổi; cùng danh sách món của cache quyết định có dựng lại [sessionLogged].
  int _sessionGen = 0;
  int _sessionViewGen = -1;
  List<FoodEntry>? _sessionViewFoods;
  List<FoodEntry> _sessionView = const [];

  void _onDayData() {
    if (_sessionIds.isNotEmpty) notifyListeners();
  }

  /// Món đã ghi trong lần mở màn này và còn trong nhật ký của ngày đang xem, mới nhất ở trên. Món bị xóa hay chuyển
  /// sang ngày khác thì tự rời mục; hoàn tác xóa khôi phục món cùng mã nên món trở lại.
  List<FoodEntry> get sessionLogged {
    if (_sessionIds.isEmpty) return const [];
    final foods = _dayData.value.foods;
    if (!identical(foods, _sessionViewFoods) || _sessionGen != _sessionViewGen) {
      _sessionViewFoods = foods;
      _sessionViewGen = _sessionGen;
      final byId = {for (final f in foods) f.id: f};
      _sessionView = List.unmodifiable([
        for (final id in _sessionIds)
          if (!_hiddenIds.contains(id)) ?byId[id],
      ]);
    }
    return _sessionView;
  }

  /// Số lần vuốt xóa hỏng: khóa dòng đổi theo, để dòng hiện lại là phần tử mới.
  int get failedDeletes => _failedDeletes;

  /// Ghi xong: thêm các món vừa ghi lên đầu mục "Vừa ghi" rồi chờ cache có các món đó, để danh sách không dịch chỗ sau
  /// khi các dòng đã bật lại. Ghi hỏng thì không làm gì.
  Future<void> addLogged(FoodLogFeedback fb) async {
    final id = fb.savedFoodId;
    if (fb.failed || id == null) return;
    _sessionIds
      ..remove(id)
      ..insert(0, id);
    _sessionGen++;
    await _refreshDay();
    if (!_disposed) notifyListeners();
  }

  /// Vuốt xóa một món trong "Vừa ghi" (đặc tả ui-dong-bo: xóa ngay, có Hoàn tác): dòng ẩn tức thì. Kết quả là mục để
  /// Hoàn tác (null khi món không còn); xóa hỏng thì dòng hiện lại.
  Future<Result<UndoableDelete?>> deleteLogged(int foodId) async {
    _hiddenIds.add(foodId);
    _sessionGen++;
    notifyListeners();
    final r = await _journalDay.deleteEntry((kind: JournalEntryKind.food, id: foodId));
    // Cache đã bỏ món rồi mới thôi ẩn; đọc lại hỏng thì vẫn ẩn.
    if (r is Ok && !await _refreshDay()) return r;
    if (_disposed) return r;
    _hiddenIds.remove(foodId);
    if (r is Err) _failedDeletes++;
    _sessionGen++;
    notifyListeners();
    return r;
  }

  /// Đọc lại món của ngày đang xem; false khi đọc hỏng (giá trị cũ giữ nguyên, lần đọc sau sẽ sửa).
  Future<bool> _refreshDay() async {
    try {
      await _dayData.refresh();
      return true;
    } on Exception {
      return false;
    }
  }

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
      // Gần đây đọc một lần mỗi lần mở màn và giữ thứ tự tới khi rời màn: ghi liên tiếp không làm dòng đổi chỗ dưới
      // ngón tay; lần mở sau mới xếp lại (thiết kế food-multi-log, "Khác với đặc tả"). Đọc hỏng thì lần sau đọc lại.
      final (recents, customs) = await (
        _recentsFrozen ? Future.value(Result.ok(_recents)) : _food.recentFoods(limit: 8),
        _food.searchCustomFoods('', limit: 20),
      ).wait;
      if (_disposed || gen != _searchGen) return;
      _recents = _listOrEmpty(recents);
      _recentsFrozen = recents is Ok;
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
    _dayData.cancel();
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
