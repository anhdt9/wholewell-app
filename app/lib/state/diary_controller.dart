/// Trạng thái nhật ký ăn uống, thư viện món, phản hồi cảnh báo & truy vấn 7 ngày.
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/services/food_library_service.dart';
import '../data/services/journal_db_service.dart';
import '../domain/meal_times.dart' as meal_times;
import '../domain/use_cases/daily_report_use_case.dart';
import '../domain/use_cases/schedule_safety_use_case.dart';

export '../data/repositories/journal_day_repository.dart' show DayJournalData;
export '../domain/models/dose_log_outcome.dart';
export '../domain/models/food_log_feedback.dart';

class DiaryController extends ChangeNotifier {
  final ReferencePack pack;
  JournalRepository? _repo;

  Profile? _profile;
  bool _hideCalories = false;
  bool _caution = false;
  double _lastWaterMl = 250.0;
  int? _ageBumpedNotice;
  DayTimesSettings _dayTimesSettings = const DayTimesSettings();
  bool _notificationsEnabled = false;
  List<Schedule> _todaySchedules = const [];
  List<Occurrence> _todayOccurrences = const [];
  List<Schedule> _actualTodaySchedules = const [];
  List<ProductSummary> _allProducts = const [];
  Map<int, List<ProductIngredient>> _ingredientsByProduct = const {};
  String? _dismissedScheduleNoticeSig;
  String? _hiddenTipDay;
  DateTime? _lastFileBackupAt;
  DateTime? _lastDriveBackupAt;
  HealthConsentStatus? _healthConsent;
  HealthConsentStatus? _driveConsent;
  DayJournalData _data = DayJournalData.empty;
  bool _saveFailed = false;
  bool _readFailed = false;
  int _loadGen = 0;
  int _reportDataVersion = 0;
  int _dailyReportVersion = -1;
  DailyReport? _cachedDailyReport;
  int _periodReportVersion = -1;
  PeriodReport? _cachedPeriodReport7Days;

  /// Ngày đang xem: đọc, ghi qua `ViewedDayRepository` để màn cũ và màn mới không lệch ngày (refactor-plan mục 6).
  final ViewedDayRepository viewedDay;
  final bool _ownsViewedDay;
  bool _settingDay = false;

  // Nghe `JournalDbService.changes` (refactor-plan mục 6, ADR 0015): lần ghi ở chỗ khác thì tải lại; bỏ sự kiện đã
  // được một lần tải lại bao trùm (`seq` không lớn hơn `_seenSeq`), kể cả sự kiện của chính lần ghi của controller.
  JournalDbService? _journalDb;
  StreamSubscription<JournalChange>? _changesSub;
  int _seenSeq = 0;
  int _pendingSeq = 0;
  int _ownWrites = 0;
  bool _reactScheduled = false;

  /// Số lần tải lại do nghe `changes` (để test).
  @visibleForTesting
  int changeReloads = 0;

  DiaryController({
    required this.pack,
    JournalRepository? repo,
    FoodLibraryRepository? foodLibrary,
    ViewedDayRepository? viewedDay,
  }) : _repo = repo,
       foodLibraryService = FoodLibraryService(library: foodLibrary),
       viewedDay = viewedDay ?? InMemoryViewedDayRepository(),
       _ownsViewedDay = viewedDay == null {
    this.viewedDay.addListener(_onViewedDayChanged);
    foodLibraryService.addListener(notifyListeners);
  }

  /// Thư viện món (dùng chung với `JournalFoodRepository`).
  final FoodLibraryService foodLibraryService;

  DateTime get _day => viewedDay.day;

  late final _reports = DailyReportUseCase(pack);
  late final _safety = ScheduleSafetyUseCase(pack);

  /// Nghe thay đổi của nhật ký qua mọi kết nối.
  void connectJournalDb(JournalDbService db) {
    unawaited(_changesSub?.cancel());
    _journalDb = db;
    _seenSeq = db.lastChangeSeq;
    _pendingSeq = _seenSeq;
    _changesSub = db.changes.listen(_onJournalChange);
  }

