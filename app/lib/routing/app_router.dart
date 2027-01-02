/// Điều hướng gốc bằng `go_router` (ADR 0004, refactor-plan 3.2, PR 5c): màn gốc do trạng thái phiên quyết định
/// (redirect theo `SessionRepository`). Màn là route con, builder của route tạo ViewModel; chỉ bước con của biểu mẫu
/// chưa lưu và màn sửa mục màn cha đã tải mới mở bằng `Navigator.push` (docs/architecture.md, mục 3).
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/repositories/activity_repository.dart';
import '../data/repositories/backup_repository.dart';
import '../data/repositories/dsld_repository.dart';
import '../data/repositories/error_log_repository.dart';
import '../data/repositories/report_export_repository.dart';
import '../data/repositories/food_repository.dart';
import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/onboarding_repository.dart';
import '../data/repositories/household_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/water_schedule_repository.dart';
import '../data/repositories/workout_plan_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/supplement_repository.dart';

import 'package:journal_db/models.dart'
    show DoseEntry, HouseholdMember, WaterRecord, WaterSlot, WorkoutPlan, WorkoutRecord, allWeekdays;

import '../data/repositories/viewed_day_repository.dart';
import '../config/app_coordinator.dart';
import '../data/services/barcode_service.dart';
import '../data/services/ocr_service.dart';
import '../data/services/notification_service.dart';
import '../data/services/screen_privacy_service.dart';
import '../data/services/speech_input_service.dart';
import '../data/services/speech_output_service.dart';
import '../data/services/web_link_service.dart';
import '../domain/models/food_data_coverage.dart';
import '../domain/text_scale.dart';
import '../ui/activity/view_models/activity_weekly_view_model.dart';
import '../ui/activity/widgets/activity_weekly_screen.dart';
import '../ui/backup/view_models/backup_view_model.dart';
import '../ui/backup/widgets/backup_restore_screen.dart';
import '../ui/backup/widgets/backup_secret_dialog.dart' show SecretScreenGuard;
import '../ui/backup/widgets/create_backup_screen.dart';
import '../ui/backup/widgets/create_drive_backup_screen.dart';
import '../ui/backup/widgets/drive_consent_screen.dart';
import '../ui/backup/widgets/restore_backup_screen.dart';
import '../ui/backup/widgets/restore_drive_backup_screen.dart';
import '../ui/status/view_models/data_status_view_model.dart';
import '../ui/status/widgets/data_status_screen.dart';
import '../ui/diary/view_models/diary_view_model.dart';
import '../ui/diary/widgets/diary_day_screen.dart';
import '../ui/food/view_models/add_food_view_model.dart';
import '../ui/food/widgets/add_food_screen.dart';
import '../ui/home/widgets/home_screen.dart';
import '../ui/log/view_models/water_log_view_model.dart';
import '../ui/log/view_models/workout_log_view_model.dart';
import '../ui/log/widgets/water_log_screen.dart';
import '../ui/log/widgets/workout_log_screen.dart';
import '../ui/me/view_models/day_times_view_model.dart';
import '../ui/household/view_models/household_timetable_view_model.dart';
import '../ui/household/view_models/member_schedule_totals_view_model.dart';
import '../ui/household/view_models/household_view_model.dart';
import '../ui/household/view_models/member_form_view_model.dart';
import '../ui/household/widgets/household_screen.dart';
import '../ui/household/widgets/household_timetable_screen.dart';
import '../ui/household/widgets/member_form_screen.dart';
import '../ui/me/view_models/me_view_model.dart';
import '../ui/me/view_models/notification_settings_view_model.dart';
import '../ui/me/view_models/privacy_view_model.dart';
import '../ui/me/view_models/profile_view_model.dart';
import '../ui/me/widgets/day_times_screen.dart';
import '../ui/me/widgets/display_settings_screen.dart';
import '../ui/me/widgets/notification_settings_screen.dart';
import '../ui/me/widgets/privacy_screen.dart';
import '../ui/report_export/view_models/report_export_view_model.dart';
import '../ui/report_export/widgets/report_export_screen.dart';
import '../ui/me/widgets/profile_screen.dart';
import '../ui/me/widgets/sources_screen.dart';
import '../ui/privacy_policy_screen.dart';
import '../ui/schedule/view_models/reminder_confirm_view_model.dart';
import '../ui/schedule/widgets/reminder_confirm_sheet.dart';
import '../ui/nutrient/view_models/nutrient_detail_view_model.dart';
import '../ui/nutrient/widgets/nutrient_detail_screen.dart';
import '../ui/onboarding/view_models/onboarding_view_model.dart';
import '../ui/onboarding/widgets/body_profile_screen.dart';
import '../ui/onboarding/widgets/onboarding_flow.dart';
import '../ui/schedule/view_models/dose_adherence_view_model.dart';
import '../ui/schedule/view_models/timetable_view_model.dart';
import '../ui/schedule/view_models/own_schedule_totals_view_model.dart';
import '../ui/water/view_models/water_create_view_model.dart';
import '../ui/water/view_models/water_schedule_view_model.dart';
import '../ui/water/view_models/water_slot_view_model.dart';
import '../ui/water/widgets/water_create_screen.dart';
import '../ui/water/widgets/water_schedule_screen.dart';
import '../ui/water/widgets/water_slot_screen.dart';
import '../ui/workout_plan/view_models/workout_plan_form_view_model.dart';
import '../ui/workout_plan/view_models/workout_plans_view_model.dart';
import '../ui/workout_plan/widgets/workout_plan_form_screen.dart';
import '../ui/workout_plan/widgets/workout_plans_screen.dart';
import '../ui/schedule/view_models/today_doses_view_model.dart';
import '../ui/schedule/view_models/unmarked_doses_view_model.dart';
import '../ui/supplements/view_models/archived_products_view_model.dart';
import '../ui/supplements/view_models/finished_boxes_view_model.dart';
import '../ui/supplements/view_models/product_boxes_view_model.dart';
import '../ui/supplements/view_models/product_detail_view_model.dart';
import '../ui/supplements/view_models/scan_product_view_model.dart';
import '../ui/supplements/view_models/supplement_dose_view_model.dart';
import '../ui/supplements/view_models/supplements_view_model.dart';
import '../ui/supplements/widgets/archived_products_screen.dart';
import '../ui/supplements/widgets/finished_boxes_screen.dart';
import '../ui/supplements/widgets/product_boxes_screen.dart';
import '../ui/today/view_models/today_view_model.dart';
import '../ui/supplements/widgets/product_detail_screen.dart';
import '../ui/supplements/widgets/scan_product_screen.dart';
import '../ui/supplements/widgets/supplement_dose_screen.dart';
import '../ui/schedule/widgets/dose_adherence_screen.dart';
import '../ui/common/schedule_totals_screen.dart';
import '../ui/schedule/widgets/time_slot_screen.dart';
import '../ui/schedule/widgets/timetable_screen.dart';
import '../ui/schedule/widgets/today_doses_screen.dart';
import '../ui/schedule/widgets/unmarked_doses_screen.dart';
import 'root_page.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const welcome = '/welcome';
  static const upgradeConsent = '/upgrade-consent';
  static const bodyProfile = '/body-profile';

  /// Lần uống hôm nay (route con của [home], mở từ thông báo).
  /// Nhật ký ngày, màn con mở từ "Đã ghi hôm nay" (đặc tả today-diary-merge).
  static const diary = '/diary';

  static const todayDoses = '/today-doses';

  /// Lần uống hôm nay, cuộn sẵn tới giờ [timeOfDay] (phút trong ngày; rà soát UX 09/12/2026, U2).
  static String todayDosesAt(int timeOfDay) => '$todayDoses?at=$timeOfDay';

  /// Thời gian biểu uống hằng ngày (route con của [home]).
  static const timetable = '/timetable';

  /// Màn Thêm giờ (route con của [timetable]); đường dẫn kèm tham số: [timeSlotFor].
  static const timeSlot = '$timetable/slot';

  /// Thêm giờ vào thời gian biểu đang chạy; có `timeOfDay` thì Sửa giờ đó vào các thứ `weekdays` của thời gian biểu
  /// `setId`.
  static String timeSlotFor({int? timeOfDay, int? setId, int weekdays = allWeekdays}) {
    final q = {
      'time': ?timeOfDay?.toString(),
      'set': ?setId?.toString(),
      if (weekdays != allWeekdays) 'weekdays': '$weekdays',
    };
    return q.isEmpty ? timeSlot : Uri(path: timeSlot, queryParameters: q).toString();
  }

  /// Xem lại lịch uống 7 hoặc 30 ngày qua (route con của [home], mở từ Thời gian biểu và tab Bổ sung; đặc tả
  /// dose-adherence).
  static const doseAdherence = '/dose-adherence';

  /// Tổng các chất theo lịch uống của chủ máy (route con của [home], mở từ Thời gian biểu; đặc tả tong-chat-theo-lich).
  static const scheduleTotals = '/schedule-totals';

  /// Thời gian biểu uống nước (route con của [home]; đặc tả water-schedule).
  static const waterSchedule = '/water-schedule';

  /// Tạo nhanh thời gian biểu uống nước; trả `true` khi đã tạo.
  static const waterScheduleCreate = '$waterSchedule/create';

  /// Tạo lại nhanh: thay mọi giờ (hỏi trước); trả `true` khi đã thay.
  static const waterScheduleRecreate = '$waterScheduleCreate?replace=1';

  /// Thêm giờ, hoặc Sửa giờ khi `extra` là `WaterSlot`; trả `true` khi đã lưu.
  static const waterSlot = '$waterSchedule/slot';

  /// Lần theo lịch các ngày trước chưa đánh dấu (route con của [home]).
  static const unmarkedDoses = '/unmarked-doses';

  /// Chỉ các lần của sản phẩm [productId].
  static String unmarkedDosesFor(int productId, {String? day}) =>
      '$unmarkedDoses?product=$productId${day == null ? '' : '&day=$day'}';

  /// Thêm sản phẩm bổ sung: quét mã vạch, chụp nhãn, tìm DSLD, nhập tay (route con của [home]).
  static const addProduct = '/add-product';

  /// Ghi nước, hoặc Sửa lần uống nước khi `extra` là `WaterRecord` (route con của [home]).
  static const logWater = '/log-water';

  /// Thêm buổi tập, hoặc Sửa buổi tập khi `extra` là `WorkoutRecord` (route con của [home]).
  static const logWorkout = '/log-workout';

  /// Lịch tập (đặc tả planner, đợt 4): danh sách; thêm; sửa (`extra` là `WorkoutPlan`); chọn hoạt động (trả mã).
  static const workoutPlans = '/workout-plans';
  static const workoutPlanAdd = '$workoutPlans/add';
  static const workoutPlanEdit = '$workoutPlans/edit';
  static const workoutPlanPickActivity = '$workoutPlans/pick-activity';

  /// Ghi bổ sung, hoặc Sửa lần uống khi `extra` là `DoseEntry` (route con của [home]).
  static const logSupplement = '/log-supplement';

  /// Ghi lần uống của sản phẩm [productId].
  static String logSupplementFor(int productId) => '$logSupplement?product=$productId';

  /// Sản phẩm đã lưu trữ (route con của [home], mở từ cuối tab Bổ sung; đặc tả archived-products).
  static const archivedProducts = '/archived-products';

  /// Chi tiết sản phẩm bổ sung và Quản lý hộp của nó (route con của [home]).
  static String product(int id) => '/product/$id';
  static String productBoxes(int id) => '/product/$id/boxes';

  /// Mở thẳng biểu mẫu Thêm hộp của sản phẩm [id] (đặc tả ux-thao-tac-2026-12-18, mục 4).
  static String productBoxAdd(int id) => '/product/$id/add-box';

  /// Hộp đã dùng hết của sản phẩm (đặc tả stock-overview-expiry).
  static String finishedBoxes(int id) => '/product/$id/finished-boxes';

  /// Màn Vận động: tuần này và 4 tuần trước (route con của [home]; đặc tả activity-weekly).
  static const activity = '/activity';

  /// Chi tiết chất [nutrientId] (route con của [home], mở từ danh sách vi chất trên Hôm nay); [sevenDays] mở sẵn chế độ
  /// 7 ngày (`?mode=7d`, đặc tả nutrients-7-day-view), [thirtyDays] mở sẵn lịch sử 30 ngày (`?mode=30d`, đặc tả
  /// nutrient-history-30d).
  static String nutrient(String nutrientId, {bool sevenDays = false, bool thirtyDays = false}) =>
      '/nutrient/${Uri.encodeComponent(nutrientId)}${thirtyDays
          ? '?mode=30d'
          : sevenDays
          ? '?mode=7d'
          : ''}';

  /// Ghi món (route con của [home], mở từ nút Ghi và thẻ gợi ý trên Hôm nay).
  static const addFood = '/add-food';

  /// Màn con của tab Tôi (route con của [home]): Hồ sơ, Giờ trong ngày, Nhắc giờ, Quyền riêng tư, Nguồn số liệu.
  static const me = '/me';
  static const profile = '$me/profile';
  static const dayTimes = '$me/day-times';

  /// Giờ trong ngày ở bước xác nhận lần đầu khi Đặt lịch (lưu xong trả `true`).
  static const dayTimesConfirm = '$dayTimes?confirm=1';
  static const reminders = '$me/reminders';

  /// Nhắc giờ ở màn xin đồng ý lần đầu sau khi đặt lịch (có "Để sau"; bật được thì trả `true`).
  static const remindersFirstSetup = '$reminders?first=1';
  static const privacy = '$me/privacy';

  /// Xuất báo cáo CSV (mở từ Quyền riêng tư).
  static const reportExport = '$privacy/report';

  /// Toàn văn Chính sách quyền riêng tư, mở từ Quyền riêng tư (tab Tôi).
  static const privacyPolicy = '$privacy/policy';

  /// Toàn văn Chính sách quyền riêng tư, mở từ bước Đồng ý của màn chào mừng.
  static const welcomePrivacyPolicy = '$welcome/privacy-policy';

  /// Như trên, mở từ bước Đồng ý khi nâng cấp: phiên cần nâng cấp chỉ mở được route trong nhánh [upgradeConsent].
  static const upgradePrivacyPolicy = '$upgradeConsent/privacy-policy';

  /// Hiển thị (tab Tôi).
  static const displaySettings = '$me/display';

  /// Kho dùng chung trong nhà (đặc tả kho-dung-chung) và các màn con.
  static const household = '$me/household';
  static const householdAdd = '$household/add';
  static String householdEdit(int id) => '$household/edit?id=$id';

  /// Kho dùng chung; [member]: chọn sẵn tab của người nhà đó.
  static String householdFor({int? member}) => member == null ? household : '$household?member=$member';
  static const householdTimetable = '$household/timetable';

  /// Thời gian biểu của một người nhà.
  static String householdTimetableOf(int id) => '$householdTimetable?id=$id';

  static const householdTotals = '$household/totals';

  /// Tổng các chất theo lịch uống của một người nhà (đặc tả tong-chat-theo-lich).
  static String householdTotalsOf(int id) => '$householdTotals?id=$id';

  /// Thêm giờ hay Sửa giờ cho một người nhà ([householdSlotFor]); người nhà truyền qua `extra`.
  static const householdSlot = '$household/slot';
  static String householdSlotFor(int memberId, {int? timeOfDay, int weekdays = allWeekdays}) => Uri(
    path: householdSlot,
    queryParameters: {
      'member': '$memberId',
      'time': ?timeOfDay?.toString(),
      if (weekdays != allWeekdays) 'weekdays': '$weekdays',
    },
  ).toString();

  /// Nguồn số liệu; [highlightRuleId] tô nổi một quy tắc lịch.
  static String sources({String? highlightRuleId}) =>
      highlightRuleId == null ? '$me/sources' : '$me/sources?rule=${Uri.encodeQueryComponent(highlightRuleId)}';

  /// Sao lưu và khôi phục (route con của [home], mở từ tab Tôi).
  static const backup = '/backup';
  static const backupCreate = '$backup/create';
  static const backupDriveConsent = '$backup/drive-consent';
  static const backupDriveCreate = '$backup/drive-create';

  /// Khôi phục từ tệp, là route con của [base]: [backup] (đã có dữ liệu), [welcome] hoặc màn trạng thái.
  static String restoreFile(String base) => '$base/restore';

  /// Khôi phục từ Google Drive, là route con của [base] như [restoreFile].
  static String restoreDrive(String base) => '$base/restore-drive';

  /// Màn trạng thái CSDL (đang mở, chờ mở khóa máy, không mở được…): `/status/<DataStatus.name>`.
  static String status(DataStatus s) => '/status/${s.name}';
}

