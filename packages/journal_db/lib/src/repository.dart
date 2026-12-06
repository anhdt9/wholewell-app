/// Lưu trữ nhật ký, bất đồng bộ (đặc tả encrypted-db, mục Interface).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';

import 'intake.dart';
import 'journal_change.dart';
import 'models.dart';
import 'schema.dart';
import 'stock_forecast.dart';
import 'stock_plan.dart';

/// Phần lưu trữ mà trạng thái app dùng. Kho, lịch uống chỉ có ở bản CSDL
/// (`DriftJournalRepository`); bản bộ nhớ dùng để test giao diện.
abstract interface class JournalRepository {
  /// Phát sau mỗi lần ghi xong (ADR 0015): `seq` và tập bảng có thể đã đổi. Ghi lỗi thì không phát.
  Stream<JournalChange> get changes;

  /// `seq` của lần ghi xong gần nhất (0 khi chưa ghi gì); tăng đồng bộ trước khi phát sự kiện.
  int get lastChangeSeq;

  /// Chạy [action] (gồm nhiều lần ghi của một thao tác người dùng) trong một giao dịch: lỗi ở bất kỳ bước nào thì
  /// không lần ghi nào được giữ, và `changes` chỉ phát khi cả giao dịch xong. Gọi lồng thì chạy trong giao dịch ngoài.
  Future<T> transaction<T>(Future<T> Function() action);

  Future<HealthConsentStatus?> latestHealthConsent();
  Future<ConsentProfileState?> loadConsentProfile();

  /// Đồng ý mới cùng câu trả lời ở bước Điều kiện; [sex] null thì giữ giới tính đã lưu.
  Future<void> upgradeHealthConsent({
    required String contentVersion,
    required int ageYears,
    Sex? sex,
    required bool caution,
  });

  /// null khi chưa xong Hồ sơ cơ thể (giới tính, chiều cao, cân nặng còn trống).
  Future<Profile?> loadProfile();
  Future<void> saveProfile(Profile p);
  Future<void> saveProfileWithCaution(Profile p, {required bool caution});
  Future<int?> bumpAgeIfDue(DateTime now);

  /// null: chưa chọn (màn Hiển thị calo không chọn sẵn).
  Future<bool?> loadHideCalories();
  Future<void> saveHideCalories(bool v);

  Future<DayTimesSettings> loadDayTimesSettings();
  Future<void> saveDayTimesSettings(DayTimesSettings settings);
  Future<void> saveShowTipCard(bool show);

  Future<HealthConsentStatus?> latestNotificationConsent();
  Future<void> grantNotificationConsent(String contentVersion);
  Future<void> withdrawNotificationConsent();

  Future<HealthConsentStatus?> latestDriveConsent();
  Future<void> grantDriveConsent(String contentVersion);
  Future<void> withdrawDriveConsent();

  Future<OnboardingStep> loadOnboardingStep();
  Future<void> saveOnboardingStep(OnboardingStep s);

  Future<String?> getUiState(String key);

  /// Giá trị của nhiều khóa trong một lần đọc; khóa chưa có thì không có trong map.
  Future<Map<String, String>> getUiStates(Iterable<String> keys);
  Future<void> setUiState(String key, String value);
  Future<void> deleteUiState(String key);
  Future<int?> loadAgeBumpedNotice();
  Future<void> clearAgeBumpedNotice();

  Future<int> addWater(DateTime at, double ml);
  Future<void> updateWater(int id, {required DateTime at, required double ml});
  Future<void> deleteWater(int id);
  Future<List<WaterRecord>> waterOn(String day);
  Future<List<WaterRecord>> waterBetween(String fromDay, String toDay);
  Future<double?> lastWaterMl();

  /// Số ngày khác nhau có ít nhất một mục (món, lần uống, nước, buổi tập), đếm tối đa tới [atMost] (nhắc sao lưu chỉ
  /// cần biết đã đủ vài ngày chưa). [fromDay], [toDay] (YYYY-MM-DD, tính cả hai đầu): chỉ đếm trong khoảng này.
  Future<int> entryDayCount({int atMost = 1000, String? fromDay, String? toDay});

  /// Xóa ngay một mục nhật ký và trả bản để [restoreEntry] làm lại; null khi mục không còn. Lần uống: trả kho và bỏ
  /// đánh dấu lần theo lịch như [deleteDose].
  Future<DeletedEntry?> deleteEntry(JournalEntryKind kind, int id);

  /// Hoàn tác [deleteEntry] trong một giao dịch, trả mã của mục (mã cũ khi còn trống). Lần uống: trừ lại đúng các
  /// hộp đã trừ (bỏ hộp đã xóa, không trừ quá số còn) và đánh dấu lại lần theo lịch, trừ khi lần đó đã có lần uống
  /// khác. `StateError` khi bản này đã khôi phục rồi; `ArgumentError` khi không phải bản của kho này.
  Future<int> restoreEntry(DeletedEntry deleted);