  void _onJournalChange(JournalChange e) {
    if (e.seq > _pendingSeq) _pendingSeq = e.seq;
    _scheduleChangeReload();
  }

  /// Gộp các sự kiện tới trong cùng một lượt thành một lần tải lại.
  void _scheduleChangeReload() {
    if (_reactScheduled) return;
    _reactScheduled = true;
    scheduleMicrotask(() {
      _reactScheduled = false;
      final db = _journalDb;
      final repo = _repo;
      if (db == null || repo == null || _ownWrites > 0 || _pendingSeq <= _seenSeq) return;
      // Đang đổi kết nối (mở lại, khôi phục, xóa): luồng phiên gắn kết nối mới rồi tự tải lại.
      if (!identical(repo, db.journal)) return;
      changeReloads++;
      unawaited(reload());
    });
  }

  void _markSeen() {
    final db = _journalDb;
    if (db != null && db.lastChangeSeq > _seenSeq) _seenSeq = db.lastChangeSeq;
  }

  /// Một lần ghi của chính controller: sau đó controller tự tải lại hoặc tự cập nhật trạng thái, nên sự kiện của
  /// lần ghi này (và sự kiện tới trong lúc ghi) không gây thêm một lần tải lại.
  Future<T> _own<T>(Future<T> Function() write) async {
    _ownWrites++;
    try {
      final r = await write();
      _markSeen();
      return r;
    } finally {
      _ownWrites--;
      if (_ownWrites == 0 && _pendingSeq > _seenSeq) _scheduleChangeReload();
    }
  }

  void _onViewedDayChanged() {
    if (_settingDay) return;
    // Ngày đổi từ chỗ khác (màn mới, AppCoordinator).
    notifyListeners();
    unawaited(reload());
  }

  @override
  void dispose() {
    unawaited(_changesSub?.cancel());
    viewedDay.removeListener(_onViewedDayChanged);
    foodLibraryService.removeListener(notifyListeners);
    if (_ownsViewedDay && viewedDay is ChangeNotifier) (viewedDay as ChangeNotifier).dispose();
    super.dispose();
  }

  FoodLibraryRepository? get foodLibrary => foodLibraryService.library;
  bool get foodLibraryBroken => foodLibraryService.broken;
  Profile? get profile => _profile;
  bool get hideCalories => _hideCalories;
  bool get caution => _caution;
  double get lastWaterMl => _lastWaterMl;
  int? get ageBumpedNotice => _ageBumpedNotice;
  DayTimesSettings get dayTimesSettings => _dayTimesSettings;
  bool get notificationsEnabled => _notificationsEnabled;
  List<Schedule> get todaySchedules => _todaySchedules;
  List<Occurrence> get todayOccurrences => _todayOccurrences;
  List<Schedule> get actualTodaySchedules => _actualTodaySchedules;
  List<ProductSummary> get allProducts => _allProducts;
  Map<int, List<ProductIngredient>> get ingredientsByProduct => _ingredientsByProduct;
  String? get dismissedScheduleNoticeSig => _dismissedScheduleNoticeSig;
  bool get tipHiddenToday => _hiddenTipDay == dayKey(_day);
  DateTime? get lastFileBackupAt => _lastFileBackupAt;
  DateTime? get lastDriveBackupAt => _lastDriveBackupAt;
  HealthConsentStatus? get healthConsent => _healthConsent;
  HealthConsentStatus? get driveConsent => _driveConsent;
  DateTime get day => _day;
  bool get isViewingToday => dayKey(_day) == dayKey(clock.now());
  bool get saveFailed => _saveFailed;
  bool get readFailed => _readFailed;

