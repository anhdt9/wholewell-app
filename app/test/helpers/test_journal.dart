/// Hàm dựng và đọc dữ liệu cho test, ghi thẳng vào nhật ký của `AppBootstrap` (PR 6.9c, thay hàm tiện ích của
/// `AppState` và `DiaryController` cũ).
///
/// Repository có cache tự đọc lại qua `JournalDbService.changes`; màn đang mở thấy số mới sau một lượt `pump`.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/data/repositories/session_repository.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/domain/use_cases/daily_report_use_case.dart';

extension TestJournal on AppBootstrap {
  /// Nhật ký đang mở (hỏng ngay nếu chưa có).
  JournalRepository get journal => journalDb.journal!;

  DataStatus get status => sessionRepository.status;
  SessionStage get stage => sessionRepository.stage;

  // ---- Ngày đang xem ----

  DateTime get day => viewedDay.day;
  bool get isViewingToday => dayKey(viewedDay.day) == dayKey(clock.now());
  Future<void> setDay(DateTime d) async => viewedDay.setDay(d);

  /// Giờ hiện tại đặt vào ngày đang xem.
  DateTime atNow() {
    final n = clock.now();
    return DateTime(day.year, day.month, day.day, n.hour, n.minute, n.second);
  }

  // ---- Phiên và onboarding ----

  Future<bool> completeFirstConsent({required int ageYears, required bool caution}) =>
      createForConsent(ConsentInput(contentVersion: mvpConsentVersion, ageYears: ageYears, caution: caution));

  Future<bool> saveOnboardingBodyProfile(Profile p) async =>
      (await onboardingRepository.saveBodyProfile(p)) is Ok<void>;

  /// Hồ sơ đã xong onboarding, phiên sang màn chính.
  Future<void> saveProfile(Profile p) async {
    await journal.saveProfile(p);
    await journal.saveOnboardingStep(OnboardingStep.done);
    sessionRepository.setStage(SessionStage.ready);
  }

  Future<void> saveProfileFromSettings(Profile p, {required bool caution}) async {
    await journal.saveProfileWithCaution(p, caution: caution);
    await journal.clearAgeBumpedNotice();
  }

  Future<void> setHideCalories(bool v) => journal.saveHideCalories(v);

  /// Xóa toàn bộ dữ liệu trên máy (không đụng Drive).
  Future<void> startOver() => clear();

  Future<bool> withdrawConsentAndReset({bool deleteDriveBackup = false}) async =>
      switch (await onboardingRepository.withdrawConsentAndReset(deleteDriveBackup: deleteDriveBackup)) {
        Ok(:final value) => value,
        Err(:final error) => throw error,
      };

  // ---- Ghi nhật ký ----

