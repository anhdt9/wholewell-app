/// ViewModel của màn Ghi món (PR 6.5a): bữa, món gần đây, món đã lưu, tìm trong thư viện, ghi lại món gần đây, mục
/// "Vừa ghi" (đặc tả food-multi-log), ghi lại cả bữa đã ăn (đặc tả food-repeat-meal).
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
import '../../../data/services/speech_input_service.dart';
import '../../../domain/meal_times.dart';
import 'edit_food_view_model.dart';
import 'food_portion_view_model.dart';
import 'home_recipe_view_model.dart';
import 'label_food_view_model.dart';

export '../../../data/repositories/food_repository.dart'
    show FoodDetail, FoodLogFeedback, FoodSummary, HomeRecipeFood, PreviousMeal, TextSummary;

/// Kết quả một lần nghe tên món.
enum VoiceOutcome { text, noMatch, failed, cancelled }

typedef VoiceResult = ({VoiceOutcome outcome, String text});

class AddFoodViewModel extends ChangeNotifier {
  AddFoodViewModel({
    required FoodRepository food,
    required SettingsRepository settings,
    required ViewedDayRepository viewedDay,
    required JournalDayRepository journalDay,
    required this.pack,
    SpeechInputService? speech,
  }) : _speech = speech,
       _food = food,
       _journalDay = journalDay,
       _settingsRepo = settings,
       _viewedDay = viewedDay {
    _settings = settings.watch(_onSettings);
    _food.addListener(notifyListeners);
    // Mục "Vừa ghi" đọc món của ngày đang xem từ cache chung với Hôm nay: sửa, xóa, hoàn tác ở đâu thì mục cũng tự cập
    // nhật (đặc tả food-multi-log).
    _dayData = journalDay.watchDay(viewedDay.day, _onDayData);
    if (speech != null) unawaited(_checkVoice(speech));
    logRecent = Command1(
      (e) => _food.logRecentFood(
        e,
        meal: _meal,
        at: defaultAtFor(_viewedDay.day, _meal, settings: dayTimes),
      ),
    );
    logMealAgain = Command1(_logMealAgain);
    archiveCustom = Command1(_archiveCustom);
    archiveHome = Command1(_archiveHome);
    homeFood = Command1(_food.homeRecipeFood);
    libraryFood = Command1(_food.libraryFood);
    templateItems = Command1(_food.recipeTemplateItems);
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

  /// Ghi lại cả bữa nguồn vào bữa đang chọn (đặc tả food-repeat-meal).
  late final Command1<FoodLogFeedback, PreviousMeal> logMealAgain;

  /// Bỏ lưu món tự tạo (đối số: mã món); xong thì tải lại danh sách.
  late final Command1<void, int> archiveCustom;

  /// Chi tiết món thư viện trước khi chọn khẩu phần.
  late final Command1<FoodDetail?, String> libraryFood;

  /// Nguyên liệu của món mẫu (đối số: mã món) để chép sang Món nhà nấu (đặc tả home-recipe-from-template).
  late final Command1<List<HomeRecipeItem>, String> templateItems;

  /// Bỏ lưu món nhà nấu (đối số: mã món); xong thì tải lại danh sách.
  late final Command1<void, int> archiveHome;

  /// Đọc nguyên liệu của món nhà nấu và dựng món để ghi (đặc tả home-recipes).
  late final Command1<HomeRecipeFood, HomeRecipe> homeFood;

  Meal _meal = defaultMealFor(clock.now());
  bool _mealChosen = false;

  String _query = '';
  String? _lastDoneQuery;
  List<FoodEntry> _recents = const [];
  List<CustomFood> _customs = const [];
  List<HomeRecipe> _homes = const [];
  List<FoodSummary> _libraryHits = const [];
  bool _loading = false;
  bool _searchFailed = false;
  bool _showSpinner = false;
  int _searchGen = 0;
  Timer? _debounce;
  Timer? _spinnerDelay;
  bool _disposed = false;

  /// Bữa mặc định theo giờ đặt trong cài đặt, tới khi người dùng tự chọn bữa.
  void _onSettings() {
    if (!_mealChosen && _settings.loaded) _meal = defaultMealFor(clock.now(), dayTimes);
    _requestPreviousMeal();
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

  /// Món nhà nấu chưa bỏ lưu (khớp ô tìm khi đang tìm), mới sửa trước.
  List<HomeRecipe> get homes => _homes;
  List<FoodSummary> get libraryHits => _libraryHits;
  bool get loading => _loading;

  /// Lần tìm gần nhất có nguồn đọc lỗi (món tự nhập, món nhà nấu, thư viện, gần đây): màn báo lỗi kèm "Thử lại", không
  /// báo "không thấy", các nguồn đọc được vẫn hiện (rà soát code và luồng 18/12/2026, mục 10).
  bool get searchFailed => _searchFailed;

  /// Đang tìm quá 200 ms: hiện vòng quay trong ô tìm.
  bool get showSpinner => _showSpinner;

  void setMeal(Meal m) {
    _mealChosen = true;
    _meal = m;
    _requestPreviousMeal();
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

  /// ViewModel của màn Tạo món nhà nấu (màn hủy khi đóng).
  HomeRecipeViewModel createHomeRecipe() =>
      HomeRecipeViewModel.create(food: _food, settings: _settingsRepo, pack: pack);

  /// ViewModel của màn Tạo món nhà nấu điền sẵn (chép món mẫu, nhân bản; màn hủy khi đóng). [name] do màn dựng theo
  /// chuỗi giao diện.
  HomeRecipeViewModel createHomeRecipeFrom({
    required String name,
    required double servings,
    required List<HomeRecipeItem> items,
  }) => HomeRecipeViewModel.prefilled(
    food: _food,
    settings: _settingsRepo,
    pack: pack,
    name: name,
    servings: servings,
    items: items,
  );

  /// ViewModel của màn Sửa món nhà nấu [recipe] (màn hủy khi đóng).
  HomeRecipeViewModel editHomeRecipe(HomeRecipe recipe) =>
      HomeRecipeViewModel.edit(food: _food, settings: _settingsRepo, pack: pack, recipe: recipe);

  /// Món nhà nấu [id] sau khi tải lại danh sách (vd. vừa tạo); null khi không thấy.
  Future<HomeRecipe?> reloadHome(int id) async {
    await refresh(_query);
    return switch (await _food.homeRecipes('', limit: 200)) {
      Ok(:final value) => value.where((h) => h.id == id).firstOrNull,
      Err() => null,
    };
  }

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

  /// Hoàn tác và sửa lần ghi [fb] từ phản hồi. Thông báo nhỏ còn hiện sau khi màn đóng (chuyển sang màn trước,
  /// ViewModel đã hủy), nên đối tượng này chỉ giữ repository, không giữ ViewModel (rà soát chất lượng 02/12/2026, P1-1).
  /// Ghi lại cả bữa thì Hoàn tác gỡ cả bữa (đặc tả food-repeat-meal). Null khi lần ghi không lưu món nào.
  FoodLogFollowUp? followUpOf(FoodLogFeedback fb) {
    final ids = fb.savedFoodIds.isNotEmpty ? fb.savedFoodIds : [?fb.savedFoodId];
    return ids.isEmpty ? null : FoodLogFollowUp._(_food, ids);
  }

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
    // Ghi lại cả bữa: các món lên đầu theo thứ tự của bữa nguồn (đặc tả food-repeat-meal).
    final ids = fb.savedFoodIds.isNotEmpty ? fb.savedFoodIds : [?fb.savedFoodId];
    if (fb.failed || ids.isEmpty) return;
    _sessionIds
      ..removeWhere(ids.contains)
      ..insertAll(0, ids);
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

  // ---------------------------------------------------------------------------------------------------------------
  // Ghi lại cả bữa (đặc tả food-repeat-meal)

  /// Bữa nguồn đã đọc, theo bữa: đổi chip qua lại không đọc lại (bữa nguồn ở trước ngày đang xem, ghi trên màn này
  /// không đổi nó).
  final Map<Meal, PreviousMeal> _previousMeals = {};
  final Set<Meal> _previousRequested = {};

  /// Mã các món của lần ghi lại bữa, theo bữa đích: dòng "Ghi lại bữa …" ẩn khi còn món nào trong nhật ký; Hoàn tác (xóa
  /// cả bữa) thì dòng hiện lại.
  final Map<Meal, List<int>> _repeatedIds = {};

  void _requestPreviousMeal() {
    final meal = _meal;
    if (!_previousRequested.add(meal)) return;
    unawaited(
      _food.previousMeal(_viewedDay.day, meal).then((r) {
        // Đọc lỗi thì không có dòng (thiết kế food-repeat-meal, bảng trạng thái).
        if (_disposed || r is! Ok<PreviousMeal?>) return;
        final value = r.value;
        if (value == null || value.foods.isEmpty) return;
        _previousMeals[meal] = value;
        if (meal == _meal) notifyListeners();
      }),
    );
  }

  /// Bữa nguồn của bữa đang chọn: ngày gần nhất có bữa đó trong 7 ngày trước ngày đang xem; null khi không có, đang đọc,
  /// hoặc vừa ghi lại bữa này trong lần mở màn.
  PreviousMeal? get previousMeal {
    final source = _previousMeals[_meal];
    if (source == null) return null;
    final ids = _repeatedIds[_meal];
    if (ids != null) {
      final inDay = {for (final f in _dayData.value.foods) f.id};
      if (ids.any(inDay.contains)) return null;
    }
    return source;
  }

  /// [day] là hôm qua theo ngày thật, không theo ngày đang xem (thiết kế food-repeat-meal).
  bool isYesterday(DateTime day) {
    final now = clock.now();
    return dayKey(day) == dayKey(DateTime(now.year, now.month, now.day - 1));
  }

  Future<Result<FoodLogFeedback>> _logMealAgain(PreviousMeal source) async {
    final meal = _meal;
    final r = await _food.logMealAgain(source.foods, meal: meal, at: defaultAt());
    if (r case Ok(:final value) when !value.failed && value.savedFoodIds.isNotEmpty) {
      _repeatedIds[meal] = value.savedFoodIds;
    }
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
    final trimmed = value.trim();
    if (trimmed == _query && (_loading || trimmed == _lastDoneQuery)) return;
    final wasSearching = _query.isNotEmpty;
    _query = trimmed;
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
      final (recents, customs, homes) = await (
        _recentsFrozen ? Future.value(Result.ok(_recents)) : _food.recentFoods(limit: 8),
        _food.searchCustomFoods('', limit: 20),
        _food.homeRecipes('', limit: 20),
      ).wait;
      if (_disposed || gen != _searchGen) return;
      _searchFailed = recents is Err || customs is Err || homes is Err;
      _recents = _listOrEmpty(recents);
      _recentsFrozen = recents is Ok;
      _customs = _listOrEmpty(customs);
      _homes = _listOrEmpty(homes);
      _libraryHits = const [];
      _recentsLoaded = true;
    } else {
      final (customs, hits, homes) = await (
        _food.searchCustomFoods(q, limit: 20),
        _food.searchLibrary(q, limit: 30),
        _food.homeRecipes(q, limit: 20),
      ).wait;
      if (_disposed || gen != _searchGen) return;
      _customs = _listOrEmpty(customs);
      _homes = _listOrEmpty(homes);
      _libraryHits = _listOrEmpty(hits);
      _searchFailed = customs is Err || hits is Err || homes is Err;
    }
    _loading = false;
    _showSpinner = false;
    _spinnerDelay?.cancel();
    _lastDoneQuery = _searchFailed ? null : q;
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

  Future<Result<void>> _archiveHome(int id) async {
    final r = await _food.archiveHomeRecipe(id);
    if (r is Ok<void>) await refresh(_query);
    return r;
  }

  /// Hoàn tác bỏ lưu món tự tạo [id]: lưu lại, còn ở màn thì tải lại danh sách. Chỉ cần repository, nên chạy được cả
  /// sau khi rời màn (thông báo còn hiện ở màn trước).
  Future<Result<void>> Function() undoArchiveCustom(int id) => () async {
    final r = await _food.unarchiveCustomFood(id);
    if (r is Ok<void> && !_disposed) await refresh(_query);
    return r;
  };

  /// Hoàn tác bỏ lưu món nhà nấu [id], như [undoArchiveCustom].
  Future<Result<void>> Function() undoArchiveHome(int id) => () async {
    final r = await _food.unarchiveHomeRecipe(id);
    if (r is Ok<void> && !_disposed) await refresh(_query);
    return r;
  };

  // ---- Giọng nói (đặc tả voice-input) ----

  final SpeechInputService? _speech;
  bool _voiceAvailable = false;
  bool _listening = false;
  String _voicePartial = '';

  /// Có nút micro ở ô tìm: máy nhận được tiếng Việt trên máy.
  bool get voiceAvailable => _voiceAvailable;

  /// Đang nghe.
  bool get listening => _listening;

  /// Chữ tạm khi đang nghe.
  String get voicePartial => _voicePartial;

  Future<void> _checkVoice(SpeechInputService speech) async {
    final ok = await speech.isAvailable();
    if (_disposed || !ok) return;
    _voiceAvailable = true;
    notifyListeners();
  }

  /// Có quyền micro (chưa có thì hỏi). Gọi trước [listenVoice].
  Future<bool> ensureVoicePermission() async => await _speech?.ensurePermission() ?? false;

  /// Mở cài đặt của máy để cấp lại quyền micro (nút trên thông báo từ chối quyền).
  Future<void> openVoiceSettings() async => _speech?.openAppSettings();

  /// Nghe tên món tới khi có chữ cuối, lỗi hay bị hủy. Chữ nhận được do màn điền vào ô tìm; app không lưu âm thanh.
  Future<VoiceResult> listenVoice() async {
    final speech = _speech;
    if (speech == null || !_voiceAvailable || _listening || _disposed) {
      return const (outcome: VoiceOutcome.cancelled, text: '');
    }
    _listening = true;
    _voicePartial = '';
    notifyListeners();
    VoiceResult result = const (outcome: VoiceOutcome.cancelled, text: '');
    await for (final e in speech.listen()) {
      switch (e) {
        case SpeechPartial(:final text):
          _voicePartial = text;
          if (!_disposed) notifyListeners();
        case SpeechFinal(:final text):
          final t = text.trim();
          result = t.isEmpty ? const (outcome: VoiceOutcome.noMatch, text: '') : (outcome: VoiceOutcome.text, text: t);
        case SpeechFailed(:final kind):
          result = (outcome: kind == SpeechErrorKind.noMatch ? VoiceOutcome.noMatch : VoiceOutcome.failed, text: '');
      }
    }
    _listening = false;
    _voicePartial = '';
    if (!_disposed) notifyListeners();
    return result;
  }

  /// Thôi nghe, lấy chữ đã nghe được.
  void stopVoice() {
    if (_listening) unawaited(_speech?.stop());
  }

  /// Hủy nghe, không điền chữ.
  void cancelVoice() {
    if (_listening) unawaited(_speech?.cancel());
  }

  @override
  void dispose() {
    _disposed = true;
    if (_listening) unawaited(_speech?.cancel());
    _debounce?.cancel();
    _spinnerDelay?.cancel();
    _settings.cancel();
    _dayData.cancel();
    _food.removeListener(notifyListeners);
    logRecent.dispose();
    logMealAgain.dispose();
    archiveCustom.dispose();
    archiveHome.dispose();
    homeFood.dispose();
    libraryFood.dispose();
    templateItems.dispose();
    super.dispose();
  }
}

/// Hoàn tác, sửa lần ghi sau khi màn Ghi món đã đóng (xem [AddFoodViewModel.followUpOf]).
class FoodLogFollowUp {
  FoodLogFollowUp._(this._food, this.foodIds);

  final FoodRepository _food;

  /// Các món của lần ghi: một món, hoặc cả bữa vừa ghi lại theo thứ tự bữa nguồn.
  final List<int> foodIds;

  /// Sửa được khi lần ghi chỉ có một món.
  bool get canEdit => foodIds.length == 1;

  /// Xóa các món vừa ghi (Hoàn tác); cả bữa thì xóa trong một giao dịch.
  Future<Result<void>> undo() => foodIds.length == 1 ? _food.deleteFood(foodIds.single) : _food.deleteFoods(foodIds);

  /// Món vừa ghi khi lần ghi chỉ có một món; null khi ghi cả bữa, không đọc được hoặc đã xóa.
  Future<FoodEntry?> load() async {
    if (foodIds case [final id]) {
      return switch (await _food.foodById(id)) {
        Ok<FoodEntry?>(:final value) => value,
        _ => null,
      };
    }
    return null;
  }
}