  List<FoodEntry> get todayFoods => _data.foods;
  List<DoseEntry> get todayDoses => _data.doses;
  List<WorkoutRecord> get todayWorkouts => _data.workouts;
  List<WaterRecord> get todayWaters => _data.waters;
  double get todayWaterTotalMl => _data.waters.fold<double>(0, (s, w) => s + w.ml);
  List<WorkoutEntry> get todayWorkoutEntries => [for (final w in _data.workouts) w.workout];
  List<IntakeItem> get todayItems => intakeItemsFor(_data.foods, _data.doses);
  List<({DateTime day, List<IntakeItem> items})> get window7Days => _data.window7Days;

  void attachRepository(JournalRepository? repo) {
    _repo = repo;
  }

  void setFoodLibrary({FoodLibraryRepository? repository, bool broken = false}) =>
      foodLibraryService.attach(repository, broken: broken);

  /// Thư viện món đang mở song song với màn Hôm nay; việc cần thư viện chờ nó mở xong.
  void foodLibraryOpening(Future<void> opening) => foodLibraryService.opening(opening);

  void _invalidateReportCache() {
    _reportDataVersion++;
    _cachedDailyReport = null;
    _cachedPeriodReport7Days = null;
  }

  void clear() {
    _loadGen++;
    _invalidateReportCache();
    _profile = null;
    _hideCalories = false;
    _caution = false;
    _lastWaterMl = 250.0;
    _ageBumpedNotice = null;
    _dayTimesSettings = const DayTimesSettings();
    _notificationsEnabled = false;
    _todaySchedules = const [];
    _todayOccurrences = const [];
    _actualTodaySchedules = const [];
    _allProducts = const [];
    _ingredientsByProduct = const {};
    _dismissedScheduleNoticeSig = null;
    _hiddenTipDay = null;
    _lastFileBackupAt = null;
    _lastDriveBackupAt = null;
    _healthConsent = null;
    _driveConsent = null;
    _data = DayJournalData.empty;
    notifyListeners();
  }

  void clearSaveFailed() {
    _saveFailed = false;
    notifyListeners();
  }

  void clearReadFailed() {
    _readFailed = false;
    notifyListeners();
  }

  /// Bữa mặc định theo giờ trong ngày (giữ cho màn cũ; hàm ở `domain/meal_times.dart`).
  static Meal defaultMealFor(DateTime now, [DayTimesSettings? settings]) => meal_times.defaultMealFor(now, settings);

  /// Giờ mặc định khi ghi cho [day] và [meal] (giữ cho màn cũ; hàm ở `domain/meal_times.dart`).
  static DateTime defaultAtFor(DateTime day, Meal meal, {DateTime? now, DayTimesSettings? settings}) =>
      meal_times.defaultAtFor(day, meal, now: now, settings: settings);

  DateTime atNow() {
    final n = clock.now();
    return DateTime(_day.year, _day.month, _day.day, n.hour, n.minute, n.second);
  }

  Future<void> setDay(DateTime d) async {
    _settingDay = true;
    try {
      viewedDay.setDay(d);
    } finally {
      _settingDay = false;
    }
    notifyListeners();
    await reload();
  }