  /// Ghi một mục kiểu khung tạm cũ: bổ sung thành lần uống một lần, còn lại thành món (giờ: [IntakeItem.at] hoặc
  /// giờ hiện tại của ngày đang xem).
  Future<void> addItem(IntakeItem it) async {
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
      await journal.recordDose(
        DoseInput(at: at, name: it.label, kind: DoseKind.oneOff, servings: 1, packVersion: pack.version, lines: lines),
      );
      return;
    }
    await journal.addFood(
      FoodEntryInput(
        at: at,
        meal: switch (it.meal) {
          MealSlot.breakfast => Meal.breakfast,
          MealSlot.lunch => Meal.lunch,
          MealSlot.dinner => Meal.dinner,
          MealSlot.snack || null => Meal.snack,
        },
        name: it.label,
        portionUnit: 'phần',
        portionQty: 1,
        addedSugarKnown: it.addedSugarKnown,
        packVersion: pack.version,
        lines: lines,
      ),
    );
  }

  Future<void> recordDose(String name, List<IntakeLine> lines) => journal.recordDose(
    DoseInput(at: atNow(), name: name, kind: DoseKind.oneOff, servings: 1, packVersion: pack.version, lines: lines),
  );

  /// Xóa mục thứ [index] của ngày đang xem (theo thứ tự [todayItems]).
  Future<void> removeItem(int index) async {
    final data = await dayData();
    var i = index;
    for (final f in data.foods) {
      final n = intakeItemsOfFood(f).length;
      if (i < n) return journal.deleteFood(f.id);
      i -= n;
    }
    for (final d in data.doses) {
      final n = intakeItemsOfDose(d).length;
      if (i < n) return journal.deleteDose(d.id);
      i -= n;
    }
  }

  Future<void> addWorkout(WorkoutEntry w) async => journal.addWorkout(atNow(), w);

  Future<void> removeWorkout(int index) async {
    final ws = (await dayData()).workouts;
    if (index >= 0 && index < ws.length) await journal.deleteWorkout(ws[index].id);
  }

  Future<int> addWater(DateTime at, double ml) => journal.addWater(at, ml);

  // ---- Sản phẩm, lịch, cài đặt ----

  Future<int> createProductWithIngredientsAndBox({
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
    required List<IngredientDraft> ingredients,
    double? initialBoxRemaining,
    String? initialBoxExpiryMonth,
  }) async {
    final pid = await journal.addProduct(name, countUnit, unitsPerServing, barcode: barcode);
    await journal.saveProductIngredients(pid, ingredients);
    if (initialBoxRemaining != null && initialBoxRemaining >= 0) {
      await journal.addBox(pid, initialBoxRemaining, expiryMonth: initialBoxExpiryMonth);
    }
    return pid;
  }

  Future<int> addSchedule(int productId, int timeOfDay, double servings, {required String validFrom}) =>
      journal.addSchedule(productId, timeOfDay, servings, validFrom: validFrom);

  Future<void> saveDayTimesSettings(DayTimesSettings s) => journal.saveDayTimesSettings(s);

  Future<void> grantNotificationConsent(String contentVersion) => journal.grantNotificationConsent(contentVersion);

  /// Xin quyền rồi lưu đồng ý nhắc giờ (như màn Nhắc giờ).
  Future<bool> enableNotifications({required String consentVersion}) async {
    final granted = await notificationScheduler.requestPermission();
    await journal.grantNotificationConsent(consentVersion);
    return granted;
  }

  Future<void> hideTipCardForToday() => journal.setUiState(UiStateKeys.hiddenTipDay, dayKey(day));

  Future<void> dismissScheduleNotices(String signature) =>
      journal.setUiState(UiStateKeys.dismissedScheduleNoticeSig, signature);

  // ---- Sao lưu (Argon2id nhẹ cho test) ----

  /// Tạo tệp sao lưu; lỗi thì ném lại.
  Future<String?> createEncryptedBackupFile({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  }) => _unwrap(
    backupRepositoryWith(
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
    ).createFileBackup(secret),
  );

  /// Sao lưu lên Drive; lỗi thì ném lại.
  Future<void> createDriveBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  }) => _unwrap(
    backupRepositoryWith(
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
    ).createDriveBackup(secret),
  );

  /// Khôi phục từ Drive; lỗi thì ném lại.
  Future<RestoreResult> restoreFromGoogleDrive({required String backupId, required String secret}) =>
      _unwrap(backupRepository.restoreFromDrive(backupId, secret));

  bool get drivePendingDeleteActive => drive.pendingDelete;
  bool get drivePendingDeleteNeedsReauth => drive.needsReauth;
  GoogleAuthAccount? get driveAccount => drive.account;

  // ---- Thư viện món ----

  FoodLibraryRepository? get foodLibrary => foodLibraryService.library;

  void setFoodLibrary({FoodLibraryRepository? repository, bool broken = false}) =>
      foodLibraryService.attach(repository, broken: broken);

  // ---- Đọc nhật ký của ngày đang xem ----

  Future<DayJournalData> dayData() => loadDayJournalData(journal, day);
  Future<List<IntakeItem>> todayItems() async {
    final d = await dayData();
    return intakeItemsFor(d.foods, d.doses);
  }

  Future<List<FoodEntry>> todayFoods() async => (await dayData()).foods;
  Future<List<WorkoutEntry>> todayWorkouts() async => [for (final w in (await dayData()).workouts) w.workout];
  Future<List<WaterRecord>> todayWaters() async => (await dayData()).waters;
  Future<double> todayWaterTotalMl() async => (await todayWaters()).fold<double>(0, (s, w) => s + w.ml);

  Future<DailyReport?> report() async {
    final p = await journal.loadProfile();
    return p == null ? null : DailyReportUseCase(pack).daily(p, await dayData());
  }

  Future<PeriodReport?> periodReport7Days() async {
    final p = await journal.loadProfile();
    return p == null ? null : DailyReportUseCase(pack).period7(p, await dayData());
  }

  Future<ActivityLevel> suggestedLevel() async => suggestActivityLevel(pack, (await dayData()).workouts7);

  // ---- Đọc cài đặt ----

  Future<Profile?> profile() => journal.loadProfile();
  Future<bool> hideCalories() async => (await journal.loadHideCalories()) ?? false;
  Future<bool> caution() async => (await journal.loadConsentProfile())?.caution ?? false;
  Future<DayTimesSettings> dayTimesSettings() => journal.loadDayTimesSettings();
  Future<bool> driveEnabled() async => (await journal.latestDriveConsent()) != null;
  Future<DateTime?> lastFileBackupAt() => _uiTime(UiStateKeys.lastFileBackupAt);
  Future<DateTime?> lastDriveBackupAt() => _uiTime(UiStateKeys.lastDriveBackupAt);
  Future<List<ProductSummary>> allProducts() => journal.listProducts();
  Future<List<Schedule>> todaySchedules() => journal.schedulesOn(dayKey(day));
  Future<List<Schedule>> actualTodaySchedules() => journal.schedulesOn(dayKey(clock.now()));

  Future<DateTime?> _uiTime(String key) async {
    final ms = int.tryParse(await journal.getUiState(key) ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }
}

Future<T> _unwrap<T>(Future<Result<T>> r) async => switch (await r) {
  Ok(:final value) => value,
  Err(:final error) => throw error,
};