/// Màn gốc theo trạng thái phiên (giữ đúng bảng chọn màn của `main.dart` trước PR 5c).
String rootLocationFor(DataStatus status, SessionStage stage) => switch (status) {
  DataStatus.welcome => AppRoutes.welcome,
  DataStatus.ready => switch (stage) {
    SessionStage.welcome => AppRoutes.welcome,
    SessionStage.upgradeRequired => AppRoutes.upgradeConsent,
    SessionStage.onboardingBodyProfile => AppRoutes.bodyProfile,
    SessionStage.ready => AppRoutes.home,
  },
  final s => AppRoutes.status(s),
};

/// Route con `slot` của Thời gian biểu: Thêm giờ hay Sửa giờ theo tham số của [AppRoutes.timeSlotFor]; ViewModel tạo
/// trong builder (đọc repository từ provider). Test dựng route này dưới màn Thời gian biểu giả.
GoRoute timeSlotRoute() => GoRoute(
  path: 'slot',
  builder: (_, state) {
    final q = state.uri.queryParameters;
    return ChangeNotifierProvider(
      create: (context) => TimeSlotViewModel(
        schedules: context.read<ScheduleRepository>(),
        supplements: context.read<SupplementRepository>(),
        settings: context.read<SettingsRepository>(),
        pack: context.read<ReferencePack>(),
        originalTime: int.tryParse(q['time'] ?? ''),
        originalWeekdays: int.tryParse(q['weekdays'] ?? '') ?? allWeekdays,
        setId: int.tryParse(q['set'] ?? ''),
      ),
      builder: (context, _) => TimeSlotScreen(viewModel: context.read<TimeSlotViewModel>()),
    );
  },
);

