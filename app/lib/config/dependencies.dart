/// Gắn phụ thuộc vào cây widget bằng `provider` (ADR 0003, refactor-plan 3.2): service → repository → `AppCoordinator`.
/// `AppBootstrap` (`config/bootstrap.dart`) tạo và hủy service, repository; router và `AppCoordinator` do
/// `WholeWellApp` tạo và hủy (router cần `SessionRepository`, coordinator cần router). Vì vậy ở đây gắn bằng `.value`
/// (provider không hủy chúng).
///
/// `provider` chỉ để lắp phụ thuộc: builder của route đọc bằng `context.read()` rồi truyền vào ViewModel; không dùng
/// `context.watch` hay `Consumer` (widget nghe ViewModel bằng `ListenableBuilder`). ViewModel thì luôn tạo bằng
/// `ChangeNotifierProvider(create:)`, không dùng `.value`.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:health_engine/health_engine.dart';
import 'package:provider/provider.dart';

import '../data/repositories/activity_repository.dart';
import '../data/repositories/backup_repository.dart';
import '../data/repositories/dsld_repository.dart';
import '../data/repositories/error_log_repository.dart';
import '../data/repositories/food_repository.dart';
import '../data/repositories/household_repository.dart';
import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/onboarding_repository.dart';
import '../data/repositories/report_export_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/water_schedule_repository.dart';
import '../data/repositories/workout_plan_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/services/barcode_service.dart';
import '../data/services/ocr_service.dart';
import '../data/services/notification_service.dart';
import '../data/services/screen_privacy_service.dart';
import '../data/services/speech_input_service.dart';
import '../data/services/speech_output_service.dart';
import '../data/services/web_link_service.dart';
import '../domain/text_scale.dart';
import '../domain/models/food_data_coverage.dart';
import 'app_coordinator.dart';
import 'bootstrap.dart';
import 'nutrient_units_host.dart';

class AppDependencies extends StatelessWidget {
  const AppDependencies({super.key, required this.app, this.coordinator, required this.child});

  final AppBootstrap app;

  /// null khi test dựng một màn riêng (không có router).
  final AppCoordinator? coordinator;
  final Widget child;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<ReferencePack>.value(value: app.pack),
      Provider<FoodDataCoverage>.value(value: app.foodDataCoverage),
      ListenableProvider<ViewedDayRepository>.value(value: app.viewedDay),
      Provider<JournalDayRepository>.value(value: app.journalDayRepository),
      Provider<ScheduleRepository>.value(value: app.scheduleRepository),
      Provider<MemberScheduleRepositories>.value(value: app.memberSchedules),
      Provider<HouseholdRepository>.value(value: app.householdRepository),
      Provider<ActivityRepository>.value(value: app.activityRepository),
      Provider<WaterScheduleRepository>.value(value: app.waterScheduleRepository),
      Provider<WorkoutPlanRepository>.value(value: app.workoutPlanRepository),
      Provider<SupplementRepository>.value(value: app.supplementRepository),
      Provider<SettingsRepository>.value(value: app.settingsRepository),
      ListenableProvider<BackupRepository>.value(value: app.backupRepository),
      Provider<OnboardingRepository>.value(value: app.onboardingRepository),
      ListenableProvider<FoodRepository>.value(value: app.foodRepository),
      Provider<SupplementDoseRepository>.value(value: app.supplementDoseRepository),
      ListenableProvider<DsldRepository>.value(value: app.dsldRepository),
      Provider<ReportExportRepository>.value(value: app.reportExportRepository),
      Provider<ErrorLogRepository>.value(value: app.errorLogRepository),
      ListenableProvider<ValueListenable<TextScales>>.value(value: app.textScales),
      Provider<OcrService>.value(value: app.ocr),
      Provider<BarcodeService>.value(value: app.barcodeService),
      Provider<WebLinkService>.value(value: app.webLinks),
      Provider<ScreenPrivacyService>.value(value: app.screenPrivacy),
      Provider<SpeechInputService>.value(value: app.speech),
      Provider<SpeechOutputService>.value(value: app.speechOutput),
      // Nhắc giờ (giao diện cũ `NotificationService`, tới khi có `NotificationService`).
      Provider<NotificationService>.value(value: app.notifications),
      Provider<AppCoordinator?>.value(value: coordinator),
    ],
    // Đơn vị hiển thị (vitamin D mcg hoặc IU) cho mọi màn (đặc tả ui-batch-3, mục C).
    child: NutrientUnitsHost(settings: app.settingsRepository, pack: app.pack, child: child),
  );
}
