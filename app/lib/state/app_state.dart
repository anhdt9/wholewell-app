import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../data/repositories/session_repository.dart';
import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/onboarding_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/custom_food_repository.dart';
import '../data/repositories/backup_repository.dart';
import '../data/repositories/dsld_repository.dart';
import '../data/repositories/food_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/services/barcode_service.dart';
import '../data/services/drive_service.dart';
import '../data/services/dsld_library_service.dart';
import '../data/services/journal_db_service.dart';
import '../data/services/session_lifecycle.dart';
import '../platform/backup_provider.dart';
import '../platform/label_scanner.dart';
import '../platform/notification_scheduler.dart';
import '../platform/perf_probe.dart';
import 'db_session_controller.dart';
import 'diary_controller.dart';

export '../platform/backup_provider.dart';
export '../platform/label_scanner.dart';
export '../platform/notification_scheduler.dart';
export 'db_session_controller.dart' show DataStatus, DbSessionController, SessionStage, khungTamConsentVersion;
export 'diary_controller.dart'
    show DayJournalData, DiaryController, DoseLogged, DoseLogOutcome, DoseNeedsExpiredChoice, FoodLogFeedback;
export '../domain/label_food_builder.dart';
export '../domain/label_unit_text.dart';
export '../domain/supplement_ingredient_helper.dart';
export '../domain/supplement_label_parser.dart';

/// Điều phối chung kết hợp [DbSessionController] và [DiaryController]; hiện thực [SessionLifecycle] cho repository và
/// `AppCoordinator` tới PR 6.9c. Hàm tiện ích còn lại (đồng ý lần đầu, tạo bản sao lưu nhanh…) chỉ để test dựng trạng thái.
class AppState extends ChangeNotifier implements SessionLifecycle {
  final ReferencePack pack;
  final DbSessionController session;
  final DiaryController diary;
  final OcrEngine ocrEngine;
  final BarcodeService barcodeService;
  final NotificationScheduler notificationScheduler;
  final BackupFileProvider backupFileProvider;
  final GoogleAuth googleAuth;
  final BackupProvider driveBackupProvider;
  final DrivePendingDeleteStore drivePendingDeleteStore;
  final Future<FoodLibraryRepository> Function()? _openFoodLibrary;
  final Future<DsldLibraryRepository> Function()? _openDsldLibrary;

  /// Thư viện nhãn DSLD đã mở (PR 6.9b).
  final DsldLibraryService dsld;

  /// Tài khoản Google Drive và cờ chờ xóa (PR 6.9b).
  late final DriveService drive = DriveService(
    auth: googleAuth,
    backups: driveBackupProvider,
    pending: drivePendingDeleteStore,
  );

  /// Tăng sau mỗi lần nhật ký nạp xong (mở app, đồng ý lần đầu, nâng cấp, khôi phục); `AppCoordinator` nghe để
  /// đồng bộ nhắc giờ và lấy thao tác thông báo đang chờ.
  @override
  final ValueNotifier<int> journalLoads = ValueNotifier<int>(0);

  AppState({
    required this.pack,
    required DbOpener opener,
    Future<FoodLibraryRepository> Function()? openFoodLibrary,
    FoodLibraryRepository? foodLibrary,
    Future<DsldLibraryRepository> Function()? openDsldLibrary,
    DsldLibraryRepository? dsldLibrary,
    OcrEngine? ocrEngine,
    BarcodeService? barcodeService,
    NotificationScheduler? notificationScheduler,
    BackupFileProvider? backupFileProvider,
    GoogleAuth? googleAuth,
    BackupProvider? driveBackupProvider,
    DrivePendingDeleteStore? drivePendingDeleteStore,
  }) : _openFoodLibrary = openFoodLibrary,
       _openDsldLibrary = openDsldLibrary,
       dsld = DsldLibraryService(library: dsldLibrary),
       ocrEngine = ocrEngine ?? MlKitOcrEngine(),
       barcodeService = barcodeService ?? const MobileScannerBarcodeService(),
       notificationScheduler = notificationScheduler ?? FakeNotificationScheduler(),
       backupFileProvider = backupFileProvider ?? const AndroidBackupFileProvider(),
       googleAuth = googleAuth ?? FakeGoogleAuth(),
       driveBackupProvider = driveBackupProvider ?? FakeBackupProvider(),
       drivePendingDeleteStore = drivePendingDeleteStore ?? InMemoryDrivePendingDeleteStore(),
       session = _session(DriftJournalDbService(opener)),
       diary = DiaryController(pack: pack, foodLibrary: foodLibrary) {
    diary.connectJournalDb(session.journalDb);
    session.addListener(notifyListeners);
    diary.addListener(notifyListeners);
  }