/// Màn gốc ngoài màn chính (route cấp cao nhất khác `/`); màn trạng thái là `/status/<tên>`.
const _otherRoots = [AppRoutes.welcome, AppRoutes.upgradeConsent, AppRoutes.bodyProfile, '/status'];

/// [path] nằm trong nhánh của màn chính (`/` và route con của nó): mọi đường dẫn không thuộc màn gốc khác. Route con
/// mới của `/` tự thuộc nhánh, không phải ghi thêm ở đây (rà soát Flutter 08/12/2026, mục 3.5).
bool isHomeLocation(String path) =>
    path.startsWith('/') && !_otherRoots.any((r) => path == r || path.startsWith('$r/'));

/// [loc] là màn gốc [root] hoặc route con của nó.
bool _inBranch(String loc, String root) =>
    root == AppRoutes.home ? isHomeLocation(loc) : loc == root || loc.startsWith('$root/');

/// Màn Thêm lịch tập ([editing] null) hay Sửa lịch tập.
Widget _workoutPlanForm(WorkoutPlan? editing) => ChangeNotifierProvider(
  key: ValueKey(editing?.id),
  create: (context) => WorkoutPlanFormViewModel(
    plans: context.read<WorkoutPlanRepository>(),
    settings: context.read<SettingsRepository>(),
    pack: context.read<ReferencePack>(),
    editing: editing,
  ),
  builder: (context, _) => WorkoutPlanFormScreen(viewModel: context.read<WorkoutPlanFormViewModel>()),
);

