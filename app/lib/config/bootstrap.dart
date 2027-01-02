/// Gốc lắp ghép duy nhất của app (PR 6.9c, refactor-plan 3.2): tạo và hủy mọi service và repository, hiện thực
/// [SessionLifecycle] (mở, tạo, nâng cấp, khôi phục, xóa phiên dữ liệu). `main` gọi [bootstrap]; `AppDependencies`
/// gắn phần phụ thuộc vào cây widget; test dựng bằng [AppBootstrap.withJournal] qua `test/helpers/pump_app.dart`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:path_provider/path_provider.dart';

import '../data/repositories/activity_repository.dart';
import '../data/repositories/backup_repository.dart';
import '../data/repositories/dsld_repository.dart';
import '../data/repositories/household_repository.dart';
import '../data/repositories/error_log_repository.dart';
import '../data/repositories/food_repository.dart';
import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/onboarding_repository.dart';
import '../data/repositories/report_export_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/water_schedule_repository.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/repositories/workout_plan_repository.dart';
import '../data/services/app_info_service.dart';
import '../data/services/home_widget_service.dart';
import '../data/services/speech_input_service.dart';
import '../data/services/speech_output_service.dart';
import '../data/services/text_scale_service.dart';
import '../data/services/backup_file_service.dart';
import '../data/services/barcode_service.dart';
import '../data/services/screen_privacy_service.dart';
import '../data/services/web_link_service.dart';
import '../data/services/drive/drive_backup_files.dart';
import '../data/services/drive/drive_pending_delete_store.dart';
import '../data/services/drive/google_auth.dart';
import '../data/services/drive/google_drive.dart';
import '../data/services/drive_service.dart';
import '../data/services/dsld_library_service.dart';
import '../data/services/error_log.dart';
import '../data/services/food_library_service.dart';
import '../data/services/journal_db_service.dart';
import '../data/services/library_isolates.dart';
import '../data/services/notification_service.dart';
import '../data/services/ocr_service.dart';
import '../data/services/session_lifecycle.dart';
import '../domain/models/food_data_coverage.dart';
import '../domain/text_scale.dart';
import '../platform/android_db_key_store.dart';
import '../platform/bundled_db_asset_store.dart';
import '../platform/perf_probe.dart';
import 'reminder_log_worker.dart';

/// Đọc gói dữ liệu, chọn phần nền tảng (Android: kho khóa, thư viện ở isolate nền, Google Drive) rồi lắp app.
Future<AppBootstrap> bootstrap() async {
  final pack = await _loadPack();
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    // iOS (Keychain, Application Support) làm khi có bản iOS.
    return AppBootstrap.unsupportedPlatform(pack: pack);
  }
  final foodManifest = await _manifest('assets/food_library_manifest.json');
  final dsldManifest = await _manifest('assets/dsld_library_manifest.json');
  // Android: filesDir (không vào sao lưu tự động, xem AndroidManifest).
  final dir = await getApplicationSupportDirectory();
  const serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '387812227388-frfaonnafq9mrct4pcr12pau2vpbpli5.apps.googleusercontent.com',
  );
  final googleAuth = GoogleSignInAuth(serverClientId: serverClientId.isEmpty ? null : serverClientId);
  return AppBootstrap(
    pack: pack,
    foodDataCoverage: FoodDataCoverage.fromManifest(foodManifest),
    journalDb: _encryptedJournal(dir),
    openFoodLibrary: () => IsolateFoodLibraryRepository.open(
      store: BundledDbAssetStore.foodLibrary(supportDir: dir),
      libraryVersion: foodManifest['libraryVersion'] as String,
      expectedSha256: foodManifest['sha256'] as String,
    ),
    openDsldLibrary: () => IsolateDsldLibraryRepository.open(
      store: BundledDbAssetStore.dsldLibrary(supportDir: dir),
      libraryVersion: dsldManifest['libraryVersion'] as String,
      expectedSha256: dsldManifest['dbSha256'] as String,
    ),
    ocr: MlKitOcrService(),
    barcodeService: MobileScannerBarcodeService(),
    webLinks: const PlatformBridgeWebLinkService(),
    screenPrivacy: const PlatformBridgeScreenPrivacyService(),
    errorLog: FileErrorLog.inSupportDir(dir),
    appInfo: PigeonAppInfoService(),
    homeWidget: PigeonHomeWidgetService(),
    speech: PigeonSpeechInputService(),
    speechOutput: PigeonSpeechOutputService(),
    textScaleService: PigeonTextScaleService(),
    notifications: PigeonNotificationService(),
    backupFiles: const PlatformBridgeBackupFileService(),
    googleAuth: googleAuth,
    driveBackupFiles: GoogleDriveBackupFiles(auth: googleAuth),
    drivePendingDeleteStore: FileDrivePendingDeleteStore(File('${dir.path}/drive_pending_delete.json')),
  );
}