  /// Dùng một nhật ký có sẵn (test giao diện với bản bộ nhớ).
  AppState.withRepository({
    required this.pack,
    required JournalRepository repo,
    FoodLibraryRepository? foodLibrary,
    DsldLibraryRepository? dsldLibrary,
    OcrEngine? ocrEngine,
    BarcodeService? barcodeService,
    NotificationScheduler? notificationScheduler,
    BackupFileProvider? backupFileProvider,
    GoogleAuth? googleAuth,
    BackupProvider? driveBackupProvider,
    DrivePendingDeleteStore? drivePendingDeleteStore,
  }) : _openFoodLibrary = null,
       _openDsldLibrary = null,
       dsld = DsldLibraryService(library: dsldLibrary),
       ocrEngine = ocrEngine ?? FakeOcrEngine(),
       barcodeService = barcodeService ?? FakeBarcodeService(),
       notificationScheduler = notificationScheduler ?? FakeNotificationScheduler(),
       backupFileProvider = backupFileProvider ?? FakeBackupFileProvider(),
       googleAuth = googleAuth ?? FakeGoogleAuth(),
       driveBackupProvider = driveBackupProvider ?? FakeBackupProvider(),
       drivePendingDeleteStore = drivePendingDeleteStore ?? InMemoryDrivePendingDeleteStore(),
       session = _session(MemoryJournalDbService(repo), DataStatus.ready),
       diary = DiaryController(pack: pack, repo: repo, foodLibrary: foodLibrary) {
    diary.connectJournalDb(session.journalDb);
    session.addListener(notifyListeners);
    diary.addListener(notifyListeners);
  }

  /// Nền tảng chưa có kho khóa: không mở, không ghi gì.
  AppState.unsupportedPlatform({required this.pack})
    : _openFoodLibrary = null,
      _openDsldLibrary = null,
      dsld = DsldLibraryService(),
      ocrEngine = FakeOcrEngine(),
      barcodeService = FakeBarcodeService(),
      notificationScheduler = FakeNotificationScheduler(),
      backupFileProvider = FakeBackupFileProvider(),
      googleAuth = FakeGoogleAuth(),
      driveBackupProvider = FakeBackupProvider(),
      drivePendingDeleteStore = InMemoryDrivePendingDeleteStore(),
      session = _session(MemoryJournalDbService(), DataStatus.unsupportedPlatform),
      diary = DiaryController(pack: pack) {
    diary.connectJournalDb(session.journalDb);
    session.addListener(notifyListeners);
    diary.addListener(notifyListeners);
  }

  static DbSessionController _session(JournalDbService db, [DataStatus? initialStatus]) => DbSessionController(
    journalDb: db,
    sessionRepository: JournalSessionRepository(db, initialStatus: initialStatus),
  );

  /// Kết nối CSDL và phiên (lắp vào `MultiProvider` ở `config/dependencies.dart`).
  JournalDbService get journalDb => session.journalDb;
  SessionRepository get sessionRepository => session.sessionRepository;
  ViewedDayRepository get viewedDay => diary.viewedDay;