/// ViewModel của tính năng Sao lưu, tạo trong builder của route (ADR 3).
/// Bảo vệ mã khôi phục ở màn tạo bản sao lưu (chặn chụp màn hình, chép nhạy cảm).
SecretScreenGuard _secretGuard(BuildContext context) {
  final privacy = context.read<ScreenPrivacyService>();
  return SecretScreenGuard(setSecure: privacy.setSecure, copy: privacy.copySensitive);
}

Widget _backup(Widget Function(BackupViewModel vm) screen) => ChangeNotifierProvider(
  create: (context) =>
      BackupViewModel(backup: context.read<BackupRepository>(), settings: context.read<SettingsRepository>()),
  builder: (context, _) => screen(context.read<BackupViewModel>()),
);

/// ViewModel của onboarding, tạo trong builder của route; [upgrade] cho luồng nâng cấp từ khung tạm.
Widget _onboarding(Widget Function(OnboardingViewModel vm) screen, {bool upgrade = false}) => ChangeNotifierProvider(
  create: (context) => OnboardingViewModel(
    onboarding: context.read<OnboardingRepository>(),
    backup: context.read<BackupRepository>(),
    settings: context.read<SettingsRepository>(),
    pack: context.read<ReferencePack>(),
    upgrade: upgrade,
  ),
  builder: (context, _) => screen(context.read<OnboardingViewModel>()),
);

/// Khôi phục từ tệp và từ Drive, gắn dưới màn mở nó; mở từ tab Tôi thì hỏi trước khi thay dữ liệu.
List<RouteBase> _restoreRoutes({required bool hasExistingData}) => [
  GoRoute(
    path: 'restore',
    builder: (context, _) => _backup(
      (vm) => RestoreBackupScreen(viewModel: vm, hasExistingData: hasExistingData, guard: _secretGuard(context)),
    ),
  ),
  GoRoute(
    path: 'restore-drive',
    builder: (context, _) => _backup(
      (vm) => RestoreDriveBackupScreen(viewModel: vm, hasExistingData: hasExistingData, guard: _secretGuard(context)),
    ),
  ),
];