  Future<int> addFood(FoodEntryInput e);
  Future<void> deleteFood(int id);
  Future<FoodEntry?> foodById(int id);
  Future<void> moveFood(int id, DateTime at);
  Future<void> updateFoodMeta(int id, {required DateTime at, required Meal meal});
  Future<void> scaleLabelFoodPortion(int id, double newQty, {DateTime? at, Meal? meal});
  Future<void> replaceFoodLines(
    int id, {
    required double portionQty,
    String? portionUnit,
    DateTime? at,
    Meal? meal,
    required List<IntakeLine> lines,
    required String packVersion,
  });
  Future<List<FoodEntry>> foodsOn(String day);
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay);
  Future<List<FoodEntry>> recentFoods({int limit = 20});

  Future<int> saveCustomFood(CustomFoodInput input);
  Future<List<CustomFood>> searchCustomFoods(String query, {int limit = 30});
  Future<void> archiveCustomFood(int id);

  Future<int> addProduct(String name, CountUnit unit, double unitsPerServing, {String? barcode});
  Future<Product> productById(int id);
  Future<Product?> productByBarcode(String barcode);
  Future<List<ProductSummary>> listProducts({bool includeArchived = false});
  Future<Map<int, List<ProductIngredient>>> allProductIngredients();
  Future<ProductDetail> productDetail(int productId);
  Future<void> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
  });
  Future<void> archiveProduct(int id);
  Future<void> saveProductIngredients(int productId, List<IngredientDraft> items);

  Future<int> addBox(int productId, double remaining, {String? expiryMonth});
  Future<List<StockBox>> boxesOf(int productId);
  Future<void> updateBox(int boxId, {required double remaining, String? expiryMonth});

  /// Xóa ngay một hộp cùng các dòng trừ kho trỏ tới nó và trả bản để [restoreBox] làm lại; null khi hộp không còn.
  Future<DeletedBox?> deleteBox(int boxId);

  /// Hoàn tác [deleteBox] trong một giao dịch, trả mã hộp (mã cũ khi còn trống). Số còn lại và hạn dùng như lúc xóa;
  /// dòng trừ kho gắn lại cho lần uống còn trong nhật ký. `StateError` khi bản này đã khôi phục rồi; `ArgumentError`
  /// khi không phải bản của kho này.
  Future<int> restoreBox(DeletedBox deleted);

  /// [validTo]: ngày đầu tiên lịch hết hiệu lực (khoảng `[validFrom, validTo)`); null: không ngày kết thúc. Lịch một
  /// lần: `validFrom` hôm nay, `validTo` ngày mai.
  ///
  /// [weekdays]: mặt nạ 7 thứ (mặc định cả tuần); [anytime]: không giờ cố định ([timeOfDay] là giờ nhắc nếu [remind]).
  Future<int> addSchedule(
    int productId,
    int timeOfDay,
    double servings, {
    required String validFrom,
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
  });

  /// Sửa lịch: đóng dòng cũ ở ngày áp dụng và mở dòng mới (trường không truyền giữ như cũ; [end] không truyền thì giữ
  /// ngày kết thúc cũ). Lỗi `StateError` khi lịch không còn chạy từ ngày áp dụng.
  Future<ScheduleChange> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  });

  /// Kết thúc lịch từ [today] (hôm nay đã đánh dấu thì từ ngày mai); trả ngày lịch hết hiệu lực. Lịch đã có ngày kết
  /// thúc sớm hơn thì giữ nguyên; muộn hơn (vd. lịch một lần) thì rút lại.
  Future<String> endSchedule(int id, {required String today});
  Future<List<Schedule>> schedulesOn(String day);

  /// Mọi lịch chưa kết thúc tính tới [day] (`validTo == null || validTo > day`), gồm cả lịch bắt đầu sau [day]; xếp
  /// theo giờ rồi mã (cho nhắc giờ ở phần native biết ngày hiệu lực).
  Future<List<Schedule>> schedulesFrom(String day);
  Future<List<Occurrence>> occurrencesOn(String day);
  Future<void> skipOccurrence(OccurrenceRef o);
  Future<void> clearOccurrence(OccurrenceRef o);
  Future<void> relinkDoseOccurrence(int doseId, OccurrenceRef? newOccurrence);

  Future<DoseResult> recordDose(DoseInput d);
  Future<DoseResult> updateDose(UpdateDoseInput input);
  Future<void> moveDose(int id, DateTime at);
  Future<void> deleteDose(int id);

  /// Bản chụp lần uống [id] trước khi sửa; null khi không còn.
  Future<DoseSnapshot?> doseSnapshot(int id);

  /// Trả lần uống về đúng [snapshot] trong một giao dịch: trả phần kho đang trừ rồi trừ lại đúng từng hộp như bản chụp,
  /// thay giờ, tên, loại, khẩu phần, dòng chất, gắn lại lần theo lịch. Lỗi `StateError` khi lần uống không còn.
  Future<void> restoreDose(DoseSnapshot snapshot);
  Future<List<DoseEntry>> dosesOn(String day);
  Future<List<DoseEntry>> dosesBetween(String fromDay, String toDay);

  Future<int> addWorkout(DateTime startAt, WorkoutEntry w);
  Future<void> updateWorkout(int id, DateTime startAt, WorkoutEntry w);
  Future<void> deleteWorkout(int id);
  Future<List<WorkoutRecord>> workoutsOn(String day);
  Future<List<WorkoutRecord>> workoutsBetween(String fromDay, String toDay);

  /// Mã các hoạt động ghi gần nhất (theo giờ bắt đầu), mỗi mã một lần, mới nhất trước, tối đa [limit].
  Future<List<String>> recentActivityCodes({int limit = 5});

  Future<void> close();

  /// Xuất toàn bộ dữ liệu người dùng dạng JSON đọc được (dùng cho Quyền riêng tư → Xuất dữ liệu).
  Future<Map<String, Object?>> exportReadableJson();

  /// Cùng nội dung với [exportReadableJson] dạng các khúc chữ JSON nối liền nhau, đọc từng phần bảng: ghi thẳng ra tệp
  /// mà không giữ cả bản xuất trong bộ nhớ (nhật ký nhiều năm có hàng trăm nghìn dòng chất).
  Stream<String> readableJsonChunks();
}

/// Bản bộ nhớ (test giao diện). Không có kho: lần uống không trừ hộp nào.
class InMemoryJournalRepository implements JournalRepository {
  /// Bản trong bộ nhớ (test, máy không hỗ trợ): chạy thẳng, không hoàn tác khi lỗi.
  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  final _changes = StreamController<JournalChange>.broadcast();
  int _seq = 0;
  HealthConsentStatus? _consent;
  int _ageYears;
  String _ageEnteredOn;
  bool _caution;
  String _cautionAnsweredOn;
  Sex? _sex;
  Profile? _profile;
  bool? _hide;
  DayTimesSettings _dayTimesSettings = const DayTimesSettings();
  HealthConsentStatus? _notificationConsent;
  HealthConsentStatus? _driveConsent;
  OnboardingStep _step = OnboardingStep.bodyProfile;
  final _uiState = <String, String>{};
  final _foods = <FoodEntry>[];
  final _customFoods = <CustomFood>[];
  final _products = <Product>[];
  final _ingredients = <ProductIngredient>[];
  final _boxes = <StockBox>[];
  final _schedules = <Schedule>[];
  final _occurrences = <Occurrence>[];
  final _doses = <DoseEntry>[];
  final _workouts = <WorkoutRecord>[];
  final _waters = <WaterRecord>[];
  int _nextId = 1;

  /// Mặc định khởi tạo sẵn đồng ý [mvpConsentVersion] để tương thích các test giao diện/state cũ.
  InMemoryJournalRepository({
    String? initialConsentVersion = mvpConsentVersion,
    bool initialCaution = false,
    int initialAgeYears = 30,
    String? initialAgeEnteredOn,
    String? initialCautionAnsweredOn,
  }) : _consent = initialConsentVersion == null ? null : HealthConsentStatus(initialConsentVersion, clock.now()),
       _ageYears = initialAgeYears,
       _ageEnteredOn = initialAgeEnteredOn ?? dayKey(clock.now()),
       _caution = initialCaution,
       _cautionAnsweredOn = initialCautionAnsweredOn ?? dayKey(clock.now());

  void _changed(Set<String> tables) {
    _seq++;
    _changes.add(JournalChange(_seq, tables));
  }

  @override
  Stream<JournalChange> get changes => _changes.stream;

  @override
  int get lastChangeSeq => _seq;

  @override
  Future<HealthConsentStatus?> latestHealthConsent() async => _consent;