  Future<void> reload() async {
    final repo = _repo;
    if (repo == null) return;
    final gen = ++_loadGen;
    _markSeen();
    final day = _day;
    final toDay = dayKey(day);
    final now = clock.now();
    final realTodayKey = dayKey(now);
    try {
      final profileF = repo.loadProfile();
      final hideCalF = repo.loadHideCalories();
      final consentProfileF = repo.loadConsentProfile();
      final lastWaterMlF = repo.lastWaterMl();
      final ageBumpedF = repo.loadAgeBumpedNotice();
      final dayDataF = loadDayJournalData(repo, day);
      final dayTimesF = repo.loadDayTimesSettings();
      final notifConsentF = repo.latestNotificationConsent();
      final schedsF = repo.schedulesOn(toDay);
      final occsF = repo.occurrencesOn(toDay);
      final actualTodaySchedsF = repo.schedulesOn(realTodayKey);
      final productsF = repo.listProducts();
      final allIngredientsF = repo.allProductIngredients();
      final dismissedSigF = repo.getUiState('dismissed_schedule_notice_sig');
      final hiddenTipDayF = repo.getUiState('hidden_tip_day');
      final lastBackupRawF = repo.getUiState('last_file_backup_at');
      final healthConsentF = repo.latestHealthConsent();
      final lastDriveRawF = repo.getUiState('last_drive_backup_at');
      final driveConsentF = repo.latestDriveConsent();

      await Future.wait<void>([
        profileF,
        hideCalF,
        consentProfileF,
        lastWaterMlF,
        ageBumpedF,
        dayDataF,
        dayTimesF,
        notifConsentF,
        schedsF,
        occsF,
        actualTodaySchedsF,
        productsF,
        allIngredientsF,
        dismissedSigF,
        hiddenTipDayF,
        lastBackupRawF,
        healthConsentF,
        lastDriveRawF,
        driveConsentF,
      ]);
      if (gen != _loadGen) return;
      final products = await productsF;
      final allIngredients = await allIngredientsF;
      _profile = await profileF;
      _hideCalories = (await hideCalF) ?? false;
      _caution = (await consentProfileF)?.caution ?? false;
      _lastWaterMl = (await lastWaterMlF) ?? 250.0;
      _ageBumpedNotice = await ageBumpedF;
      _data = await dayDataF;
      _dayTimesSettings = await dayTimesF;
      _notificationsEnabled = (await notifConsentF) != null;
      _todaySchedules = await schedsF;
      _todayOccurrences = await occsF;
      _actualTodaySchedules = await actualTodaySchedsF;
      _allProducts = products;
      _ingredientsByProduct = {for (final p in products) p.product.id: allIngredients[p.product.id] ?? const []};
      _dismissedScheduleNoticeSig = await dismissedSigF;
      _hiddenTipDay = await hiddenTipDayF;
      final lastBackupRaw = await lastBackupRawF;
      final lastBackupMs = lastBackupRaw == null ? null : int.tryParse(lastBackupRaw);
      _lastFileBackupAt = lastBackupMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastBackupMs, isUtc: true).toLocal();
      _healthConsent = await healthConsentF;
      final lastDriveRaw = await lastDriveRawF;
      final lastDriveMs = lastDriveRaw == null ? null : int.tryParse(lastDriveRaw);
      _lastDriveBackupAt = lastDriveMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastDriveMs, isUtc: true).toLocal();
      _driveConsent = await driveConsentF;
      _readFailed = false;
      _invalidateReportCache();
    } on JournalStorageException {
      if (gen == _loadGen) _readFailed = true;
    } on StorageFullException {
      if (gen == _loadGen) _readFailed = true;
    } on StateError {
      // Kết nối bị đóng giữa lúc nạp (khôi phục, xóa dữ liệu, đóng app): luồng phiên gắn kết nối mới rồi tự nạp lại.
      return;
    }
    notifyListeners();
  }

  /// Chỉ chạy 1 lần khi phiên vào trạng thái `ready` (`start()` / `onResume`), không gọi trong [reload].
  Future<void> checkAgeBumpOnReady({DateTime? now}) async {
    final repo = _repo;
    if (repo == null) return;
    try {
      final bumped = await _own(() => repo.bumpAgeIfDue(now ?? clock.now()));
      final notice = await repo.loadAgeBumpedNotice();
      final p = bumped == null ? _profile : await repo.loadProfile();
      if (bumped != null) _profile = p;
      _ageBumpedNotice = notice;
      notifyListeners();
    } on JournalStorageException {
      // Không chặn mở app nếu kiểm tra tự tăng tuổi lỗi tạm.
    } on StorageFullException {
      // Không chặn mở app nếu đầy bộ nhớ khi tự tăng tuổi.
    }
  }

  Future<void> dismissAgeBumpedNotice() async {
    final repo = _repo;
    _ageBumpedNotice = null;
    notifyListeners();
    if (repo == null) return;
    try {
      await _own(repo.clearAgeBumpedNotice);
    } on JournalStorageException {
      // Bỏ qua nếu xóa khóa UI lỗi.
    } on StorageFullException {
      // Bỏ qua nếu đầy bộ nhớ.
    }
  }

  Future<T?> _write<T>(Future<T> Function(JournalRepository repo) fn) async {
    final repo = _repo;
    if (repo == null) return null;
    try {
      final res = await fn(repo);
      _saveFailed = false;
      await reload();
      return res;
    } on StorageFullException {
      _saveFailed = true;
    } on JournalStorageException {
      _saveFailed = true;
    }
    notifyListeners();
    return null;
  }

  Future<bool> setHideCalories(bool v) async =>
      (await _write((repo) async {
        await _own(() => repo.saveHideCalories(v));
        return true;
      })) ??
      false;

  Future<bool> completeBodyProfileOnboarding(Profile p) async =>
      (await _write((repo) async {
        await _own(() => repo.saveProfile(p));
        if (await repo.loadHideCalories() == null) {
          await _own(() => repo.saveHideCalories(false));
        }
        await _own(() => repo.saveOnboardingStep(OnboardingStep.done));
        return true;
      })) ??
      false;

  Future<void> saveProfileAndDone(Profile p) => _write((repo) async {
    await _own(() => repo.saveProfile(p));
    await _own(() => repo.saveOnboardingStep(OnboardingStep.done));
  });

  Future<bool> saveProfileFromSettings(Profile p, {required bool caution}) async =>
      (await _write((repo) async {
        await _own(() => repo.saveProfileWithCaution(p, caution: caution));
        await _own(() => repo.clearAgeBumpedNotice());
        return true;
      })) ??
      false;

  DateTime defaultWaterAt([DateTime? now]) {
    final current = now ?? clock.now();
    if (dayKey(_day) == dayKey(current)) {
      return DateTime(_day.year, _day.month, _day.day, current.hour, current.minute, current.second);
    }
    return DateTime(_day.year, _day.month, _day.day, 12, 0);
  }

  Future<int?> addWater(DateTime at, double ml) => _write((repo) => _own(() => repo.addWater(at, ml)));

  Future<int?> quickAddWater({DateTime? now}) => addWater(defaultWaterAt(now), _lastWaterMl);

  Future<bool> deleteWater(int id) async =>
      (await _write((repo) async {
        await _own(() => repo.deleteWater(id));
        return true;
      })) ??
      false;

  Future<void> deleteFoodEntry(int id) => _write((repo) => _own(() => repo.deleteFood(id)));

  // ---- Các API tương thích với khung tạm cũ ----

  Future<void> addItem(IntakeItem it) {
    final keys = {...it.nutrients.keys, ...?it.ulNutrients?.keys};
    final lines = [
      for (final k in keys)
        IntakeLine(
          nutrientId: k,
          source: it.source,
          amounts: it.nutrients.containsKey(k) ? {k: it.nutrients[k]!} : const {},
          ulAmounts: it.ulNutrients != null && it.ulNutrients!.containsKey(k) ? {k: it.ulNutrients![k]!} : null,
        ),
    ];
    final at = it.at ?? atNow();
    if (it.source == IntakeSource.supplement) {
      return _write(
        (repo) => _own(
          () => repo.recordDose(
            DoseInput(
              at: at,
              name: it.label,
              kind: DoseKind.oneOff,
              servings: 1,
              packVersion: pack.version,
              lines: lines,
            ),
          ),
        ),
      );
    }
    return _write(
      (repo) => _own(
        () => repo.addFood(
          FoodEntryInput(
            at: at,
            meal: _mealFromSlot(it.meal),
            name: it.label,
            portionUnit: 'phần',
            portionQty: 1,
            addedSugarKnown: it.addedSugarKnown,
            packVersion: pack.version,
            lines: lines,
          ),
        ),
      ),
    );
  }

  Future<void> recordDose(String name, List<IntakeLine> lines) => _write(
    (repo) => _own(
      () => repo.recordDose(
        DoseInput(at: atNow(), name: name, kind: DoseKind.oneOff, servings: 1, packVersion: pack.version, lines: lines),
      ),
    ),
  );

  Future<void> deleteDoseEntry(int id) => _write((repo) => _own(() => repo.deleteDose(id)));

  // ---- Sản phẩm bổ sung, kho, hộp, ghi/sửa lần uống (Việc 5) ----

  Future<int?> createProductWithIngredientsAndBox({
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
    required List<IngredientDraft> ingredients,
    double? initialBoxRemaining,
    String? initialBoxExpiryMonth,
  }) => _write((repo) async {
    final pid = await _own(() => repo.addProduct(name, countUnit, unitsPerServing, barcode: barcode));
    await _own(() => repo.saveProductIngredients(pid, ingredients));
    if (initialBoxRemaining != null && initialBoxRemaining >= 0) {
      await _own(() => repo.addBox(pid, initialBoxRemaining, expiryMonth: initialBoxExpiryMonth));
    }
    return pid;
  });

  Future<void> removeItemByIndex(int index) {
    var i = index;
    for (final f in _data.foods) {
      final items = intakeItemsOfFood(f);
      if (i < items.length) return deleteFoodEntry(f.id);
      i -= items.length;
    }
    for (final d in _data.doses) {
      final items = intakeItemsOfDose(d);
      if (i < items.length) return deleteDoseEntry(d.id);
      i -= items.length;
    }
    return Future.value();
  }

  Future<void> addWorkout(WorkoutEntry w) => _write((repo) => _own(() => repo.addWorkout(atNow(), w)));

  Future<void> deleteWorkout(int id) => _write((repo) => _own(() => repo.deleteWorkout(id)));

  Future<void> removeWorkoutByIndex(int index) {
    final ws = _data.workouts;
    if (index < 0 || index >= ws.length) return Future.value();
    return deleteWorkout(ws[index].id);
  }

  DailyReport? report() {
    final p = _profile;
    if (p == null) return null;
    if (_dailyReportVersion == _reportDataVersion && _cachedDailyReport != null) {
      return _cachedDailyReport;
    }
    final res = _reports.daily(p, _data);
    _cachedDailyReport = res;
    _dailyReportVersion = _reportDataVersion;
    return res;
  }

  PeriodReport? periodReport7Days() {
    final p = _profile;
    if (p == null) return null;
    if (_periodReportVersion == _reportDataVersion && _cachedPeriodReport7Days != null) {
      return _cachedPeriodReport7Days;
    }
    final res = _reports.period7(p, _data);
    _cachedPeriodReport7Days = res;
    _periodReportVersion = _reportDataVersion;
    return res;
  }

  ActivityLevel suggestedLevel() => suggestActivityLevel(pack, _data.workouts7);

  // ---- Lịch uống, Giờ trong ngày, Nhắc giờ & Bạn có biết (Việc 6) ----

  Future<bool> saveDayTimesSettings(DayTimesSettings settings) async =>
      (await _write((repo) async {
        await _own(() => repo.saveDayTimesSettings(settings));
        return true;
      })) ??
      false;

  Future<bool> grantNotificationConsent(String contentVersion) async =>
      (await _write((repo) async {
        await _own(() => repo.grantNotificationConsent(contentVersion));
        return true;
      })) ??
      false;

  Future<void> _writeUiStateOnly(Future<void> Function(JournalRepository repo) fn) async {
    final repo = _repo;
    if (repo == null) return;
    try {
      await fn(repo);
      _saveFailed = false;
    } on StorageFullException {
      _saveFailed = true;
    } on JournalStorageException {
      _saveFailed = true;
    }
    notifyListeners();
  }

  Future<void> dismissScheduleNotices(String signature) {
    _dismissedScheduleNoticeSig = signature;
    notifyListeners();
    return _writeUiStateOnly((repo) => _own(() => repo.setUiState('dismissed_schedule_notice_sig', signature)));
  }

  Future<void> hideTipCardForToday() {
    final key = dayKey(_day);
    _hiddenTipDay = key;
    notifyListeners();
    return _writeUiStateOnly((repo) => _own(() => repo.setUiState('hidden_tip_day', key)));
  }

  Future<int?> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom}) =>
      _write((repo) => _own(() => repo.addSchedule(productId, timeOfDay, servings, validFrom: validFrom)));

  Future<ScheduleChange?> updateSchedule(int id, {int? timeOfDay, double? servings, required String today}) =>
      _write((repo) => _own(() => repo.updateSchedule(id, timeOfDay: timeOfDay, servings: servings, today: today)));

  Future<void> endSchedule(int id, {required String today}) =>
      _write((repo) => _own(() => repo.endSchedule(id, today: today)));

  /// Kiểm tra vượt UL theo tổng lịch hằng ngày (kèm override cho màn Đặt lịch xem trước).
  List<UlFlag> scheduledUlFlags({List<Schedule>? overrideSchedules}) {
    return _safety.ulFlags(
      profile: _profile,
      schedules: overrideSchedules ?? _todaySchedules,
      products: _allProducts,
      ingredients: _ingredientsByProduct,
    );
  }

  /// Đánh giá 5 quy tắc lịch từ gói dữ liệu (thuần dữ liệu).
  List<ScheduleNotice> scheduleNotices({List<Schedule>? overrideSchedules}) {
    return _safety.notices(
      schedules: overrideSchedules ?? _todaySchedules,
      ingredients: _ingredientsByProduct,
      dayTimes: _dayTimesSettings,
    );
  }

  String scheduleNoticeSignature(List<ScheduleNotice> notices) {
    return ScheduleSafetyUseCase.signature(notices);
  }

  /// Chọn câu "Bạn có biết" cho hôm nay (1 câu/ngày, ẩn nếu vượt UL hoặc đã bấm Ẩn).
  ScheduleRule? todayTipRule({required bool hasUlWarnings}) {
    return _safety.tipRule(
      day: _day,
      isViewingToday: isViewingToday,
      dayTimes: _dayTimesSettings,
      hasUlWarnings: hasUlWarnings,
      tipHidden: tipHiddenToday,
      notices: scheduleNotices(),
      products: _allProducts,
      ingredients: _ingredientsByProduct,
    );
  }

  Future<void> recordFileBackupAt(DateTime at) async {
    _lastFileBackupAt = at.toLocal();
    notifyListeners();
    final repo = _repo;
    if (repo == null) return;
    try {
      await _own(() => repo.setUiState('last_file_backup_at', at.toUtc().millisecondsSinceEpoch.toString()));
    } on JournalStorageException {
      // Bỏ qua nếu không lưu được dấu thời gian.
    } on StorageFullException {
      // Bỏ qua nếu đầy bộ nhớ.
    }
  }

  Future<void> recordDriveBackupAt(DateTime at) async {
    _lastDriveBackupAt = at.toLocal();
    notifyListeners();
    final repo = _repo;
    if (repo == null) return;
    try {
      await _own(() => repo.setUiState('last_drive_backup_at', at.toUtc().millisecondsSinceEpoch.toString()));
    } on JournalStorageException {
      // Bỏ qua nếu không lưu được dấu thời gian.
    } on StorageFullException {
      // Bỏ qua nếu đầy bộ nhớ.
    }
  }

  Future<bool> grantDriveConsent(String contentVersion) async =>
      (await _write((repo) async {
        await _own(() => repo.grantDriveConsent(contentVersion));
        return true;
      })) ??
      false;

  Future<bool> withdrawDriveConsent() async =>
      (await _write((repo) async {
        await _own(() => repo.withdrawDriveConsent());
        await _own(() => repo.deleteUiState('last_drive_backup_at'));
        return true;
      })) ??
      false;

  static Meal _mealFromSlot(MealSlot? s) => switch (s) {
    MealSlot.breakfast => Meal.breakfast,
    MealSlot.lunch => Meal.lunch,
    MealSlot.dinner => Meal.dinner,
    MealSlot.snack || null => Meal.snack,
  };
}