/// Phần ghi nền khi bấm "Đã uống" lúc app đã đóng (ADR 0016): chỉ gói dữ liệu, CSDL mã hóa và nhắc giờ; không mở thư
/// viện, Drive hay giao diện.
Future<void> runBackgroundReminderLog() => runReminderLogWorker(
  notifications: PigeonNotificationService(),
  loadPack: _loadPack,
  createDb: () async => _encryptedJournal(await getApplicationSupportDirectory()),
);

Future<ReferencePack> _loadPack() async =>
    ReferencePack.fromJsonString(await rootBundle.loadString('assets/reference_pack.json'));

/// CSDL nhật ký mã hóa trong [dir], khóa ở Android Keystore.
JournalDbService _encryptedJournal(Directory dir) =>
    DriftJournalDbService(DbOpener(files: DbFiles(dir), keys: const AndroidDbKeyStore()));

Future<Map<String, dynamic>> _manifest(String asset) async =>
    jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>;

class AppBootstrap implements SessionLifecycle {
  AppBootstrap({
    required this.pack,
    this.foodDataCoverage = FoodDataCoverage.none,
    required this.journalDb,
    DataStatus? initialStatus,
    Future<FoodLibraryRepository> Function()? openFoodLibrary,
    FoodLibraryRepository? foodLibrary,
    Future<DsldLibraryRepository> Function()? openDsldLibrary,
    DsldLibraryRepository? dsldLibrary,
    required this.ocr,
    required this.barcodeService,
    required this.notifications,
    required BackupFileService backupFiles,
    required GoogleAuth googleAuth,
    required DriveBackupFiles driveBackupFiles,
    required DrivePendingDeleteStore drivePendingDeleteStore,
    WebLinkService? webLinks,
    ScreenPrivacyService? screenPrivacy,
    ErrorLogService? errorLog,
    AppInfoService? appInfo,
    HomeWidgetService? homeWidget,
    SpeechInputService? speech,
    SpeechOutputService? speechOutput,
    TextScaleService? textScaleService,
  }) : webLinks = webLinks ?? FakeWebLinkService(),
       screenPrivacy = screenPrivacy ?? FakeScreenPrivacyService(),
       errorLog = errorLog ?? FakeErrorLogService(),
       appInfo = appInfo ?? FakeAppInfoService(),
       homeWidget = homeWidget ?? FakeHomeWidgetService(),
       speech = speech ?? FakeSpeechInputService(),
       speechOutput = speechOutput ?? FakeSpeechOutputService(),
       _textScaleService = textScaleService ?? FakeTextScaleService(),
       _openFoodLibrary = openFoodLibrary,
       _openDsldLibrary = openDsldLibrary,
       _backupFiles = backupFiles,
       sessionRepository = JournalSessionRepository(journalDb, initialStatus: initialStatus),
       foodLibraryService = FoodLibraryService(library: foodLibrary),
       dsld = DsldLibraryService(library: dsldLibrary),
       drive = DriveService(auth: googleAuth, backups: driveBackupFiles, pending: drivePendingDeleteStore);

  /// Nhật ký có sẵn (mặc định bản bộ nhớ), phiên đã sẵn sàng, bản giả cho mọi phần nền tảng (test).
  factory AppBootstrap.withJournal({
    required ReferencePack pack,
    required JournalRepository journal,
    FoodDataCoverage foodDataCoverage = FoodDataCoverage.none,
    FoodLibraryRepository? foodLibrary,
    Future<FoodLibraryRepository> Function()? openFoodLibrary,
    DsldLibraryRepository? dsldLibrary,
    OcrService? ocr,
    BarcodeService? barcodeService,
    NotificationService? notifications,
    BackupFileService? backupFiles,
    GoogleAuth? googleAuth,
    DriveBackupFiles? driveBackupFiles,
    DrivePendingDeleteStore? drivePendingDeleteStore,
    ErrorLogService? errorLog,
  }) => AppBootstrap(
    pack: pack,
    foodDataCoverage: foodDataCoverage,
    journalDb: MemoryJournalDbService(journal),
    initialStatus: DataStatus.ready,
    foodLibrary: foodLibrary,
    openFoodLibrary: openFoodLibrary,
    dsldLibrary: dsldLibrary,
    ocr: ocr ?? FakeOcrService(),
    barcodeService: barcodeService ?? FakeBarcodeService(),
    notifications: notifications ?? FakeNotificationService(),
    backupFiles: backupFiles ?? FakeBackupFileService(),
    googleAuth: googleAuth ?? FakeGoogleAuth(),
    driveBackupFiles: driveBackupFiles ?? FakeDriveBackupFiles(),
    drivePendingDeleteStore: drivePendingDeleteStore ?? InMemoryDrivePendingDeleteStore(),
    errorLog: errorLog,
  );