  /// Repository có cache (PR 5a-3b); ViewModel dùng từ GĐ6.
  late final JournalDayRepository journalDayRepository = CachedJournalDayRepository(journalDb);
  late final ScheduleRepository scheduleRepository = CachedScheduleRepository(journalDb);
  late final SupplementRepository supplementRepository = CachedSupplementRepository(journalDb);
  late final CustomFoodRepository customFoodRepository = CachedCustomFoodRepository(journalDb);
  late final SettingsRepository settingsRepository = CachedSettingsRepository(journalDb);

  /// Sao lưu tệp và Drive (PR 6.9b).
  late final BackupRepository backupRepository = JournalBackupRepository(
    db: journalDb,
    files: backupFileProvider,
    drive: drive,
    lifecycle: this,
  );

  /// Đồng ý lần đầu, nâng cấp, hồ sơ cơ thể lúc onboarding, xóa dữ liệu (PR 6.9b).
  late final OnboardingRepository onboardingRepository = JournalOnboardingRepository(
    db: journalDb,
    drive: drive,
    lifecycle: this,
    minProfileAge: pack.minProfileAge,
  );

  /// Món ăn (PR 6.9a).
  late final FoodRepository foodRepository = JournalFoodRepository(
    db: journalDb,
    library: diary.foodLibraryService,
    pack: pack,
  );

  /// Ghi lần uống bổ sung (PR 6.9a).
  late final SupplementDoseRepository supplementDoseRepository = JournalSupplementDoseRepository(
    db: journalDb,
    pack: pack,
  );

  /// Thư viện nhãn DSLD (PR 6.9b).
  late final DsldRepository dsldRepository = LibraryDsldRepository(dsld);

  DataStatus get status => session.status;
  SessionStage get stage => session.stage;
  Profile? get profile => diary.profile;
  bool get hideCalories => diary.hideCalories;
  bool get caution => diary.caution;
  double get lastWaterMl => diary.lastWaterMl;
  int? get ageBumpedNotice => diary.ageBumpedNotice;
  DayTimesSettings get dayTimesSettings => diary.dayTimesSettings;
  bool get notificationsEnabled => diary.notificationsEnabled;
  DateTime get day => diary.day;
  bool get saveFailed => diary.saveFailed;
  bool get readFailed => diary.readFailed;
  bool get foodLibraryBroken => diary.foodLibraryBroken;
  FoodLibraryRepository? get foodLibrary => diary.foodLibrary;
  DsldLibraryRepository? get dsldLibrary => dsld.library;

  List<IntakeItem> get todayItems => diary.todayItems;
  List<WorkoutEntry> get todayWorkouts => diary.todayWorkoutEntries;
  List<WaterRecord> get todayWaters => diary.todayWaters;

  void clearSaveFailed() => diary.clearSaveFailed();
  void clearReadFailed() => diary.clearReadFailed();

  @override
  Future<void> start() async {
    await PerfProbe.step('session_start', () async {
      await session.start(
        onReady: () async {
          PerfProbe.mark('db_open');
          diary.attachRepository(session.repo);
          if (session.stage == SessionStage.ready) {
            await diary.checkAgeBumpOnReady();
          }
          await _prepareLibrariesAndReload();
          if (session.stage == SessionStage.ready) PerfProbe.markTodayReadyAfterNextFrame();
        },
      );
    });
    await drive.checkState();
  }

  /// Đồng ý lần đầu (test dựng trạng thái).
  Future<bool> completeFirstConsent({required int ageYears, required bool caution}) =>
      createForConsent(ConsentInput(contentVersion: mvpConsentVersion, ageYears: ageYears, caution: caution));

  /// Chỉ tạo khóa và CSDL sau khi người dùng đồng ý.
  @override
  Future<bool> createForConsent(ConsentInput input) async {
    try {
      final created = await session.ensureCreatedForConsent(input, onAlreadyExists: start);
      if (!created) return false;
      diary.attachRepository(session.repo);
      await _prepareLibrariesAndReload();
      return true;
    } on StorageFullException {
      return false;
    } on JournalStorageException {
      return false;
    }
  }