/// Router của app. Phiên đổi (`refreshListenable`) thì tự chuyển màn gốc.
GoRouter buildAppRouter({required SessionRepository session, GlobalKey<NavigatorState>? navigatorKey}) {
  String target() => rootLocationFor(session.status, session.stage);
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: target(),
    refreshListenable: session,
    redirect: (_, state) {
      final t = target();
      return _inBranch(state.matchedLocation, t) ? null : t;
    },
    routes: [
      GoRoute(
        path: AppRoutes.home,
        // ViewModel tạo bằng ChangeNotifierProvider(create:): không tạo lại khi builder chạy lại, tự hủy khi rời cây.
        // Không hiệu ứng khi từ màn trạng thái (đang tải) vào màn chính (đặc tả audit-ux-2026-12, mục C); xem [RootPage].
        pageBuilder: (_, state) => RootPage(
          key: state.pageKey,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider(
                create: (context) => MeViewModel(
                  settings: context.read<SettingsRepository>(),
                  schedules: context.read<ScheduleRepository>(),
                  notifications: context.read<NotificationService>(),
                  journalDay: context.read<JournalDayRepository>(),
                  household: context.read<HouseholdRepository>(),
                  textScales: context.read<ValueListenable<TextScales>>(),
                ),
              ),
              ChangeNotifierProvider(
                create: (context) => SupplementsViewModel(
                  supplements: context.read<SupplementRepository>(),
                  schedules: context.read<ScheduleRepository>(),
                  settings: context.read<SettingsRepository>(),
                  journalDay: context.read<JournalDayRepository>(),
                  pack: context.read<ReferencePack>(),
                  household: context.read<HouseholdRepository>(),
                  dsld: context.read<DsldRepository>(),
                ),
              ),
              ChangeNotifierProvider(
                create: (context) => DiaryViewModel(
                  viewedDay: context.read<ViewedDayRepository>(),
                  journalDay: context.read<JournalDayRepository>(),
                  settings: context.read<SettingsRepository>(),
                  supplements: context.read<SupplementRepository>(),
                  food: context.read<FoodRepository>(),
                  pack: context.read<ReferencePack>(),
                ),
              ),
              ChangeNotifierProvider(
                create: (context) => TodayViewModel(
                  viewedDay: context.read<ViewedDayRepository>(),
                  journalDay: context.read<JournalDayRepository>(),
                  settings: context.read<SettingsRepository>(),
                  schedules: context.read<ScheduleRepository>(),
                  supplements: context.read<SupplementRepository>(),
                  doses: context.read<SupplementDoseRepository>(),
                  backup: context.read<BackupRepository>(),
                  notifications: context.read<NotificationService>(),
                  pack: context.read<ReferencePack>(),
                  foodDataCoverage: context.read<FoodDataCoverage>(),
                  waterSchedule: context.read<WaterScheduleRepository>(),
                  workoutPlans: context.read<WorkoutPlanRepository>(),
                  food: context.read<FoodRepository>(),
                ),
              ),
            ],
            builder: (context, _) => HomeScreen(
              ulAlertRequests: context.read<AppCoordinator?>()?.ulAlertRequests,
              supplementsRequests: context.read<AppCoordinator?>()?.supplementsRequests,
              todayViewModel: context.read<TodayViewModel>(),
              meViewModel: context.read<MeViewModel>(),
              diaryViewModel: context.read<DiaryViewModel>(),
              supplementsViewModel: context.read<SupplementsViewModel>(),
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: AppRoutes.diary.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => DiaryViewModel(
                viewedDay: context.read<ViewedDayRepository>(),
                journalDay: context.read<JournalDayRepository>(),
                settings: context.read<SettingsRepository>(),
                supplements: context.read<SupplementRepository>(),
                food: context.read<FoodRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => DiaryDayScreen(viewModel: context.read<DiaryViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.todayDoses.substring(1),
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => TodayDosesViewModel(
                schedules: context.read<ScheduleRepository>(),
                supplements: context.read<SupplementRepository>(),
                settings: context.read<SettingsRepository>(),
                journalDay: context.read<JournalDayRepository>(),
                doses: context.read<SupplementDoseRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => TodayDosesScreen(
                viewModel: context.read<TodayDosesViewModel>(),
                initialTime: int.tryParse(state.uri.queryParameters['at'] ?? ''),
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.timetable.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => TimetableViewModel(
                schedules: context.read<ScheduleRepository>(),
                supplements: context.read<SupplementRepository>(),
                settings: context.read<SettingsRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => TimetableScreen(viewModel: context.read<TimetableViewModel>()),
            ),
            routes: [timeSlotRoute()],
          ),
          GoRoute(
            path: AppRoutes.doseAdherence.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => DoseAdherenceViewModel(schedules: context.read<ScheduleRepository>()),
              builder: (context, _) => DoseAdherenceScreen(viewModel: context.read<DoseAdherenceViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.scheduleTotals.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => OwnScheduleTotalsViewModel(
                schedules: context.read<ScheduleRepository>(),
                supplements: context.read<SupplementRepository>(),
                settings: context.read<SettingsRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => ScheduleTotalsScreen(viewModel: context.read<OwnScheduleTotalsViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.waterSchedule.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => WaterScheduleViewModel(
                waterSchedule: context.read<WaterScheduleRepository>(),
                journalDay: context.read<JournalDayRepository>(),
                settings: context.read<SettingsRepository>(),
                pack: context.read<ReferencePack>(),
                notifications: context.read<NotificationService>(),
              ),
              builder: (context, _) => WaterScheduleScreen(viewModel: context.read<WaterScheduleViewModel>()),
            ),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, state) {
                  final replace = state.uri.queryParameters['replace'] == '1';
                  return ChangeNotifierProvider(
                    key: ValueKey(replace),
                    create: (context) => WaterCreateViewModel(
                      waterSchedule: context.read<WaterScheduleRepository>(),
                      settings: context.read<SettingsRepository>(),
                      replace: replace,
                    ),
                    builder: (context, _) => WaterCreateScreen(viewModel: context.read<WaterCreateViewModel>()),
                  );
                },
              ),
              GoRoute(
                path: 'slot',
                builder: (_, state) {
                  final editing = state.extra is WaterSlot ? state.extra! as WaterSlot : null;
                  return ChangeNotifierProvider(
                    key: ValueKey(editing?.id),
                    create: (context) =>
                        WaterSlotViewModel(waterSchedule: context.read<WaterScheduleRepository>(), editing: editing),
                    builder: (context, _) => WaterSlotScreen(viewModel: context.read<WaterSlotViewModel>()),
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.activity.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => ActivityWeeklyViewModel(
                journalDay: context.read<JournalDayRepository>(),
                settings: context.read<SettingsRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => ActivityWeeklyScreen(viewModel: context.read<ActivityWeeklyViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.unmarkedDoses.substring(1),
            builder: (_, state) {
              final productId = int.tryParse(state.uri.queryParameters['product'] ?? '');
              final day = state.uri.queryParameters['day'];
              return ChangeNotifierProvider(
                key: ValueKey((productId, day)),
                create: (context) => UnmarkedDosesViewModel(
                  schedules: context.read<ScheduleRepository>(),
                  supplements: context.read<SupplementRepository>(),
                  journalDay: context.read<JournalDayRepository>(),
                  doses: context.read<SupplementDoseRepository>(),
                  pack: context.read<ReferencePack>(),
                  productId: productId,
                  day: day,
                ),
                builder: (context, _) => UnmarkedDosesScreen(viewModel: context.read<UnmarkedDosesViewModel>()),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.addProduct.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => ScanProductViewModel(
                supplements: context.read<SupplementRepository>(),
                dsld: context.read<DsldRepository>(),
                settings: context.read<SettingsRepository>(),
                ocr: context.read<OcrService>(),
                barcode: context.read<BarcodeService>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) {
                final barcode = context.read<BarcodeService>();
                return ScanProductScreen(
                  viewModel: context.read<ScanProductViewModel>(),
                  livePreview: barcode.hasLivePreview ? barcode.buildLivePreview : null,
                );
              },
            ),
          ),
          GoRoute(
            path: AppRoutes.logWater.substring(1),
            builder: (_, state) {
              final editing = state.extra is WaterRecord ? state.extra! as WaterRecord : null;
              return ChangeNotifierProvider(
                key: ValueKey(editing?.id),
                create: (context) => WaterLogViewModel(
                  journalDay: context.read<JournalDayRepository>(),
                  viewedDay: context.read<ViewedDayRepository>(),
                  editing: editing,
                ),
                builder: (context, _) => WaterLogScreen(viewModel: context.read<WaterLogViewModel>()),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.logWorkout.substring(1),
            builder: (_, state) {
              final editing = state.extra is WorkoutRecord ? state.extra! as WorkoutRecord : null;
              return ChangeNotifierProvider(
                key: ValueKey(editing?.id),
                create: (context) => WorkoutLogViewModel(
                  journalDay: context.read<JournalDayRepository>(),
                  activities: context.read<ActivityRepository>(),
                  viewedDay: context.read<ViewedDayRepository>(),
                  settings: context.read<SettingsRepository>(),
                  pack: context.read<ReferencePack>(),
                  plans: context.read<WorkoutPlanRepository>(),
                  editing: editing,
                ),
                builder: (context, _) => WorkoutLogScreen(viewModel: context.read<WorkoutLogViewModel>()),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.workoutPlans.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => WorkoutPlansViewModel(
                plans: context.read<WorkoutPlanRepository>(),
                settings: context.read<SettingsRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => WorkoutPlansScreen(viewModel: context.read<WorkoutPlansViewModel>()),
            ),
            routes: [
              GoRoute(path: 'add', builder: (_, _) => _workoutPlanForm(null)),
              GoRoute(
                path: 'edit',
                builder: (_, state) =>
                    _workoutPlanForm(state.extra is WorkoutPlan ? state.extra! as WorkoutPlan : null),
              ),
              GoRoute(
                path: 'pick-activity',
                builder: (_, _) => ChangeNotifierProvider(
                  create: (context) => WorkoutLogViewModel(
                    journalDay: context.read<JournalDayRepository>(),
                    activities: context.read<ActivityRepository>(),
                    viewedDay: context.read<ViewedDayRepository>(),
                    settings: context.read<SettingsRepository>(),
                    pack: context.read<ReferencePack>(),
                    pickOnly: true,
                  ),
                  builder: (context, _) => WorkoutLogScreen(viewModel: context.read<WorkoutLogViewModel>()),
                ),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.logSupplement.substring(1),
            builder: (_, state) {
              final dose = state.extra is DoseEntry ? state.extra! as DoseEntry : null;
              final prefill = state.extra is DosePrefill ? state.extra! as DosePrefill : null;
              final productId = int.tryParse(state.uri.queryParameters['product'] ?? '');
              return ChangeNotifierProvider(
                key: ValueKey((dose?.id, productId, prefill)),
                create: (context) => SupplementDoseViewModel(
                  supplements: context.read<SupplementRepository>(),
                  doses: context.read<SupplementDoseRepository>(),
                  journalDay: context.read<JournalDayRepository>(),
                  viewedDay: context.read<ViewedDayRepository>(),
                  schedules: context.read<ScheduleRepository>(),
                  settings: context.read<SettingsRepository>(),
                  pack: context.read<ReferencePack>(),
                  initialProductId: productId,
                  existing: dose,
                  prefill: prefill,
                ),
                builder: (context, _) => SupplementDoseScreen(viewModel: context.read<SupplementDoseViewModel>()),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.archivedProducts.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => ArchivedProductsViewModel(supplements: context.read<SupplementRepository>()),
              builder: (context, _) => ArchivedProductsScreen(viewModel: context.read<ArchivedProductsViewModel>()),
            ),
          ),
          GoRoute(
            path: 'product/:id',
            // Mã không phải số (đường dẫn sai): về màn gốc thay vì ném lỗi khi dựng (rà soát sâu 09/12/2026, P2-9). Màn
            // con `boxes` cũng qua bước này.
            redirect: (_, state) => int.tryParse(state.pathParameters['id'] ?? '') == null ? AppRoutes.home : null,
            builder: (_, state) {
              final id = int.parse(state.pathParameters['id']!);
              // Gắn khóa theo mã: đổi sản phẩm mà màn vẫn ở chỗ cũ trong cây thì tạo ViewModel mới.
              return ChangeNotifierProvider(
                key: ValueKey(id),
                create: (context) => ProductDetailViewModel(
                  productId: id,
                  supplements: context.read<SupplementRepository>(),
                  schedules: context.read<ScheduleRepository>(),
                  settings: context.read<SettingsRepository>(),
                  dsld: context.read<DsldRepository>(),
                  pack: context.read<ReferencePack>(),
                  household: context.read<HouseholdRepository>(),
                  speech: context.read<SpeechOutputService>(),
                ),
                builder: (context, _) => ProductDetailScreen(viewModel: context.read<ProductDetailViewModel>()),
              );
            },
            routes: [
              GoRoute(
                path: 'boxes',
                builder: (_, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  return ChangeNotifierProvider(
                    key: ValueKey(id),
                    create: (context) =>
                        ProductBoxesViewModel(supplements: context.read<SupplementRepository>(), productId: id),
                    builder: (context, _) => ProductBoxesScreen(viewModel: context.read<ProductBoxesViewModel>()),
                  );
                },
              ),
              GoRoute(
                path: 'add-box',
                builder: (_, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  return ChangeNotifierProvider(
                    key: ValueKey(id),
                    create: (context) =>
                        ProductBoxesViewModel(supplements: context.read<SupplementRepository>(), productId: id),
                    builder: (context, _) => ProductBoxAddScreen(viewModel: context.read<ProductBoxesViewModel>()),
                  );
                },
              ),
              GoRoute(
                path: 'finished-boxes',
                builder: (_, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  return ChangeNotifierProvider(
                    key: ValueKey(id),
                    create: (context) =>
                        FinishedBoxesViewModel(supplements: context.read<SupplementRepository>(), productId: id),
                    builder: (context, _) => FinishedBoxesScreen(viewModel: context.read<FinishedBoxesViewModel>()),
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: 'nutrient/:id',
            builder: (context, state) {
              // Cờ vượt giới hạn của retinol, axit folic mang mã giới hạn; mở màn của chất mẹ (vitamin A, folate) vì
              // hai mã này không có màn riêng (rà soát dinh dưỡng thể thao 11/12/2026, mục 2).
              final raw = state.pathParameters['id']!;
              final id =
                  context.read<ReferencePack>().nutrients.values.where((d) => d.ulKey == raw).firstOrNull?.id ?? raw;
              return ChangeNotifierProvider(
                key: ValueKey(id),
                create: (context) => NutrientDetailViewModel(
                  nutrientId: id,
                  settings: context.read<SettingsRepository>(),
                  journalDay: context.read<JournalDayRepository>(),
                  viewedDay: context.read<ViewedDayRepository>(),
                  pack: context.read<ReferencePack>(),
                  supplements: context.read<SupplementRepository>(),
                  foodDataCoverage: context.read<FoodDataCoverage>(),
                ),
                builder: (context, _) => NutrientDetailScreen(
                  viewModel: context.read<NutrientDetailViewModel>(),
                  openUrl: context.read<WebLinkService>().open,
                  initialMode: switch (state.uri.queryParameters['mode']) {
                    '7d' => NutrientDetailMode.sevenDays,
                    '30d' => NutrientDetailMode.thirtyDays,
                    _ => NutrientDetailMode.day,
                  },
                ),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.addFood.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => AddFoodViewModel(
                food: context.read<FoodRepository>(),
                settings: context.read<SettingsRepository>(),
                viewedDay: context.read<ViewedDayRepository>(),
                journalDay: context.read<JournalDayRepository>(),
                pack: context.read<ReferencePack>(),
                speech: context.read<SpeechInputService>(),
              ),
              builder: (context, _) => AddFoodScreen(viewModel: context.read<AddFoodViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.profile.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => ProfileViewModel(
                settings: context.read<SettingsRepository>(),
                journalDay: context.read<JournalDayRepository>(),
                onboarding: context.read<OnboardingRepository>(),
                pack: context.read<ReferencePack>(),
              ),
              builder: (context, _) => ProfileScreen(viewModel: context.read<ProfileViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.displaySettings.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => MeViewModel(
                settings: context.read<SettingsRepository>(),
                schedules: context.read<ScheduleRepository>(),
                notifications: context.read<NotificationService>(),
                journalDay: context.read<JournalDayRepository>(),
              ),
              builder: (context, _) => DisplaySettingsScreen(viewModel: context.read<MeViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.household.substring(1),
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => HouseholdViewModel(
                household: context.read<HouseholdRepository>(),
                supplements: context.read<SupplementRepository>(),
                pack: context.read<ReferencePack>(),
                initialMemberId: int.tryParse(state.uri.queryParameters['member'] ?? ''),
              ),
              builder: (context, _) => HouseholdScreen(viewModel: context.read<HouseholdViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.householdAdd.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => MemberFormViewModel(household: context.read<HouseholdRepository>()),
              builder: (context, _) => MemberFormScreen(viewModel: context.read<MemberFormViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.householdEdit(0).split('?').first.substring(1),
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => MemberFormViewModel(
                household: context.read<HouseholdRepository>(),
                memberId: int.tryParse(state.uri.queryParameters['id'] ?? ''),
              ),
              builder: (context, _) => MemberFormScreen(viewModel: context.read<MemberFormViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.householdTimetable.substring(1),
            redirect: (_, state) =>
                int.tryParse(state.uri.queryParameters['id'] ?? '') == null ? AppRoutes.household : null,
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => HouseholdTimetableViewModel(
                household: context.read<HouseholdRepository>(),
                supplements: context.read<SupplementRepository>(),
                pack: context.read<ReferencePack>(),
                memberId: int.parse(state.uri.queryParameters['id']!),
              ),
              builder: (context, _) => HouseholdTimetableScreen(viewModel: context.read<HouseholdTimetableViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.householdTotals.substring(1),
            redirect: (_, state) =>
                int.tryParse(state.uri.queryParameters['id'] ?? '') == null ? AppRoutes.household : null,
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => MemberScheduleTotalsViewModel(
                household: context.read<HouseholdRepository>(),
                supplements: context.read<SupplementRepository>(),
                pack: context.read<ReferencePack>(),
                memberId: int.parse(state.uri.queryParameters['id']!),
              ),
              builder: (context, _) => ScheduleTotalsScreen(viewModel: context.read<MemberScheduleTotalsViewModel>()),
            ),
          ),
          GoRoute(
            path: AppRoutes.householdSlot.substring(1),
            redirect: (_, state) => state.extra is HouseholdMember ? null : AppRoutes.household,
            builder: (_, state) {
              final q = state.uri.queryParameters;
              final member = state.extra! as HouseholdMember;
              return ChangeNotifierProvider(
                create: (context) => TimeSlotViewModel(
                  schedules: context.read<MemberScheduleRepositories>().of(member.id),
                  supplements: context.read<SupplementRepository>(),
                  settings: context.read<SettingsRepository>(),
                  pack: context.read<ReferencePack>(),
                  originalTime: int.tryParse(q['time'] ?? ''),
                  originalWeekdays: int.tryParse(q['weekdays'] ?? '') ?? allWeekdays,
                  setId: member.setId,
                  member: member,
                ),
                builder: (context, _) => TimeSlotScreen(viewModel: context.read<TimeSlotViewModel>()),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.dayTimes.substring(1),
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => DayTimesViewModel(settings: context.read<SettingsRepository>()),
              builder: (context, _) => DayTimesScreen(
                viewModel: context.read<DayTimesViewModel>(),
                onboardingFlow: state.uri.queryParameters['confirm'] == '1',
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.reminders.substring(1),
            builder: (_, state) => ChangeNotifierProvider(
              create: (context) => NotificationSettingsViewModel(
                settings: context.read<SettingsRepository>(),
                notifications: context.read<NotificationService>(),
                waterSchedule: context.read<WaterScheduleRepository>(),
                speech: context.read<SpeechOutputService>(),
              ),
              builder: (context, _) => NotificationSettingsScreen(
                viewModel: context.read<NotificationSettingsViewModel>(),
                firstSetupFlow: state.uri.queryParameters['first'] == '1',
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.privacy.substring(1),
            builder: (_, _) => ChangeNotifierProvider(
              create: (context) => PrivacyViewModel(
                settings: context.read<SettingsRepository>(),
                backup: context.read<BackupRepository>(),
                onboarding: context.read<OnboardingRepository>(),
                errorLog: context.read<ErrorLogRepository>(),
              ),
              builder: (context, _) => PrivacyScreen(viewModel: context.read<PrivacyViewModel>()),
            ),
            routes: [
              GoRoute(
                path: 'report',
                builder: (_, _) => ChangeNotifierProvider(
                  create: (context) => ReportExportViewModel(
                    repository: context.read<ReportExportRepository>(),
                    pack: context.read<ReferencePack>(),
                  ),
                  builder: (context, _) => ReportExportScreen(viewModel: context.read<ReportExportViewModel>()),
                ),
              ),
              GoRoute(path: 'policy', builder: (_, _) => const PrivacyPolicyScreen()),
            ],
          ),
          GoRoute(
            path: 'me/sources',
            builder: (context, state) => SourcesScreen(
              pack: context.read<ReferencePack>(),
              highlightRuleId: state.uri.queryParameters['rule'],
              openUrl: context.read<WebLinkService>().open,
            ),
          ),
          GoRoute(
            path: AppRoutes.backup.substring(1),
            builder: (_, _) => _backup((vm) => BackupRestoreScreen(viewModel: vm)),
            routes: [
              GoRoute(
                path: 'create',
                builder: (context, _) =>
                    _backup((vm) => CreateBackupScreen(viewModel: vm, guard: _secretGuard(context))),
              ),
              GoRoute(
                path: 'drive-consent',
                builder: (_, _) => _backup((vm) => DriveConsentScreen(viewModel: vm)),
              ),
              GoRoute(
                path: 'drive-create',
                builder: (context, _) =>
                    _backup((vm) => CreateDriveBackupScreen(viewModel: vm, guard: _secretGuard(context))),
              ),
              ..._restoreRoutes(hasExistingData: true),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, _) => _onboarding((vm) => OnboardingFlow(viewModel: vm)),
        routes: [
          ..._restoreRoutes(hasExistingData: false),
          GoRoute(path: 'privacy-policy', builder: (_, _) => const PrivacyPolicyScreen()),
        ],
      ),
      GoRoute(
        path: AppRoutes.upgradeConsent,
        builder: (_, _) => _onboarding((vm) => UpgradeConsentFlow(viewModel: vm), upgrade: true),
        routes: [GoRoute(path: 'privacy-policy', builder: (_, _) => const PrivacyPolicyScreen())],
      ),
      GoRoute(
        path: AppRoutes.bodyProfile,
        builder: (_, _) => _onboarding((vm) => OnboardingBodyProfileScreen(viewModel: vm)),
      ),
      GoRoute(
        path: '/status/:status',
        pageBuilder: (_, state) => RootPage(
          key: state.pageKey,
          child: ChangeNotifierProvider(
            create: (context) => DataStatusViewModel(
              status: DataStatus.values.byName(state.pathParameters['status']!),
              onboarding: context.read<OnboardingRepository>(),
              backup: context.read<BackupRepository>(),
            ),
            builder: (context, _) => DataStatusScreen(viewModel: context.read<DataStatusViewModel>()),
          ),
        ),
        routes: _restoreRoutes(hasExistingData: false),
      ),
    ],
  );
}

/// Bảng xác nhận "Đã uống" khi chạm nút trên thông báo lúc app đang mở (đặc tả schedule-reminders): mở trên navigator
/// của [router], ViewModel lấy phụ thuộc từ provider. false khi chưa có navigator (bên gọi mở Lần uống hôm nay).
///
/// Ở tầng điều hướng để `AppCoordinator` không import widget của tính năng (rà soát Flutter 08/12/2026, mục 8).
Future<bool> presentReminderConfirm(
  GoRouter router, {
  required int timeOfDay,
  required List<int> scheduleIds,
  required String? day,
}) async {
  final ctx = router.routerDelegate.navigatorKey.currentContext;
  if (ctx == null || !ctx.mounted) return false;
  final vm = ReminderConfirmViewModel(
    schedules: ctx.read<ScheduleRepository>(),
    supplements: ctx.read<SupplementRepository>(),
    journalDay: ctx.read<JournalDayRepository>(),
    doses: ctx.read<SupplementDoseRepository>(),
    pack: ctx.read<ReferencePack>(),
    timeOfDay: timeOfDay,
    scheduleIds: scheduleIds,
    day: day,
  );
  try {
    await showReminderConfirmSheet(ctx, vm);
  } finally {
    vm.dispose();
  }
  return true;
}