  /// Nền tảng chưa có kho khóa: không mở, không ghi gì.
  factory AppBootstrap.unsupportedPlatform({required ReferencePack pack}) => AppBootstrap(
    pack: pack,
    journalDb: MemoryJournalDbService(),
    initialStatus: DataStatus.unsupportedPlatform,
    ocr: FakeOcrService(),
    barcodeService: FakeBarcodeService(),
    notifications: FakeNotificationService(),
    backupFiles: FakeBackupFileService(),
    googleAuth: FakeGoogleAuth(),
    driveBackupFiles: FakeDriveBackupFiles(),
    drivePendingDeleteStore: InMemoryDrivePendingDeleteStore(),
  );

  /// Gói dữ liệu đi kèm bản cài (chỉ đọc).
  final ReferencePack pack;

  /// Chất mà thư viện món hầu như không có số liệu (từ manifest thư viện món).
  final FoodDataCoverage foodDataCoverage;

  // ---- Service ----

  /// Kết nối CSDL mã hóa và stream `changes` cố định.
  final JournalDbService journalDb;
  final FoodLibraryService foodLibraryService;

  /// Thư viện nhãn DSLD đã mở.
  final DsldLibraryService dsld;

  /// Tài khoản Google Drive và cờ chờ xóa.
  final DriveService drive;
  final OcrService ocr;

  final BarcodeService barcodeService;

  /// Mở trang nguồn số liệu bằng trình duyệt; bản giả khi không truyền (test, nền tảng chưa hỗ trợ).
  final WebLinkService webLinks;

  /// Chặn chụp màn hình, chép có đánh dấu nhạy cảm khi hiện mã khôi phục; bản giả khi không truyền.
  final ScreenPrivacyService screenPrivacy;

  /// Nhật ký lỗi trên máy: đọc để xuất, xóa khi xóa toàn bộ dữ liệu; bản giả khi không truyền.
  final ErrorLogService errorLog;

  /// Phiên bản app và Android cho đầu tệp nhật ký lỗi; bản giả khi không truyền.
  final AppInfoService appInfo;

  /// Widget lần uống trên màn hình chính (đặc tả home-widget); bản giả khi không truyền.
  final HomeWidgetService homeWidget;

  /// Nhận giọng nói tiếng Việt trên máy (đặc tả voice-input); bản giả (không có micro) khi không truyền.
  final SpeechInputService speech;

  /// Đọc to lời nhắc bằng giọng của máy (đặc tả doc-to-nhac-uong); bản giả (không có giọng) khi không truyền.
  final SpeechOutputService speechOutput;

  /// Hỏi các mức cỡ chữ của máy (đặc tả co-chu-rieng); bản giả (bảy mức Android gốc) khi không truyền.
  final TextScaleService _textScaleService;

  /// Các mức cỡ chữ của máy; bảy mức Android gốc tới khi hỏi xong lúc mở app.
  final ValueNotifier<TextScales> textScales = ValueNotifier(TextScales.standard);
  final NotificationService notifications;
  final BackupFileService _backupFiles;
  final Future<FoodLibraryRepository> Function()? _openFoodLibrary;
  final Future<DsldLibraryRepository> Function()? _openDsldLibrary;
  Future<void>? _foodOpen;

  // ---- Repository ----