  @override
  Future<ConsentProfileState?> loadConsentProfile() async => (
    ageYears: _ageYears,
    ageEnteredOn: _ageEnteredOn,
    sex: _profile?.sex ?? _sex,
    caution: _caution,
    cautionAnsweredOn: _cautionAnsweredOn,
  );

  @override
  Future<void> upgradeHealthConsent({
    required String contentVersion,
    required int ageYears,
    Sex? sex,
    required bool caution,
  }) async {
    final today = dayKey(clock.now());
    _consent = HealthConsentStatus(contentVersion, clock.now());
    _sex = sex ?? _sex;
    if (_ageYears != ageYears) {
      _ageYears = ageYears;
      _ageEnteredOn = today;
    }
    _caution = caution;
    _cautionAnsweredOn = today;
    if (_profile != null) {
      final p = _profile!;
      _profile = Profile(
        ageYears: ageYears,
        sex: sex ?? p.sex,
        heightCm: p.heightCm,
        weightKg: p.weightKg,
        stage: p.stage,
        gestationWeek: p.gestationWeek,
        prePregnancyBmi: p.prePregnancyBmi,
        monthsPostpartum: p.monthsPostpartum,
        activityLevel: p.activityLevel,
      );
    }
    _changed(JournalWrites.upgradeHealthConsent);
  }

  @override
  Future<Profile?> loadProfile() async => _profile;
  @override
  Future<void> saveProfile(Profile p) async {
    if (_ageYears != p.ageYears) {
      _ageYears = p.ageYears;
      _ageEnteredOn = dayKey(clock.now());
    }
    _profile = p;
    _changed(JournalWrites.profile);
  }

  @override
  Future<void> saveProfileWithCaution(Profile p, {required bool caution}) async {
    final today = dayKey(clock.now());
    if (_ageYears != p.ageYears) {
      _ageYears = p.ageYears;
      _ageEnteredOn = today;
    }
    _caution = caution;
    _cautionAnsweredOn = today;
    _profile = p;
    _changed(JournalWrites.profile);
  }

  @override
  Future<int?> bumpAgeIfDue(DateTime now) async {
    final bump = computeAgeBump(_ageYears, _ageEnteredOn, now);
    if (bump == null) {
      _changed(JournalWrites.bumpAgeIfDue);
      return null;
    }
    _ageYears = bump.newAgeYears;
    _ageEnteredOn = bump.newEnteredOn;
    if (_profile != null) {
      final p = _profile!;
      _profile = Profile(
        ageYears: bump.newAgeYears,
        sex: p.sex,
        heightCm: p.heightCm,
        weightKg: p.weightKg,
        stage: p.stage,
        gestationWeek: p.gestationWeek,
        prePregnancyBmi: p.prePregnancyBmi,
        monthsPostpartum: p.monthsPostpartum,
        activityLevel: p.activityLevel,
      );
    }
    _uiState[ageBumpedNoticeKey] = '${bump.newAgeYears}';
    _changed(JournalWrites.bumpAgeIfDue);
    return bump.newAgeYears;
  }

  @override
  Future<bool?> loadHideCalories() async => _hide;
  @override
  Future<void> saveHideCalories(bool v) async {
    _hide = v;
    _changed(JournalWrites.settings);
  }

  @override
  Future<DayTimesSettings> loadDayTimesSettings() async => _dayTimesSettings;

  @override
  Future<void> saveDayTimesSettings(DayTimesSettings settings) async {
    _dayTimesSettings = settings;
    _changed(JournalWrites.settings);
  }

  @override
  Future<void> saveShowTipCard(bool show) async {
    _dayTimesSettings = _dayTimesSettings.copyWith(showTipCard: show);
    _changed(JournalWrites.settings);
  }

  @override
  Future<HealthConsentStatus?> latestNotificationConsent() async => _notificationConsent;

  @override
  Future<void> grantNotificationConsent(String contentVersion) async {
    _notificationConsent = HealthConsentStatus(contentVersion, clock.now());
    _changed(JournalWrites.consents);
  }

  @override
  Future<void> withdrawNotificationConsent() async {
    _notificationConsent = null;
    _changed(JournalWrites.consents);
  }

  @override
  Future<HealthConsentStatus?> latestDriveConsent() async => _driveConsent;

  @override
  Future<void> grantDriveConsent(String contentVersion) async {
    _driveConsent = HealthConsentStatus(contentVersion, clock.now());
    _changed(JournalWrites.consents);
  }

  @override
  Future<void> withdrawDriveConsent() async {
    _driveConsent = null;
    _changed(JournalWrites.consents);
  }

  @override
  Future<OnboardingStep> loadOnboardingStep() async => _step;
  @override
  Future<void> saveOnboardingStep(OnboardingStep s) async {
    _step = s;
    _changed(JournalWrites.onboardingStep);
  }

  @override
  Future<String?> getUiState(String key) async => _uiState[key];

  @override
  Future<Map<String, String>> getUiStates(Iterable<String> keys) async => {for (final k in keys) k: ?_uiState[k]};

  @override
  Future<void> setUiState(String key, String value) async {
    _uiState[key] = value;
    _changed(JournalWrites.uiState);
  }

  @override
  Future<void> deleteUiState(String key) async {
    _uiState.remove(key);
    _changed(JournalWrites.uiState);
  }

  @override
  Future<int?> loadAgeBumpedNotice() async => int.tryParse(_uiState[ageBumpedNoticeKey] ?? '');
  @override
  Future<void> clearAgeBumpedNotice() => deleteUiState(ageBumpedNoticeKey);

  @override
  Future<int> addWater(DateTime at, double ml) async {
    final id = _nextId++;
    _waters.add(WaterRecord(id, at, ml));
    _changed(JournalWrites.water);
    return id;
  }

  @override
  Future<void> updateWater(int id, {required DateTime at, required double ml}) async {
    final idx = _waters.indexWhere((w) => w.id == id);
    if (idx >= 0) _waters[idx] = WaterRecord(id, at, ml);
    _changed(JournalWrites.water);
  }

  @override
  Future<void> deleteWater(int id) async {
    _waters.removeWhere((w) => w.id == id);
    _changed(JournalWrites.water);
  }

  @override
  Future<int> entryDayCount({int atMost = 1000, String? fromDay, String? toDay}) async {
    final days = {
      for (final f in _foods) f.day,
      for (final d in _doses) d.day,
      for (final w in _workouts) w.day,
      for (final w in _waters) dayKey(w.at),
    };
    final n = days
        .where((d) => (fromDay == null || d.compareTo(fromDay) >= 0) && (toDay == null || d.compareTo(toDay) <= 0))
        .length;
    return n < atMost ? n : atMost;
  }