  /// Hoàn tất nâng cấp từ `khung-tam-0`.
  @override
  Future<bool> upgradeConsent({required int ageYears, required bool caution}) async {
    try {
      final ok = await session.upgradeHealthConsent(ageYears: ageYears, caution: caution);
      if (!ok) return false;
      if (session.stage == SessionStage.ready) {
        await diary.checkAgeBumpOnReady();
      }
      await _prepareLibrariesAndReload();
      return true;
    } on StorageFullException {
      return false;
    } on JournalStorageException {
      return false;
    }
  }

  /// Lưu hồ sơ cơ thể lúc onboarding (test dựng trạng thái).
  Future<bool> saveOnboardingBodyProfile(Profile p) async =>
      (await onboardingRepository.saveBodyProfile(p)) is Ok<void>;

  @override
  Future<void> completeOnboarding() async {
    session.setStage(SessionStage.ready);
    await diary.checkAgeBumpOnReady();
  }

  @override
  Future<void> checkAgeBump() => diary.checkAgeBumpOnReady();

  /// Màn Hôm nay chỉ chờ dữ liệu nhật ký; thư viện món và DSLD mở song song ở isolate nền (chủ dự án duyệt
  /// 29/11/2026). Việc cần thư viện món chờ nó mở xong (`DiaryController.foodLibraryOpening`).
  Future<void> _prepareLibrariesAndReload() async {
    final food = PerfProbe.step('food_library', _ensureFoodLibrary);
    diary.foodLibraryOpening(food);
    try {
      await PerfProbe.step('diary_reload', diary.reload);
      journalLoads.value++;
    } finally {
      final open = _openDsldLibrary;
      if (open != null) unawaited(PerfProbe.step('dsld_library', () => dsld.ensureOpen(open)));
    }
  }

  Future<void> _ensureFoodLibrary() async {
    if (diary.foodLibrary != null || diary.foodLibraryBroken || _openFoodLibrary == null) return;
    try {
      final lib = await _openFoodLibrary();
      diary.setFoodLibrary(repository: lib, broken: false);
    } on FoodLibraryIntegrityException {
      diary.setFoodLibrary(repository: null, broken: true);
    } on Object {
      diary.setFoodLibrary(repository: null, broken: true);
    }
  }

  @override
  Future<void> clear() => startOver();

  Future<void> startOver() async {
    await notificationScheduler.syncSchedules(const []);
    await session.startOver(
      onCleared: () {
        diary.attachRepository(null);
        diary.clear();
      },
    );
  }

  /// Xóa toàn bộ dữ liệu trên máy (luôn xóa ngay), tùy chọn xóa cả bản trên Google Drive nếu đã bật.
  /// Trả `false` nếu bản trên Drive chưa xóa được và đã lưu cờ chờ xóa để thử lại sau.
  Future<bool> withdrawConsentAndReset({bool deleteDriveBackup = false}) async {
    final remoteCleared = !deleteDriveBackup || await drive.deleteAllRemote();
    await startOver();
    return remoteCleared;
  }

  Future<void> reload() => diary.reload();

  /// Lưu hồ sơ tương thích các test cũ dùng [InMemoryJournalRepository].
  Future<void> saveProfile(Profile p) async {
    if (session.repo == null) return;
    diary.attachRepository(session.repo);
    await _ensureFoodLibrary();
    await diary.saveProfileAndDone(p);
    session.setStage(SessionStage.ready);
  }

  Future<bool> saveProfileFromSettings(Profile p, {required bool caution}) =>
      diary.saveProfileFromSettings(p, caution: caution);

  Future<void> setHideCalories(bool v) => diary.setHideCalories(v);
  Future<void> setDay(DateTime d) => diary.setDay(d);
  Future<void> resetToToday({DateTime? now}) => setDay(now ?? clock.now());
  Future<void> addItem(IntakeItem it) => diary.addItem(it);
  Future<void> recordDose(String name, List<IntakeLine> lines) => diary.recordDose(name, lines);
  Future<void> removeItem(int index) => diary.removeItemByIndex(index);
  Future<void> addWorkout(WorkoutEntry w) => diary.addWorkout(w);
  Future<void> removeWorkout(int index) => diary.removeWorkoutByIndex(index);