  final JournalSessionRepository sessionRepository;
  final InMemoryViewedDayRepository viewedDay = InMemoryViewedDayRepository();
  late final JournalDayRepository journalDayRepository = CachedJournalDayRepository(journalDb);
  late final ScheduleRepository scheduleRepository = CachedScheduleRepository(journalDb);
  late final MemberScheduleRepositories memberSchedules = MemberScheduleRepositories(journalDb);
  late final HouseholdRepository householdRepository = CachedHouseholdRepository(journalDb, packVersion: pack.version);
  late final ActivityRepository activityRepository = CachedActivityRepository(journalDb);
  late final WaterScheduleRepository waterScheduleRepository = CachedWaterScheduleRepository(journalDb);
  late final WorkoutPlanRepository workoutPlanRepository = CachedWorkoutPlanRepository(journalDb);
  late final SupplementRepository supplementRepository = CachedSupplementRepository(journalDb);
  late final SettingsRepository settingsRepository = CachedSettingsRepository(journalDb);
  late final BackupRepository backupRepository = JournalBackupRepository(
    db: journalDb,
    files: _backupFiles,
    drive: drive,
    lifecycle: this,
  );
  late final OnboardingRepository onboardingRepository = JournalOnboardingRepository(
    db: journalDb,
    drive: drive,
    lifecycle: this,
    minProfileAge: pack.minProfileAge,
  );
  late final FoodRepository foodRepository = JournalFoodRepository(
    db: journalDb,
    library: foodLibraryService,
    pack: pack,
  );
  late final SupplementDoseRepository supplementDoseRepository = JournalSupplementDoseRepository(
    db: journalDb,
    pack: pack,
  );
  late final DsldRepository dsldRepository = LibraryDsldRepository(dsld);
  late final ReportExportRepository reportExportRepository = JournalReportExportRepository(
    db: journalDb,
    files: _backupFiles,
  );
  late final ErrorLogRepository errorLogRepository = FileErrorLogRepository(
    log: errorLog,
    appInfo: appInfo,
    files: _backupFiles,
  );

  /// Sao lưu với tham số Argon2id riêng (test dùng tham số nhẹ).
  @visibleForTesting
  JournalBackupRepository backupRepositoryWith({
    required int memoryKiB,
    required int iterations,
    required int parallelism,
  }) => JournalBackupRepository(
    db: journalDb,
    files: _backupFiles,
    drive: drive,
    lifecycle: this,
    memoryKiB: memoryKiB,
    iterations: iterations,
    parallelism: parallelism,
  );

  // ---- SessionLifecycle ----

  /// `AppCoordinator` nghe để đồng bộ nhắc giờ và lấy thao tác thông báo đang chờ.
  @override
  final ValueNotifier<int> journalLoads = ValueNotifier<int>(0);

  bool _disposed = false;

  @override
  Future<void> start() async {
    // Chạy song song với mở CSDL (chậm hơn), nên không kéo dài lúc mở app.
    final textScalesReady = _loadTextScales();
    await _waitForBackgroundLog();
    await PerfProbe.step('session_start', () async {
      await sessionRepository.start(
        onReady: () async {
          PerfProbe.mark('db_open');
          // Cỡ chữ riêng đọc được cùng cài đặt: có bảng phóng trước thì màn đầu không nháy cỡ.
          await textScalesReady;
          await _onJournalReady();
          // Mốc `today_ready` ghi ở TodayScreen khi lần đầu có báo cáo ngày (rà soát P1-6), không ghi ở đây.
        },
      );
    });
    // Ảnh nhãn tạm còn sót khi app bị đóng giữa luồng thêm sản phẩm (rà soát Flutter 08/12/2026, mục 2), tệp JSON tạm
    // còn sót khi app bị đóng lúc bộ chọn nơi lưu đang mở (rà soát chất lượng 08/12/2026, mục 3). Dọn trước khi hỏi
    // Drive: Drive lỗi (vd. máy không có dịch vụ Google) thì vẫn dọn (rà soát Flutter best practices 08/12/2026, mục 4.4).
    unawaited(ocr.purgeTempImages());
    unawaited(_backupFiles.purgeTempFiles());
    await drive.checkState();
  }

  Future<void> _loadTextScales() async {
    final scales = await _textScaleService.load();
    if (!_disposed) textScales.value = scales;
  }