  @override
  Future<List<WaterRecord>> waterOn(String day) async =>
      [
        for (final w in _waters)
          if (dayKey(w.at) == day) w,
      ]..sort((a, b) {
        final c = a.at.compareTo(b.at);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<List<WaterRecord>> waterBetween(String fromDay, String toDay) async =>
      [
        for (final w in _waters)
          if (dayKey(w.at).compareTo(fromDay) >= 0 && dayKey(w.at).compareTo(toDay) <= 0) w,
      ]..sort((a, b) {
        final d = dayKey(a.at).compareTo(dayKey(b.at));
        if (d != 0) return d;
        final c = a.at.compareTo(b.at);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<double?> lastWaterMl() async {
    if (_waters.isEmpty) return null;
    final sorted = [..._waters]
      ..sort((a, b) {
        final c = b.at.compareTo(a.at);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return sorted.first.ml;
  }

  @override
  Future<DeletedEntry?> deleteEntry(JournalEntryKind kind, int id) async {
    final Object? entry;
    Occurrence? occurrence;
    switch (kind) {
      case JournalEntryKind.food:
        entry = _take<FoodEntry>(_foods, (f) => f.id == id);
      case JournalEntryKind.dose:
        final dose = _take(_doses, (d) => d.id == id);
        if (dose != null) {
          _restoreDeductions(dose.deductions);
          occurrence = _take(_occurrences, (o) => o.doseEntryId == id);
        }
        entry = dose;
      case JournalEntryKind.water:
        entry = _take<WaterRecord>(_waters, (w) => w.id == id);
      case JournalEntryKind.workout:
        entry = _take<WorkoutRecord>(_workouts, (w) => w.id == id);
    }
    _changed(JournalWrites.entry(kind));
    return entry == null ? null : _MemoryDeletedEntry(this, kind, id, entry, occurrence);
  }

  static T? _take<T>(List<T> list, bool Function(T) test) {
    final i = list.indexWhere(test);
    return i < 0 ? null : list.removeAt(i);
  }

  @override
  Future<int> restoreEntry(DeletedEntry deleted) async {
    if (deleted is! _MemoryDeletedEntry || !identical(deleted.owner, this)) {
      throw ArgumentError.value(deleted, 'deleted', 'Không phải bản xóa của kho này');
    }
    if (deleted.restored) throw StateError('Mục này đã khôi phục');
    deleted.restored = true;
    // Bộ đếm mã chỉ tăng nên mã cũ còn trống.
    switch (deleted.entry) {
      case final FoodEntry food:
        _foods.add(food);
      case final DoseEntry dose:
        _addDeletedDose(dose, deleted.occurrence);
      case final WaterRecord water:
        _waters.add(water);
      case final WorkoutRecord workout:
        _workouts.add(workout);
    }
    _changed(JournalWrites.entry(deleted.kind));
    return deleted.id;
  }

  void _addDeletedDose(DoseEntry old, Occurrence? occurrence) {
    final deductions = <BoxDeduction>[];
    for (final x in old.deductions) {
      final i = _boxes.indexWhere((b) => b.id == x.boxId);
      if (i < 0) continue;
      final b = _boxes[i];
      final amount = math.min(x.amount, b.remaining);
      if (amount <= 0) continue;
      _boxes[i] = StockBox(b.id, b.productId, roundUnits(b.remaining - amount), b.expiryMonth);
      deductions.add(BoxDeduction(b.id, amount));
    }
    _doses.add(
      DoseEntry(
        id: old.id,
        at: old.at,
        day: old.day,
        productId: old.productId,
        name: old.name,
        kind: old.kind,
        servings: old.servings,
        packVersion: old.packVersion,
        lines: old.lines,
        deductions: List.unmodifiable(deductions),
      ),
    );
    if (occurrence == null) return;
    bool same(Occurrence o) => o.scheduleId == occurrence.scheduleId && o.day == occurrence.day;
    if (_occurrences.any((o) => same(o) && o.status == OccurrenceStatus.taken)) return;
    _occurrences
      ..removeWhere(same)
      ..add(occurrence);
  }

  @override
  Future<int> addFood(FoodEntryInput e) async {
    checkLinesWritable(e.lines);
    final id = _nextId++;
    _foods.add(
      FoodEntry(
        id: id,
        at: e.at,
        day: dayKey(e.at),
        meal: e.meal,
        name: e.name,
        foodRef: e.foodRef,
        portionUnit: e.portionUnit,
        portionQty: e.portionQty,
        labelBasisQty: e.labelBasisQty,
        labelBasisUnit: e.labelBasisUnit,
        addedSugarKnown: e.addedSugarKnown,
        packVersion: e.packVersion,
        lines: List.unmodifiable(e.lines),
      ),
    );
    _changed(JournalWrites.food);
    return id;
  }

  @override
  Future<void> deleteFood(int id) async {
    _foods.removeWhere((f) => f.id == id);
    _changed(JournalWrites.food);
  }

  @override
  Future<FoodEntry?> foodById(int id) async {
    for (final f in _foods) {
      if (f.id == id) return f;
    }
    return null;
  }

  @override
  Future<void> moveFood(int id, DateTime at) async {
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) {
      _changed(JournalWrites.food);
      return;
    }
    final f = _foods[idx];
    _foods[idx] = FoodEntry(
      id: f.id,
      at: at,
      day: dayKey(at),
      meal: f.meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: f.portionUnit,
      portionQty: f.portionQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: f.packVersion,
      lines: f.lines,
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<void> updateFoodMeta(int id, {required DateTime at, required Meal meal}) async {
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) {
      _changed(JournalWrites.food);
      return;
    }
    final f = _foods[idx];
    _foods[idx] = FoodEntry(
      id: f.id,
      at: at,
      day: dayKey(at),
      meal: meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: f.portionUnit,
      portionQty: f.portionQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: f.packVersion,
      lines: f.lines,
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<void> scaleLabelFoodPortion(int id, double newQty, {DateTime? at, Meal? meal}) async {
    if (newQty <= 0) throw ArgumentError.value(newQty, 'newQty');
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) throw StateError('Không có món $id');
    final f = _foods[idx];
    if (f.labelBasisQty == null) {
      throw StateError('Món không theo nhãn: tính lại theo gói dữ liệu (replaceFoodLines)');
    }
    final factor = newQty / f.portionQty;
    final nextAt = at ?? f.at;
    _foods[idx] = FoodEntry(
      id: f.id,
      at: nextAt,
      day: dayKey(nextAt),
      meal: meal ?? f.meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: f.portionUnit,
      portionQty: newQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: f.packVersion,
      lines: List.unmodifiable([for (final l in f.lines) l.scaled(factor)]),
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<void> replaceFoodLines(
    int id, {
    required double portionQty,
    String? portionUnit,
    DateTime? at,
    Meal? meal,
    required List<IntakeLine> lines,
    required String packVersion,
  }) async {
    if (portionQty <= 0) throw ArgumentError.value(portionQty, 'portionQty');
    checkLinesWritable(lines);
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) throw StateError('Không có món $id');
    final f = _foods[idx];
    final nextAt = at ?? f.at;
    _foods[idx] = FoodEntry(
      id: f.id,
      at: nextAt,
      day: dayKey(nextAt),
      meal: meal ?? f.meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: portionUnit ?? f.portionUnit,
      portionQty: portionQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: packVersion,
      lines: List.unmodifiable(lines),
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<List<FoodEntry>> foodsOn(String day) async => [
    for (final f in _foods)
      if (f.day == day) f,
  ]..sort((a, b) => a.at.compareTo(b.at));

  @override
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay) async =>
      [
        for (final f in _foods)
          if (f.day.compareTo(fromDay) >= 0 && f.day.compareTo(toDay) <= 0) f,
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.at.compareTo(b.at);
      });

  @override
  Future<List<FoodEntry>> recentFoods({int limit = 20}) async {
    final sorted = [..._foods]
      ..sort((a, b) {
        final c = b.at.compareTo(a.at);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    final seen = <String>{};
    final out = <FoodEntry>[];
    for (final f in sorted) {
      final key = f.foodRef ?? 'label:${f.name.trim().toLowerCase()}';
      if (seen.add(key)) {
        out.add(f);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  @override
  Future<int> saveCustomFood(CustomFoodInput input) async {
    final id = _nextId++;
    _customFoods.add(
      CustomFood(
        id: id,
        name: input.name,
        portionUnit: input.portionUnit,
        labelBasisQty: input.labelBasisQty,
        labelBasisUnit: input.labelBasisUnit,
        createdAt: clock.now(),
        archived: false,
        lines: List.unmodifiable(input.lines),
      ),
    );
    _changed(JournalWrites.saveCustomFood);
    return id;
  }

  @override
  Future<List<CustomFood>> searchCustomFoods(String query, {int limit = 30}) async {
    final q = normalizeSearchAscii(query);
    final active = [
      for (final c in _customFoods)
        if (!c.archived) c,
    ]..sort((a, b) => b.id.compareTo(a.id));
    final out = <CustomFood>[];
    for (final c in active) {
      if (q.isEmpty || normalizeSearchAscii(c.name).contains(q)) {
        out.add(c);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  @override
  Future<void> archiveCustomFood(int id) async {
    final idx = _customFoods.indexWhere((c) => c.id == id);
    if (idx < 0) {
      _changed(JournalWrites.archiveCustomFood);
      return;
    }
    final c = _customFoods[idx];
    _customFoods[idx] = CustomFood(
      id: c.id,
      name: c.name,
      portionUnit: c.portionUnit,
      labelBasisQty: c.labelBasisQty,
      labelBasisUnit: c.labelBasisUnit,
      createdAt: c.createdAt,
      archived: true,
      lines: c.lines,
    );
    _changed(JournalWrites.archiveCustomFood);
  }

  @override
  Future<int> addProduct(String name, CountUnit unit, double unitsPerServing, {String? barcode}) async {
    final id = _nextId++;
    _products.add(Product(id, name, unit, unitsPerServing, barcode: barcode));
    _changed(JournalWrites.product);
    return id;
  }

  @override
  Future<Product> productById(int id) async =>
      _products.firstWhere((p) => p.id == id, orElse: () => throw StateError('Không có sản phẩm $id'));

  @override
  Future<Product?> productByBarcode(String barcode) async {
    for (final p in _products) {
      if (!p.archived && p.barcode == barcode) return p;
    }
    return null;
  }

  @override
  Future<List<ProductSummary>> listProducts({bool includeArchived = false}) async {
    final now = clock.now();
    final today = dayKey(now);
    final from = dayKey(now.subtract(const Duration(days: 13)));
    final out = <ProductSummary>[];
    final scheds = await schedulesFrom(today);
    final markedToday = {for (final o in await occurrencesOn(today)) o.scheduleId};
    for (final p in _products) {
      if (!includeArchived && p.archived) continue;
      final boxes = [
        for (final b in _boxes)
          if (b.productId == p.id) b,
      ];
      final recent = [
        for (final d in _doses)
          if (d.productId == p.id && d.day.compareTo(from) >= 0 && d.day.compareTo(today) <= 0) d,
      ];
      out.add(
        productStockSummary(
          product: p,
          boxes: boxes,
          schedules: [
            for (final s in scheds)
              if (s.productId == p.id) s,
          ],
          markedToday: markedToday,
          recentDoses14Days: recent,
          now: now,
        ),
      );
    }
    return out;
  }

  @override
  Future<Map<int, List<ProductIngredient>>> allProductIngredients() async {
    final out = <int, List<ProductIngredient>>{};
    for (final i in _ingredients) {
      (out[i.productId] ??= []).add(i);
    }
    return out;
  }

  @override
  Future<ProductDetail> productDetail(int productId) async {
    final p = await productById(productId);
    final ing = [
      for (final i in _ingredients)
        if (i.productId == productId) i,
    ];
    final boxes = await boxesOf(productId);
    return ProductDetail(product: p, ingredients: ing, boxes: boxes);
  }

  @override
  Future<void> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
  }) async {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx < 0) throw StateError('Không có sản phẩm $id');
    final old = _products[idx];
    _products[idx] = Product(id, name, countUnit, unitsPerServing, barcode: barcode, archived: old.archived);
    _changed(JournalWrites.product);
  }

  @override
  Future<void> archiveProduct(int id) async {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx < 0) throw StateError('Không có sản phẩm $id');
    final old = _products[idx];
    _products[idx] = Product(
      old.id,
      old.name,
      old.countUnit,
      old.unitsPerServing,
      barcode: old.barcode,
      archived: true,
    );
    final today = dayKey(clock.now());
    for (var i = 0; i < _schedules.length; i++) {
      final s = _schedules[i];
      if (s.productId == id && (s.validTo == null || s.validTo!.compareTo(today) > 0)) {
        final to = today.compareTo(s.validFrom) < 0 ? s.validFrom : today;
        _schedules[i] = s.withValidTo(to);
      }
    }
    _changed(JournalWrites.archiveProduct);
  }

  @override
  Future<void> saveProductIngredients(int productId, List<IngredientDraft> items) async {
    await productById(productId);
    _ingredients.removeWhere((i) => i.productId == productId);
    for (final item in items) {
      _ingredients.add(
        ProductIngredient(
          id: _nextId++,
          productId: productId,
          nutrientId: item.nutrientId,
          freeName: item.freeName,
          form: item.form,
          amountPerServing: item.amountPerServing,
          unit: item.unit,
          labelAmount: item.labelAmount,
          labelUnit: item.labelUnit,
          isCompound: item.isCompound,
          origin: item.origin,
          confirmed: item.confirmed,
          folicAcidUg: item.folicAcidUg,
        ),
      );
    }
    _changed(JournalWrites.ingredients);
  }

  @override
  Future<int> addBox(int productId, double remaining, {String? expiryMonth}) async {
    final id = _nextId++;
    _boxes.add(StockBox(id, productId, remaining, expiryMonth));
    _changed(JournalWrites.box);
    return id;
  }

  @override
  Future<List<StockBox>> boxesOf(int productId) async => [
    for (final b in _boxes)
      if (b.productId == productId) b,
  ];

  @override
  Future<void> updateBox(int boxId, {required double remaining, String? expiryMonth}) async {
    if (remaining < 0) throw ArgumentError.value(remaining, 'remaining');
    final idx = _boxes.indexWhere((b) => b.id == boxId);
    if (idx < 0) throw StateError('Không có hộp $boxId');
    final old = _boxes[idx];
    _boxes[idx] = StockBox(old.id, old.productId, remaining, expiryMonth);
    _changed(JournalWrites.box);
  }

  @override
  Future<DeletedBox?> deleteBox(int boxId) async {
    final box = _take<StockBox>(_boxes, (b) => b.id == boxId);
    if (box == null) return null;
    final links = <(int, BoxDeduction)>[];
    for (var i = 0; i < _doses.length; i++) {
      final d = _doses[i];
      final hits = [
        for (final x in d.deductions)
          if (x.boxId == boxId) x,
      ];
      if (hits.isEmpty) continue;
      links.addAll([for (final x in hits) (d.id, x)]);
      _doses[i] = _withDeductions(d, [
        for (final x in d.deductions)
          if (x.boxId != boxId) x,
      ]);
    }
    _changed(JournalWrites.deleteBox);
    return _MemoryDeletedBox(this, box, links);
  }

  @override
  Future<int> restoreBox(DeletedBox deleted) async {
    if (deleted is! _MemoryDeletedBox || !identical(deleted.owner, this)) {
      throw ArgumentError.value(deleted, 'deleted', 'Không phải bản xóa của kho này');
    }
    if (deleted.restored) throw StateError('Hộp này đã khôi phục');
    deleted.restored = true;
    // Bộ đếm mã chỉ tăng nên mã cũ còn trống; chèn đúng thứ tự mã như bản CSDL.
    final at = _boxes.indexWhere((b) => b.id > deleted.id);
    _boxes.insert(at < 0 ? _boxes.length : at, deleted.box);
    for (final (doseId, x) in deleted.links) {
      final i = _doses.indexWhere((d) => d.id == doseId);
      if (i >= 0) _doses[i] = _withDeductions(_doses[i], [..._doses[i].deductions, x]);
    }
    _changed(JournalWrites.deleteBox);
    return deleted.id;
  }

  static DoseEntry _withDeductions(DoseEntry d, List<BoxDeduction> deductions) => DoseEntry(
    id: d.id,
    at: d.at,
    day: d.day,
    productId: d.productId,
    name: d.name,
    kind: d.kind,
    servings: d.servings,
    packVersion: d.packVersion,
    lines: d.lines,
    deductions: List.unmodifiable(deductions),
  );

  /// Trừ kho theo [planStockDeduction] (quy tắc dùng chung); null khi cần hỏi về hộp hết hạn (không trừ gì).
  ({List<BoxDeduction> deductions, double shortfall})? _planDeduction(
    int productId,
    double servings,
    DateTime at,
    ExpiredBoxChoice expiredChoice,
  ) {
    final prod = _products.firstWhere(
      (p) => p.id == productId,
      orElse: () => throw StateError('Không có sản phẩm $productId'),
    );
    final plan = planStockDeduction(
      boxes: [
        for (final b in _boxes)
          if (b.productId == productId) b,
      ],
      need: doseUnits(servings, prod.unitsPerServing),
      at: at,
      choice: expiredChoice,
    );
    switch (plan) {
      case StockPlanNeedsChoice():
        return null;
      case StockPlanReady(:final deductions, :final shortfall):
        final next = applyStockDeductions(_boxes, deductions);
        _boxes
          ..clear()
          ..addAll(next);
        return (deductions: deductions, shortfall: shortfall);
    }
  }

  void _restoreDeductions(List<BoxDeduction> deductions) {
    for (final d in deductions) {
      final idx = _boxes.indexWhere((b) => b.id == d.boxId);
      if (idx >= 0) {
        final b = _boxes[idx];
        _boxes[idx] = StockBox(b.id, b.productId, roundUnits(b.remaining + d.amount), b.expiryMonth);
      }
    }
  }

  @override
  Future<int> addSchedule(
    int productId,
    int timeOfDay,
    double servings, {
    required String validFrom,
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
  }) async {
    final id = _nextId++;
    _schedules.add(
      Schedule(
        id,
        productId,
        timeOfDay,
        servings,
        validFrom,
        validTo,
        weekdays: weekdays,
        anytime: anytime,
        remind: remind,
      ),
    );
    _changed(JournalWrites.schedule);
    return id;
  }

  @override
  Future<ScheduleChange> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  }) async {
    final idx = _schedules.indexWhere((s) => s.id == id);
    if (idx < 0) throw StateError('Không có lịch $id');
    final old = _schedules[idx];
    final marked = _occurrences.any((o) => o.scheduleId == id && o.day == today);
    var from = marked ? nextDay(today) : today;
    if (from.compareTo(old.validFrom) < 0) from = old.validFrom;
    if (old.validTo != null && old.validTo!.compareTo(from) <= 0) throw StateError('Lịch $id đã đóng');
    _schedules[idx] = old.withValidTo(from);
    final newId = _nextId++;
    _schedules.add(
      Schedule(
        newId,
        old.productId,
        timeOfDay ?? old.timeOfDay,
        servings ?? old.servings,
        from,
        end == null ? old.validTo : end.validTo,
        weekdays: weekdays ?? old.weekdays,
        anytime: anytime ?? old.anytime,
        remind: remind ?? old.remind,
      ),
    );
    _changed(JournalWrites.schedule);
    return ScheduleChange(newId, from);
  }

  @override
  Future<String> endSchedule(int id, {required String today}) async {
    final idx = _schedules.indexWhere((s) => s.id == id);
    if (idx < 0) throw StateError('Không có lịch $id');
    final old = _schedules[idx];
    final closed = old.validTo;
    final marked = _occurrences.any((o) => o.scheduleId == id && o.day == today);
    var to = marked ? nextDay(today) : today;
    if (to.compareTo(old.validFrom) < 0) to = old.validFrom;
    // Lịch đã đóng sớm hơn thì giữ; đóng muộn hơn (lịch một lần) thì rút lại.
    if (closed != null && closed.compareTo(to) <= 0) {
      _changed(JournalWrites.schedule);
      return closed;
    }
    _schedules[idx] = old.withValidTo(to);
    _changed(JournalWrites.schedule);
    return to;
  }

  @override
  Future<List<Schedule>> schedulesFrom(String day) async =>
      [
        for (final s in _schedules)
          if (s.validTo == null || s.validTo!.compareTo(day) > 0) s,
      ]..sort((a, b) {
        final c = a.timeOfDay.compareTo(b.timeOfDay);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<List<Schedule>> schedulesOn(String day) async =>
      [
        for (final s in _schedules)
          if (s.runsOn(day)) s,
      ]..sort((a, b) {
        final c = a.timeOfDay.compareTo(b.timeOfDay);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<List<Occurrence>> occurrencesOn(String day) async => [
    for (final o in _occurrences)
      if (o.day == day) o,
  ];

  @override
  Future<void> skipOccurrence(OccurrenceRef o) async {
    final idx = _occurrences.indexWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day);
    if (idx >= 0 && _occurrences[idx].status == OccurrenceStatus.taken) {
      throw StateError('Lần này đã đánh dấu đã uống');
    }
    if (idx < 0) {
      _occurrences.add(Occurrence(o.scheduleId, o.day, OccurrenceStatus.skipped, null));
    }
    _changed(JournalWrites.occurrence);
  }

  @override
  Future<void> clearOccurrence(OccurrenceRef o) async {
    final idx = _occurrences.indexWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day);
    if (idx < 0) {
      _changed(JournalWrites.dose);
      return;
    }
    final doseId = _occurrences[idx].doseEntryId;
    if (doseId != null) {
      await deleteDose(doseId);
    } else {
      _occurrences.removeAt(idx);
      _changed(JournalWrites.dose);
    }
  }

  @override
  Future<void> relinkDoseOccurrence(int doseId, OccurrenceRef? newOccurrence) async {
    _occurrences.removeWhere((o) => o.doseEntryId == doseId);
    if (newOccurrence != null) {
      final idx = _occurrences.indexWhere(
        (x) => x.scheduleId == newOccurrence.scheduleId && x.day == newOccurrence.day,
      );
      if (idx >= 0 && _occurrences[idx].status == OccurrenceStatus.taken) {
        throw StateError('Lần này đã đánh dấu đã uống');
      }
      if (idx >= 0) {
        _occurrences[idx] = Occurrence(newOccurrence.scheduleId, newOccurrence.day, OccurrenceStatus.taken, doseId);
      } else {
        _occurrences.add(Occurrence(newOccurrence.scheduleId, newOccurrence.day, OccurrenceStatus.taken, doseId));
      }
    }
    _changed(JournalWrites.occurrence);
  }

  @override
  Future<DoseResult> recordDose(DoseInput d) async {
    checkLinesWritable(d.lines);
    if (d.servings <= 0) throw ArgumentError.value(d.servings, 'servings');
    if (d.occurrence != null) {
      final o = d.occurrence!;
      final existing = _occurrences.where((x) => x.scheduleId == o.scheduleId && x.day == o.day).firstOrNull;
      if (existing != null && existing.status == OccurrenceStatus.taken) {
        throw StateError('Lần này đã đánh dấu đã uống');
      }
    }
    var deductions = const <BoxDeduction>[];
    var shortfall = 0.0;
    if (d.productId != null && d.deductStock) {
      final res = _planDeduction(d.productId!, d.servings, d.at, d.expiredBoxes);
      if (res == null) {
        _changed(JournalWrites.dose);
        return const NeedsExpiredChoice();
      }
      deductions = res.deductions;
      shortfall = res.shortfall;
    }
    final id = _nextId++;
    _doses.add(
      DoseEntry(
        id: id,
        at: d.at,
        day: dayKey(d.at),
        productId: d.productId,
        name: d.name,
        kind: d.kind,
        servings: d.servings,
        packVersion: d.packVersion,
        lines: List.unmodifiable(d.lines),
        deductions: List.unmodifiable(deductions),
      ),
    );
    if (d.occurrence != null) {
      final o = d.occurrence!;
      final idx = _occurrences.indexWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day);
      final occ = Occurrence(o.scheduleId, o.day, OccurrenceStatus.taken, id);
      if (idx >= 0) {
        _occurrences[idx] = occ;
      } else {
        _occurrences.add(occ);
      }
    }
    _changed(JournalWrites.dose);
    return DoseRecorded(id, shortfall);
  }

  @override
  Future<DoseResult> updateDose(UpdateDoseInput input) async {
    checkLinesWritable(input.lines);
    if (input.servings <= 0) throw ArgumentError.value(input.servings, 'servings');
    final idx = _doses.indexWhere((d) => d.id == input.doseId);
    if (idx < 0) throw StateError('Không có lần uống ${input.doseId}');
    final old = _doses[idx];
    // Tạm hoàn kho trong bộ nhớ để kiểm tra; nếu NeedsExpiredChoice thì khôi phục nguyên trạng.
    _restoreDeductions(old.deductions);
    var newDeductions = const <BoxDeduction>[];
    var shortfall = 0.0;
    if (old.productId != null && old.deductions.isNotEmpty) {
      final res = _planDeduction(old.productId!, input.servings, input.at, input.expiredBoxes);
      if (res == null) {
        // Hoàn tác lại trạng thái kho cũ (trừ lại như cũ) vì chưa sửa.
        for (final d in old.deductions) {
          final bi = _boxes.indexWhere((b) => b.id == d.boxId);
          if (bi >= 0) {
            final b = _boxes[bi];
            _boxes[bi] = StockBox(b.id, b.productId, roundUnits(b.remaining - d.amount), b.expiryMonth);
          }
        }
        _changed(JournalWrites.updateDose);
        return const NeedsExpiredChoice();
      }
      newDeductions = res.deductions;
      shortfall = res.shortfall;
    } else if (old.productId != null) {
      final res = _planDeduction(old.productId!, input.servings, input.at, input.expiredBoxes);
      if (res == null) {
        _changed(JournalWrites.updateDose);
        return const NeedsExpiredChoice();
      }
      newDeductions = res.deductions;
      shortfall = res.shortfall;
    }
    _doses[idx] = DoseEntry(
      id: old.id,
      at: input.at,
      day: dayKey(input.at),
      productId: old.productId,
      name: input.name ?? old.name,
      kind: old.kind,
      servings: input.servings,
      packVersion: input.packVersion,
      lines: List.unmodifiable(newDeductions.isEmpty && old.productId != null ? input.lines : input.lines),
      deductions: List.unmodifiable(newDeductions),
    );
    _changed(JournalWrites.updateDose);
    return DoseRecorded(old.id, shortfall);
  }

  @override
  Future<void> moveDose(int id, DateTime at) async {
    final idx = _doses.indexWhere((d) => d.id == id);
    if (idx < 0) {
      _changed(JournalWrites.moveDose);
      return;
    }
    final old = _doses[idx];
    _doses[idx] = DoseEntry(
      id: old.id,
      at: at,
      day: dayKey(at),
      productId: old.productId,
      name: old.name,
      kind: old.kind,
      servings: old.servings,
      packVersion: old.packVersion,
      lines: old.lines,
      deductions: old.deductions,
    );
    _changed(JournalWrites.moveDose);
  }

  @override
  Future<void> deleteDose(int id) async {
    final idx = _doses.indexWhere((d) => d.id == id);
    if (idx >= 0) {
      _restoreDeductions(_doses[idx].deductions);
      _doses.removeAt(idx);
      _occurrences.removeWhere((o) => o.doseEntryId == id);
      _changed(JournalWrites.dose);
    }
  }

  @override
  Future<DoseSnapshot?> doseSnapshot(int id) async {
    final d = _doses.where((x) => x.id == id).firstOrNull;
    if (d == null) return null;
    final o = _occurrences.where((x) => x.doseEntryId == id).firstOrNull;
    return DoseSnapshot(d, o == null ? null : OccurrenceRef(o.scheduleId, o.day));
  }

  @override
  Future<void> restoreDose(DoseSnapshot snapshot) async {
    final e = snapshot.entry;
    final idx = _doses.indexWhere((x) => x.id == e.id);
    if (idx < 0) throw StateError('Không có lần uống ${e.id}');
    _restoreDeductions(_doses[idx].deductions);
    final next = applyStockDeductions(_boxes, e.deductions);
    _boxes
      ..clear()
      ..addAll(next);
    _doses[idx] = e;
    _occurrences.removeWhere((o) => o.doseEntryId == e.id);
    final o = snapshot.occurrence;
    if (o != null) {
      _occurrences
        ..removeWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day)
        ..add(Occurrence(o.scheduleId, o.day, OccurrenceStatus.taken, e.id));
    }
    _changed(JournalWrites.restoreDose);
  }

  @override
  Future<List<DoseEntry>> dosesOn(String day) async => [
    for (final d in _doses)
      if (d.day == day) d,
  ]..sort((a, b) => a.at.compareTo(b.at));

  @override
  Future<List<DoseEntry>> dosesBetween(String fromDay, String toDay) async =>
      [
        for (final d in _doses)
          if (d.day.compareTo(fromDay) >= 0 && d.day.compareTo(toDay) <= 0) d,
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.at.compareTo(b.at);
      });

  @override
  Future<int> addWorkout(DateTime startAt, WorkoutEntry w) async {
    final id = _nextId++;
    final d = dayKey(startAt);
    _workouts.add(
      WorkoutRecord(id, startAt, d, WorkoutEntry(activityCode: w.activityCode, minutes: w.minutes, day: d)),
    );
    _changed(JournalWrites.workout);
    return id;
  }

  @override
  Future<void> updateWorkout(int id, DateTime startAt, WorkoutEntry w) async {
    final idx = _workouts.indexWhere((x) => x.id == id);
    if (idx < 0) {
      _changed(JournalWrites.workout);
      return;
    }
    final d = dayKey(startAt);
    _workouts[idx] = WorkoutRecord(
      id,
      startAt,
      d,
      WorkoutEntry(activityCode: w.activityCode, minutes: w.minutes, day: d),
    );
    _changed(JournalWrites.workout);
  }

  @override
  Future<void> deleteWorkout(int id) async {
    _workouts.removeWhere((w) => w.id == id);
    _changed(JournalWrites.workout);
  }

  @override
  Future<List<WorkoutRecord>> workoutsOn(String day) async => [
    for (final w in _workouts)
      if (w.day == day) w,
  ]..sort((a, b) => a.startAt.compareTo(b.startAt));

  @override
  Future<List<WorkoutRecord>> workoutsBetween(String fromDay, String toDay) async =>
      [
        for (final w in _workouts)
          if (w.day.compareTo(fromDay) >= 0 && w.day.compareTo(toDay) <= 0) w,
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.startAt.compareTo(b.startAt);
      });

  @override
  Future<List<String>> recentActivityCodes({int limit = 5}) async {
    final newest = [..._workouts]
      ..sort((a, b) {
        final c = b.startAt.compareTo(a.startAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return {for (final w in newest) w.workout.activityCode}.take(limit).toList();
  }

  @override
  Future<void> close() async => _changes.close();

  @override
  Stream<String> readableJsonChunks() async* {
    yield jsonEncode(await exportReadableJson());
  }

  @override
  Future<Map<String, Object?>> exportReadableJson() async => {
    'app': 'WholeWell',
    'schemaVersion': currentSchemaVersion,
    'exportedAt': clock.now().toUtc().toIso8601String(),
    'consent': _consent == null
        ? null
        : {'contentVersion': _consent!.contentVersion, 'grantedAt': _consent!.grantedAt.toUtc().toIso8601String()},
    'profile': _profile == null
        ? null
        : {
            'ageYears': _ageYears,
            'caution': _caution,
            'sex': _profile!.sex.name,
            'heightCm': _profile!.heightCm,
            'weightKg': _profile!.weightKg,
            'activityLevel': _profile!.activityLevel.name,
          },
    'settings': {
      'hideCalories': _hide,
      'wake': _dayTimesSettings.wake,
      'breakfast': _dayTimesSettings.breakfast,
      'lunch': _dayTimesSettings.lunch,
      'dinner': _dayTimesSettings.dinner,
      'sleep': _dayTimesSettings.sleep,
      'dayTimesConfirmed': _dayTimesSettings.dayTimesConfirmed,
      'showTipCard': _dayTimesSettings.showTipCard,
      'hasBreakfast': _dayTimesSettings.hasBreakfast,
      'hasLunch': _dayTimesSettings.hasLunch,
      'hasDinner': _dayTimesSettings.hasDinner,
      'reminderShowDetails': _dayTimesSettings.reminderShowDetails,
    },
    'foodsCount': _foods.length,
    'dosesCount': _doses.length,
    'watersCount': _waters.length,
    'workoutsCount': _workouts.length,
    'productsCount': _products.length,
    'schedulesCount': _schedules.length,
  };
}

/// Mục đã xóa của bản bộ nhớ: giữ nguyên bản ghi và lần theo lịch đã gắn.
/// Hộp đã xóa của bản bộ nhớ: hộp và dòng trừ kho của từng lần uống.
final class _MemoryDeletedBox implements DeletedBox {
  _MemoryDeletedBox(this.owner, this.box, this.links);

  final InMemoryJournalRepository owner;
  final StockBox box;
  final List<(int, BoxDeduction)> links;
  bool restored = false;

  @override
  int get id => box.id;
}

final class _MemoryDeletedEntry implements DeletedEntry {
  _MemoryDeletedEntry(this.owner, this.kind, this.id, this.entry, this.occurrence);

  final InMemoryJournalRepository owner;

  @override
  final JournalEntryKind kind;

  @override
  final int id;

  /// `FoodEntry`, `DoseEntry`, `WaterRecord` hoặc `WorkoutRecord`.
  final Object entry;
  final Occurrence? occurrence;
  bool restored = false;
}