  DailyReport? report() => diary.report();
  PeriodReport? periodReport7Days() => diary.periodReport7Days();
  ActivityLevel suggestedLevel() => diary.suggestedLevel();

  /// Xin quyền rồi lưu đồng ý; `AppCoordinator` thấy đồng ý mới thì đặt lịch nhắc.
  Future<bool> enableNotifications({required String consentVersion}) async {
    final granted = await notificationScheduler.requestPermission();
    await diary.grantNotificationConsent(consentVersion);
    return granted;
  }

  bool get canBackupToFile => session.hasOpener && session.repo is DriftJournalRepository;
  bool get canRestoreFromFile => session.hasOpener;
  DateTime? get lastFileBackupAt => diary.lastFileBackupAt;
  HealthConsentStatus? get healthConsent => diary.healthConsent;
  HealthConsentStatus? get driveConsent => diary.driveConsent;
  bool get driveEnabled => diary.driveConsent != null;
  DateTime? get lastDriveBackupAt => diary.lastDriveBackupAt;
  GoogleAuthAccount? get driveAccount => drive.account;
  bool get drivePendingDeleteActive => drive.pendingDelete;
  bool get drivePendingDeleteNeedsReauth => drive.needsReauth;

  @override
  Future<RestoreOutcome> restore(Uint8List bytes, String secret) => session.restoreFromBackup(
    backupBytes: bytes,
    secret: secret,
    onRestored: () async {
      diary.attachRepository(session.repo);
      if (session.stage == SessionStage.ready) {
        await diary.checkAgeBumpOnReady();
      }
      await _prepareLibrariesAndReload();
    },
  );

  /// Sao lưu với tham số Argon2id nhẹ (test).
  JournalBackupRepository _fastBackup(int memoryKiB, int iterations, int parallelism) => JournalBackupRepository(
    db: journalDb,
    files: backupFileProvider,
    drive: drive,
    lifecycle: this,
    memoryKiB: memoryKiB,
    iterations: iterations,
    parallelism: parallelism,
  );

  /// Tạo tệp sao lưu (test dựng trạng thái); lỗi thì ném lại.
  Future<String?> createEncryptedBackupFile({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  }) async => _unwrap(await _fastBackup(memoryKiB, iterations, parallelism).createFileBackup(secret));

  /// Sao lưu lên Drive (test dựng trạng thái); lỗi thì ném lại.
  Future<void> createDriveBackup({
    required String secret,
    int memoryKiB = BackupCodec.defaultMemoryKiB,
    int iterations = BackupCodec.defaultIterations,
    int parallelism = BackupCodec.defaultParallelism,
  }) async => _unwrap(await _fastBackup(memoryKiB, iterations, parallelism).createDriveBackup(secret));

  /// Khôi phục từ Drive (test); lỗi thì ném lại.
  Future<RestoreResult> restoreFromGoogleDrive({required String backupId, required String secret}) async =>
      _unwrap(await backupRepository.restoreFromDrive(backupId, secret));

  static T _unwrap<T>(Result<T> r) => switch (r) {
    Ok(:final value) => value,
    Err(:final error) => throw error,
  };

  @override
  void dispose() {
    dsld.dispose();
    drive.dispose();
    unawaited(notificationScheduler.dispose());
    session.removeListener(notifyListeners);
    diary.removeListener(notifyListeners);
    session.dispose();
    sessionRepository.dispose();
    unawaited(journalDayRepository.dispose());
    unawaited(scheduleRepository.dispose());
    unawaited(supplementRepository.dispose());
    unawaited(customFoodRepository.dispose());
    unawaited(settingsRepository.dispose());
    unawaited(journalDb.dispose());
    diary.dispose();
    journalLoads.dispose();
    super.dispose();
  }
}