  /// Phần ghi nền từ thông báo đang chạy (app được mở đúng lúc đó) thì chờ xong rồi mới mở CSDL, để không có hai kết
  /// nối cùng ghi (ADR 0016).
  Future<void> _waitForBackgroundLog() async {
    try {
      await notifications.waitForBackgroundLog().timeout(const Duration(seconds: 10));
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'bootstrap');
      // Không hỏi được hoặc quá lâu: vẫn mở app.
    }
  }

  @override
  Future<bool> createForConsent(ConsentInput input) async {
    try {
      final created = await sessionRepository.ensureCreatedForConsent(input, onAlreadyExists: start);
      if (!created) return false;
      await _onJournalReady();
      return true;
    } on StorageFullException {
      return false;
    } on JournalStorageException {
      return false;
    }
  }

  @override
  Future<bool> upgradeConsent({required int ageYears, required Sex sex, required bool caution}) async {
    try {
      if (!await sessionRepository.upgradeHealthConsent(ageYears: ageYears, sex: sex, caution: caution)) return false;
      await _onJournalReady();
      return true;
    } on StorageFullException {
      return false;
    } on JournalStorageException {
      return false;
    }
  }

  @override
  Future<void> completeOnboarding() async {
    sessionRepository.setStage(SessionStage.ready);
    await checkAgeBump();
  }

  @override
  Future<RestoreOutcome> restore(Uint8List bytes, String secret) =>
      sessionRepository.restoreFromBackup(backupBytes: bytes, secret: secret, onRestored: _onJournalReady);

  /// Ghi tuổi mới và dòng báo khi đủ 12 tháng; repository có cache tự đọc lại qua `changes`.
  @override
  Future<void> checkAgeBump() async {
    final journal = journalDb.journal;
    if (journal == null || sessionRepository.stage != SessionStage.ready) return;
    try {
      await journal.bumpAgeIfDue(clock.now());
    } on JournalStorageException {
      // Không chặn mở app nếu kiểm tra tự tăng tuổi lỗi tạm.
    } on StorageFullException {
      // Không chặn mở app nếu đầy bộ nhớ khi tự tăng tuổi.
    }
  }

  @override
  Future<void> clear() async {
    await notifications.syncSchedules(const []);
    // Danh sách sắp hết (có thể có tên sản phẩm) nằm ngoài CSDL mã hóa: xóa cùng lúc (chính sách quyền riêng tư, mục 3).
    await notifications.syncLowStock(enabled: false, entries: const [], lowProductIds: const []);
    await notifications.syncExpiry(enabled: false, entries: const [], dueBoxIds: const []);
    await notifications.syncWater(enabled: false, slots: const [], day: dayKey(clock.now()), handledSlotIds: const []);
    await notifications.syncWorkouts(
      enabled: false,
      plans: const [],
      day: dayKey(clock.now()),
      handledPlanIds: const [],
    );
    // Tệp tạm ngoài CSDL mã hóa: ảnh nhãn, bản xuất JSON đọc được (rà soát chất lượng 08/12/2026, mục 3).
    await ocr.purgeTempImages();
    await _backupFiles.purgeTempFiles();
    // Nhật ký lỗi cũng nằm ngoài CSDL (đặc tả error-log-export).
    await errorLog.clear();
    await sessionRepository.startOver(onCleared: () {});
    await homeWidget.clearDoseWidget();
  }

  /// Nhật ký vừa gắn (mở app, đồng ý lần đầu, nâng cấp, khôi phục): tự tăng tuổi, mở thư viện ở isolate nền (màn
  /// Hôm nay không chờ, chủ dự án duyệt 29/11/2026), báo `AppCoordinator`.
  Future<void> _onJournalReady() async {
    await checkAgeBump();
    _openLibraries();
    journalLoads.value++;
  }

  void _openLibraries() {
    final openFood = _openFoodLibrary;
    if (openFood != null && _foodOpen == null && foodLibraryService.library == null && !foodLibraryService.broken) {
      final opening = _foodOpen = PerfProbe.step('food_library', () async {
        try {
          foodLibraryService.attach(await openFood());
        } on Object catch (e, st) {
          ErrorReporter.report(e, st, source: 'bootstrap');
          // Sai mã băm (`FoodLibraryIntegrityException`) hay lỗi mở khác: chỉ còn nhập theo nhãn.
          foodLibraryService.attach(null, broken: true);
        }
      });
      foodLibraryService.opening(opening);
    }
    final openDsld = _openDsldLibrary;
    if (openDsld != null) unawaited(PerfProbe.step('dsld_library', () => dsld.ensureOpen(openDsld)));
  }

  void dispose() {
    _disposed = true;
    textScales.dispose();
    dsld.dispose();
    drive.dispose();
    foodLibraryService.dispose();
    unawaited(ocr.dispose());
    unawaited(barcodeService.dispose());
    unawaited(notifications.dispose());
    sessionRepository.dispose();
    viewedDay.dispose();
    unawaited(journalDayRepository.dispose());
    unawaited(scheduleRepository.dispose());
    unawaited(memberSchedules.dispose());
    unawaited(householdRepository.dispose());
    unawaited(activityRepository.dispose());
    unawaited(waterScheduleRepository.dispose());
    unawaited(workoutPlanRepository.dispose());
    unawaited(supplementRepository.dispose());
    unawaited(settingsRepository.dispose());
    unawaited(journalDb.dispose());
    journalLoads.dispose();
  }
}
