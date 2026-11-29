/// Lắp phụ thuộc ở gốc app bằng `provider` (ADR 0003, refactor-plan 3.2): service → repository → `AppCoordinator`.
/// Router và `AppCoordinator` do `WholeWellApp` tạo và hủy (router cần `SessionRepository`, coordinator cần router).
///
/// `provider` chỉ để lắp phụ thuộc: builder của route đọc bằng `context.read()` rồi truyền vào ViewModel; không dùng
/// `context.watch` hay `Consumer` (widget nghe ViewModel bằng `ListenableBuilder`). Tới PR 6.9, service và repository
/// do `AppState` tạo và hủy, nên ở đây gắn bằng `.value` (provider không hủy chúng). ViewModel thì luôn tạo bằng
/// `ChangeNotifierProvider(create:)`, không dùng `.value`.
library;

import 'package:flutter/widgets.dart';
import 'package:health_engine/health_engine.dart';
import 'package:provider/provider.dart';

import '../data/repositories/backup_repository.dart';
import '../data/repositories/food_repository.dart';
import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/onboarding_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/custom_food_repository.dart';
import '../data/repositories/dsld_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/services/barcode_service.dart';
import '../data/services/journal_db_service.dart';
import '../platform/label_scanner.dart';
import '../platform/notification_scheduler.dart';
import 'app_coordinator.dart';

class AppDependencies extends StatelessWidget {
  const AppDependencies({
    super.key,
    required this.pack,
    required this.journalDb,
    required this.sessionRepository,
    required this.viewedDay,
    required this.journalDayRepository,
    required this.scheduleRepository,
    required this.supplementRepository,
    required this.customFoodRepository,
    required this.settingsRepository,
    required this.backupRepository,
    required this.onboardingRepository,
    required this.foodRepository,
    required this.supplementDoseRepository,
    required this.dsldRepository,
    required this.ocrEngine,
    required this.barcodeService,
    required this.notifications,
    this.coordinator,
    required this.child,
  });

  /// Gói dữ liệu đi kèm bản cài (chỉ đọc).
  final ReferencePack pack;
  final JournalDbService journalDb;
  final SessionRepository sessionRepository;
  final ViewedDayRepository viewedDay;
  final JournalDayRepository journalDayRepository;
  final ScheduleRepository scheduleRepository;
  final SupplementRepository supplementRepository;
  final CustomFoodRepository customFoodRepository;
  final SettingsRepository settingsRepository;
  final BackupRepository backupRepository;
  final OnboardingRepository onboardingRepository;
  final FoodRepository foodRepository;
  final SupplementDoseRepository supplementDoseRepository;
  final DsldRepository dsldRepository;
  final OcrEngine ocrEngine;
  final BarcodeService barcodeService;

  /// Nhắc giờ (giao diện cũ `NotificationScheduler`, tới khi có `NotificationService`).
  final NotificationScheduler notifications;

  /// null khi test dựng một màn riêng (không có router).
  final AppCoordinator? coordinator;
  final Widget child;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<ReferencePack>.value(value: pack),
      Provider<JournalDbService>.value(value: journalDb),
      ListenableProvider<SessionRepository>.value(value: sessionRepository),
      ListenableProvider<ViewedDayRepository>.value(value: viewedDay),
      Provider<JournalDayRepository>.value(value: journalDayRepository),
      Provider<ScheduleRepository>.value(value: scheduleRepository),
      Provider<SupplementRepository>.value(value: supplementRepository),
      Provider<CustomFoodRepository>.value(value: customFoodRepository),
      Provider<SettingsRepository>.value(value: settingsRepository),
      ListenableProvider<BackupRepository>.value(value: backupRepository),
      Provider<OnboardingRepository>.value(value: onboardingRepository),
      ListenableProvider<FoodRepository>.value(value: foodRepository),
      Provider<SupplementDoseRepository>.value(value: supplementDoseRepository),
      ListenableProvider<DsldRepository>.value(value: dsldRepository),
      Provider<OcrEngine>.value(value: ocrEngine),
      Provider<BarcodeService>.value(value: barcodeService),
      Provider<NotificationScheduler>.value(value: notifications),
      Provider<AppCoordinator?>.value(value: coordinator),
    ],
    child: child,
  );
}
