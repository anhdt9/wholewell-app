/// Helper duy nhất để dựng app và màn hình trong test (docs/refactor-plan.md, mục 3.6).
///
/// Mọi test tạo phụ thuộc của app bằng [testApp] và dựng màn bằng [pumpApp] / [wrapApp] / [pumpWholeWellApp]; không
/// test nào tự gọi `AppBootstrap.withJournal`. Ghi và đọc nhật ký để dựng trạng thái qua `test_journal.dart`.
/// Khi đổi kiến trúc (provider, go_router, ViewModel) chỉ sửa tệp này.
library;

import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:food_library/food_library.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/domain/models/food_data_coverage.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:wholewell/config/app_coordinator.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/config/dependencies.dart';
import 'package:wholewell/main.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/services/backup_file_service.dart';
import 'package:wholewell/data/services/drive/drive_backup_files.dart';
import 'package:wholewell/data/services/drive/drive_pending_delete_store.dart';
import 'package:wholewell/data/services/drive/google_auth.dart';
import 'package:wholewell/data/services/error_log.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/data/services/ocr_service.dart';
import 'package:wholewell/data/services/notification_service.dart';
import 'package:wholewell/ui/diary/view_models/diary_view_model.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/edit_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/food_portion_view_model.dart';
import 'package:wholewell/ui/food/view_models/label_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';
import 'package:wholewell/ui/food/widgets/food_portion_screen.dart';
import 'package:wholewell/ui/food/widgets/label_food_screen.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';
import 'package:wholewell/ui/log/view_models/water_log_view_model.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';
import 'package:wholewell/ui/nutrient/view_models/nutrient_detail_view_model.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';
import 'package:wholewell/ui/me/view_models/profile_view_model.dart';
import 'package:wholewell/ui/me/widgets/notification_settings_screen.dart';
import 'package:wholewell/ui/me/widgets/profile_screen.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/today_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';
import 'package:wholewell/ui/schedule/widgets/today_doses_screen.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/scan_product_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';
import 'package:wholewell/ui/supplements/widgets/scan_product_screen.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/onboarding/view_models/onboarding_view_model.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import 'a11y_exceptions.dart';

export 'package:wholewell/data/services/backup_file_service.dart';
export 'package:wholewell/data/services/drive/drive_backup_files.dart';
export 'package:wholewell/data/services/drive/drive_pending_delete_store.dart';
export 'package:wholewell/data/services/drive/google_auth.dart';
export 'package:wholewell/data/services/ocr_service.dart';
export 'package:wholewell/data/services/notification_service.dart';
export 'package:wholewell/data/repositories/session_repository.dart'
    show DataStatus, SessionStage, khungTamConsentVersion;

export 'test_journal.dart';

ReferencePack? _defaultPack;

/// Gói dữ liệu đi kèm app (`assets/reference_pack.json`), đọc một lần.
ReferencePack get testPack =>
    _defaultPack ??= ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

/// Phụ thuộc của app dùng nhật ký có sẵn (mặc định CSDL drift thật trong bộ nhớ, cùng mã truy vấn với bản trên máy) và
/// bản giả cho mọi phần nền tảng.
AppBootstrap testApp({
  ReferencePack? pack,
  JournalRepository? repo,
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
  FoodDataCoverage foodDataCoverage = FoodDataCoverage.none,
}) => AppBootstrap.withJournal(
  pack: pack ?? testPack,
  journal: repo ?? memoryJournalRepository(),
  foodDataCoverage: foodDataCoverage,
  foodLibrary: foodLibrary,
  openFoodLibrary: openFoodLibrary,
  dsldLibrary: dsldLibrary,
  ocr: ocr,
  barcodeService: barcodeService,
  notifications: notifications,
  backupFiles: backupFiles,
  googleAuth: googleAuth,
  driveBackupFiles: driveBackupFiles,
  drivePendingDeleteStore: drivePendingDeleteStore,
  errorLog: errorLog,
);

/// Phụ thuộc của app với CSDL mã hóa thật mở bằng [opener] (phiên bắt đầu ở trạng thái đang mở), bản giả cho phần
/// nền tảng còn lại.
AppBootstrap testAppWithOpener(
  DbOpener opener, {
  ReferencePack? pack,
  Future<FoodLibraryRepository> Function()? openFoodLibrary,
  NotificationService? notifications,
  BackupFileService? backupFiles,
  GoogleAuth? googleAuth,
  DriveBackupFiles? driveBackupFiles,
  DrivePendingDeleteStore? drivePendingDeleteStore,
}) => AppBootstrap(
  pack: pack ?? testPack,
  journalDb: DriftJournalDbService(opener),
  openFoodLibrary: openFoodLibrary,
  ocr: FakeOcrService(),
  barcodeService: FakeBarcodeService(),
  notifications: notifications ?? FakeNotificationService(),
  backupFiles: backupFiles ?? FakeBackupFileService(),
  googleAuth: googleAuth ?? FakeGoogleAuth(),
  driveBackupFiles: driveBackupFiles ?? FakeDriveBackupFiles(),
  drivePendingDeleteStore: drivePendingDeleteStore ?? InMemoryDrivePendingDeleteStore(),
);

/// Bọc [home] trong app với theme WholeWell (sáng hoặc tối) và cỡ chữ [textScale].
Widget wrapApp(AppBootstrap state, Widget home, {Brightness brightness = Brightness.light, double textScale = 1.0}) {
  return AppDependencies(
    app: state,
    child: MaterialApp(
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      theme: buildWholeWellTheme(Brightness.light),
      darkTheme: buildWholeWellTheme(Brightness.dark),
      themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

/// Dựng [home] bằng [wrapApp]. Với [settle] (mặc định) chờ hết hoạt ảnh rồi kiểm trợ năng
/// ([expectA11yGuidelines]) cho màn đang hiện.
Future<void> pumpApp(
  WidgetTester tester,
  AppBootstrap state,
  Widget home, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  bool settle = true,
}) async {
  await tester.pumpWidget(wrapApp(state, home, brightness: brightness, textScale: textScale));
  if (!settle) return;
  await tester.pumpAndSettle();
  await expectA11yGuidelines(tester);
}

/// Dựng một màn đã chuyển sang MVVM (nhận ViewModel qua constructor, không cần cả app): theme, `locale: vi`.
/// Với [settle] (mặc định) chờ hết hoạt ảnh rồi kiểm trợ năng.
Future<void> pumpScreen(WidgetTester tester, Widget home, {bool settle = true}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      theme: buildWholeWellTheme(Brightness.light),
      home: home,
    ),
  );
  if (!settle) return;
  await tester.pumpAndSettle();
  await expectA11yGuidelines(tester);
}

/// Như [pumpScreen], nhưng [home] là màn ở [path] trong một GoRouter, kèm các route con thật của app ([children], vd.
/// `timeSlotRoute()`) và [providers] cho builder của các route đó (thường là bản giả repository của test).
Future<void> pumpRoutedScreen(
  WidgetTester tester, {
  required String path,
  required Widget home,
  required List<SingleChildWidget> providers,
  List<RouteBase> children = const [],
  List<RouteBase> otherRoutes = const [],
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  bool settle = true,
}) async {
  final router = GoRouter(
    initialLocation: path,
    routes: [
      GoRoute(path: path, builder: (_, _) => home, routes: children),
      ...otherRoutes,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: providers,
      child: MaterialApp.router(
        locale: appLocale,
        supportedLocales: appSupportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: buildWholeWellTheme(Brightness.light),
        darkTheme: buildWholeWellTheme(Brightness.dark),
        themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
    ),
  );
  if (!settle) return;
  await tester.pumpAndSettle();
  await expectA11yGuidelines(tester);
}

/// Route giả ở [path] tự đóng ngay với kết quả [result] (vd. màn mời bật nhắc giờ, người dùng chọn "Để sau").
GoRoute autoCloseRoute(String path, {Object? result}) => GoRoute(
  path: path,
  builder: (context, _) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) Navigator.of(context).pop(result);
    });
    return const SizedBox.shrink();
  },
);

/// Dựng cả app như khi chạy thật (màn gốc do trạng thái phiên quyết định).
Future<void> pumpWholeWellApp(WidgetTester tester, AppBootstrap state, {double? textScale}) => tester.pumpWidget(
  textScale == null
      ? WholeWellApp(app: state)
      // Giữ kích thước màn thật; chỉ đổi cỡ chữ (bảng đáy cao theo nửa màn).
      : Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: WholeWellApp(app: state),
          ),
        ),
);

/// ViewModel của tab Tôi đọc repository của [state] (như builder của route `/`); tự hủy sau test.
MeViewModel testMeViewModel(AppBootstrap state) {
  final vm = MeViewModel(
    settings: state.settingsRepository,
    schedules: state.scheduleRepository,
    notifications: state.notifications,
    journalDay: state.journalDayRepository,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// ViewModel của onboarding đọc repository của [state] (như builder của route); tự hủy sau test.
OnboardingViewModel testOnboardingViewModel(AppBootstrap state, {bool upgrade = false}) {
  final vm = OnboardingViewModel(
    onboarding: state.onboardingRepository,
    backup: state.backupRepository,
    settings: state.settingsRepository,
    pack: state.pack,
    upgrade: upgrade,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// ViewModel của Nhật ký ngày đọc repository của [state] (như builder của route `/`); tự hủy sau test.
DiaryViewModel testDiaryViewModel(AppBootstrap state) {
  final vm = DiaryViewModel(
    viewedDay: state.viewedDay,
    journalDay: state.journalDayRepository,
    settings: state.settingsRepository,
    food: state.foodRepository,
    supplements: state.supplementRepository,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// ViewModel của màn Ghi món đọc repository của [state] (như builder của route `/add-food`); tự hủy sau test.
AddFoodViewModel testAddFoodViewModel(AppBootstrap state) {
  final vm = AddFoodViewModel(
    food: state.foodRepository,
    settings: state.settingsRepository,
    viewedDay: state.viewedDay,
    journalDay: state.journalDayRepository,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Màn Chọn khẩu phần cho món thư viện ([food]) hoặc món đã lưu ([custom]), ViewModel đọc repository của [state].
FoodPortionScreen testPortionScreen(
  AppBootstrap state, {
  FoodDetail? food,
  CustomFood? custom,
  required Meal initialMeal,
  required DateTime initialAt,
}) {
  final vm = custom != null
      ? FoodPortionViewModel.custom(
          food: state.foodRepository,
          settings: state.settingsRepository,
          pack: state.pack,
          custom: custom,
          meal: initialMeal,
          at: initialAt,
        )
      : FoodPortionViewModel.library(
          food: state.foodRepository,
          settings: state.settingsRepository,
          pack: state.pack,
          detail: food!,
          meal: initialMeal,
          at: initialAt,
        );
  addTearDown(vm.dispose);
  return FoodPortionScreen(viewModel: vm);
}

/// Màn Nhập theo nhãn, ViewModel đọc repository của [state].
LabelFoodScreen testLabelFoodScreen(AppBootstrap state, {required Meal initialMeal, String? initialName}) {
  final vm = LabelFoodViewModel(
    food: state.foodRepository,
    settings: state.settingsRepository,
    viewedDay: state.viewedDay,
    pack: state.pack,
    initialMeal: initialMeal,
    initialName: initialName,
  );
  addTearDown(vm.dispose);
  return LabelFoodScreen(viewModel: vm);
}

/// Màn Lần uống hôm nay, ViewModel đọc repository của [state]; [now] thay giờ hiện tại.
TodayDosesScreen testTodayDosesScreen(AppBootstrap state, {DateTime? now}) {
  final vm = TodayDosesViewModel(
    schedules: state.scheduleRepository,
    supplements: state.supplementRepository,
    settings: state.settingsRepository,
    journalDay: state.journalDayRepository,
    doses: state.supplementDoseRepository,
    pack: state.pack,
    now: now == null ? null : () => now,
  );
  addTearDown(vm.dispose);
  return TodayDosesScreen(viewModel: vm);
}

/// Màn Đặt lịch, ViewModel đọc repository của [state].
EditScheduleScreen testEditScheduleScreen(AppBootstrap state, Product product, {Schedule? existing}) {
  final vm = EditScheduleViewModel(
    schedules: state.scheduleRepository,
    supplements: state.supplementRepository,
    settings: state.settingsRepository,
    pack: state.pack,
    product: product,
    existing: existing,
  );
  addTearDown(vm.dispose);
  return EditScheduleScreen(viewModel: vm);
}

/// Màn Sửa món, ViewModel đọc repository của [state].
EditFoodScreen testEditFoodScreen(AppBootstrap state, FoodEntry entry) {
  final vm = EditFoodViewModel(
    food: state.foodRepository,
    settings: state.settingsRepository,
    journalDay: state.journalDayRepository,
    entry: entry,
  );
  addTearDown(vm.dispose);
  return EditFoodScreen(viewModel: vm);
}

/// ViewModel của tab Hôm nay, đọc repository của [state]; tự hủy sau test.
TodayViewModel testTodayViewModel(AppBootstrap state) {
  final vm = TodayViewModel(
    viewedDay: state.viewedDay,
    journalDay: state.journalDayRepository,
    settings: state.settingsRepository,
    schedules: state.scheduleRepository,
    supplements: state.supplementRepository,
    doses: state.supplementDoseRepository,
    backup: state.backupRepository,
    notifications: state.notifications,
    pack: state.pack,
    foodDataCoverage: state.foodDataCoverage,
    workoutPlans: state.workoutPlanRepository,
    food: state.foodRepository,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Tab Hôm nay trong một `Scaffold` (như trong màn chính).
Widget testTodayScreen(AppBootstrap state) => Scaffold(body: TodayScreen(viewModel: testTodayViewModel(state)));

/// Màn chính với ViewModel của các tab đã chuyển sang MVVM.
HomeScreen testHomeScreen(
  AppBootstrap state, {
  Listenable? ulAlertRequests,
  ValueListenable<SupplementsRequest>? supplementsRequests,
}) => HomeScreen(
  todayViewModel: testTodayViewModel(state),
  meViewModel: testMeViewModel(state),
  diaryViewModel: testDiaryViewModel(state),
  supplementsViewModel: testSupplementsViewModel(state),
  ulAlertRequests: ulAlertRequests,
  supplementsRequests: supplementsRequests,
);

/// Lấy giá trị của `Result` trong test (hỏng ngay nếu là lỗi).
extension OkValue<T> on Future<Result<T>> {
  Future<T> get ok async => switch (await this) {
    Ok(:final value) => value,
    Err(:final error) => throw StateError('Result lỗi: $error'),
  };
}

/// Màn Chi tiết chất [nutrientId], ViewModel đọc repository của [state]; tự hủy sau test.
NutrientDetailScreen testNutrientDetailScreen(AppBootstrap state, String nutrientId) {
  final vm = NutrientDetailViewModel(
    nutrientId: nutrientId,
    settings: state.settingsRepository,
    journalDay: state.journalDayRepository,
    viewedDay: state.viewedDay,
    pack: state.pack,
    supplements: state.supplementRepository,
    foodDataCoverage: state.foodDataCoverage,
  );
  addTearDown(vm.dispose);
  return NutrientDetailScreen(viewModel: vm);
}

/// Màn Hồ sơ, ViewModel đọc repository của [state]; tự hủy sau test.
ProfileScreen testProfileScreen(AppBootstrap state) {
  final vm = ProfileViewModel(
    settings: state.settingsRepository,
    journalDay: state.journalDayRepository,
    onboarding: state.onboardingRepository,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return ProfileScreen(viewModel: vm);
}

/// Màn Nhắc giờ, ViewModel đọc repository và bộ nhắc giờ của [state]; tự hủy sau test.
NotificationSettingsScreen testNotificationSettingsScreen(AppBootstrap state) {
  final vm = NotificationSettingsViewModel(settings: state.settingsRepository, notifications: state.notifications);
  addTearDown(vm.dispose);
  return NotificationSettingsScreen(viewModel: vm);
}

/// Màn Ghi nước, ViewModel đọc repository của [state]; tự hủy sau test.
WaterLogScreen testWaterLogScreen(AppBootstrap state) {
  final vm = WaterLogViewModel(journalDay: state.journalDayRepository, viewedDay: state.viewedDay);
  addTearDown(vm.dispose);
  return WaterLogScreen(viewModel: vm);
}

/// Màn Thêm buổi tập (có [editing] thì là màn Sửa), ViewModel đọc repository của [state]; tự hủy sau test.
WorkoutLogScreen testWorkoutLogScreen(AppBootstrap state, {WorkoutRecord? editing}) {
  final vm = WorkoutLogViewModel(
    journalDay: state.journalDayRepository,
    activities: state.activityRepository,
    viewedDay: state.viewedDay,
    settings: state.settingsRepository,
    pack: state.pack,
    editing: editing,
  );
  addTearDown(vm.dispose);
  return WorkoutLogScreen(viewModel: vm);
}

/// Màn Thêm sản phẩm, ViewModel đọc repository và dịch vụ của [state]; tự hủy sau test.
ScanProductScreen testScanProductScreen(AppBootstrap state) {
  final vm = ScanProductViewModel(
    supplements: state.supplementRepository,
    dsld: state.dsldRepository,
    settings: state.settingsRepository,
    ocr: state.ocr,
    barcode: state.barcodeService,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return ScanProductScreen(viewModel: vm);
}

/// Màn Xác nhận thành phần với [lines]; [onConfirmed] mặc định không làm gì. Tự hủy sau test.
ConfirmIngredientsScreen testConfirmIngredientsScreen(
  AppBootstrap state,
  List<EditableIngredient> lines, {
  bool fromDsld = false,
  Future<void> Function(BuildContext ctx, List<IngredientDraft> drafts)? onConfirmed,
}) {
  final vm = ConfirmIngredientsViewModel(
    settings: state.settingsRepository,
    pack: state.pack,
    initialLines: lines,
    fromDsld: fromDsld,
  );
  addTearDown(vm.dispose);
  return ConfirmIngredientsScreen(viewModel: vm, onConfirmed: onConfirmed ?? (_, _) async {});
}

/// Màn Thông tin sản phẩm cho sản phẩm mới (tên [name]), ViewModel đọc repository của [state].
ProductInfoScreen testProductInfoScreen(AppBootstrap state, {String? name}) {
  final vm = ProductInfoViewModel(
    supplements: state.supplementRepository,
    initialName: name,
    initialUnitsPerServing: 1,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return ProductInfoScreen(viewModel: vm);
}

/// ViewModel của tab Bổ sung đọc repository của [state] (như builder của route `/`); tự hủy sau test.
SupplementsViewModel testSupplementsViewModel(AppBootstrap state) {
  final vm = SupplementsViewModel(
    supplements: state.supplementRepository,
    schedules: state.scheduleRepository,
    settings: state.settingsRepository,
    journalDay: state.journalDayRepository,
    pack: state.pack,
    dsld: state.dsldRepository,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// `AppCoordinator` cho test không dựng cả app (đồng bộ nhắc giờ, vòng đời): router riêng, không gắn vào cây
/// widget. Tự hủy sau test. Test dựng cả app thì dùng [coordinatorOf].
AppCoordinator startTestCoordinator(
  AppBootstrap state, {
  bool Function()? atRootScreen,
  Duration Function()? timeZoneOffset,
}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final router = buildAppRouter(session: state.sessionRepository);
  final c = AppCoordinator.forApp(state, router, atRootScreen: atRootScreen, timeZoneOffset: timeZoneOffset)..start();
  addTearDown(() {
    c.dispose();
    router.dispose();
  });
  return c;
}

/// `AppCoordinator` của app dựng bằng [pumpWholeWellApp].
AppCoordinator coordinatorOf(WidgetTester tester) =>
    Provider.of<AppCoordinator?>(tester.element(find.byType(MaterialApp)), listen: false)!;

/// Khung điện thoại [size] (dp) với mật độ điểm ảnh 1; tự trả lại sau test.
void usePhoneViewport(WidgetTester tester, {Size size = const Size(360, 800)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Tên màn đang hiện: widget đầu tiên (theo thứ tự duyệt cây) có tên kết thúc bằng `Screen` hoặc `Flow`.
String currentScreenName(WidgetTester tester) {
  final screens = find.byWidgetPredicate((w) {
    final name = w.runtimeType.toString();
    return name.endsWith('Screen') || name.endsWith('Flow');
  });
  final elements = screens.evaluate();
  return elements.isEmpty ? '?' : elements.first.widget.runtimeType.toString();
}

/// Kiểm 3 hướng dẫn trợ năng của Flutter cho màn đang hiện, trừ những hướng dẫn màn đó còn
/// nằm trong [a11yExceptions] (danh sách chỉ được giảm).
///
/// Đặt biến môi trường `A11Y_DISCOVER=<tệp>` thì chỉ ghi các cặp chưa đạt vào tệp đó, không làm test
/// hỏng (dùng khi lập lại danh sách).
Future<void> expectA11yGuidelines(WidgetTester tester) async {
  final screen = currentScreenName(tester);
  final skipped = a11yExceptions[screen] ?? const <A11yGuideline>{};
  final discoverFile = Platform.environment['A11Y_DISCOVER'];
  final handle = tester.ensureSemantics();
  try {
    final failures = <String>[];
    for (final g in A11yGuideline.values) {
      if (skipped.contains(g)) continue;
      final result = await g.guideline.evaluate(tester);
      if (result.passed) continue;
      if (discoverFile != null) {
        File(discoverFile).writeAsStringSync('$screen ${g.name}\n', mode: FileMode.append);
      } else {
        failures.add('${g.name}: ${result.reason}');
      }
    }
    if (failures.isNotEmpty) fail('Màn $screen chưa đạt trợ năng:\n${failures.join('\n')}');
  } finally {
    handle.dispose();
  }
}

/// Bấm nút quay lại trên thanh tiêu đề (thay `tester.pageBack()`: hàm đó tìm chữ "Back" tiếng Anh, còn app dùng
/// `locale: vi` từ PR 5c nên chữ gợi ý là "Quay lại").
Future<void> pageBack(WidgetTester tester) => tester.tap(find.byTooltip('Quay lại').last);

/// Mở danh sách thả [dropdown] (DropdownMenu) rồi chọn mục có chữ [label].
Future<void> pickFromDropdown(WidgetTester tester, Finder dropdown, String label) async {
  await tester.ensureVisible(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, label).last);
  await tester.pumpAndSettle();
}

/// Đóng hộp thoại toàn màn hình đang mở bằng ✕.
Future<void> closeDialog(WidgetTester tester) => tester.tap(find.byTooltip('Đóng').last);

/// Chọn [hour]:[minute] trong hộp chọn giờ đang mở: chuyển sang chế độ gõ số rồi bấm OK.
Future<void> typePickedTime(WidgetTester tester, int hour, int minute) async {
  await tester.tap(find.byTooltip('Chuyển sang chế độ nhập văn bản'));
  await tester.pumpAndSettle();
  final fields = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField));
  await tester.enterText(fields.at(0), '$hour');
  await tester.enterText(fields.at(1), '$minute'.padLeft(2, '0'));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Chạm ô tìm để mở màn tìm toàn màn hình rồi gõ [query]; đợi kết quả.
Future<void> searchFor(WidgetTester tester, String query) async {
  if (find.byType(SearchBar).hitTestable().evaluate().isNotEmpty) {
    await tester.tap(find.byType(SearchBar).hitTestable().first);
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byType(TextField).last, query);
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
}

/// Thẻ (`AppCard`, `GroupCard`) chứa [child], trong cùng trước.
Finder cardOf(Finder child) =>
    find.ancestor(of: child, matching: find.byWidgetPredicate((w) => w is AppCard || w is GroupCard)).first;

/// Cuộn tab Hôm nay tới thẻ Năng lượng (thẻ nằm dưới danh sách vitamin và khoáng chất từ 08/12/2026), đầu thẻ ở trên.
Future<void> scrollToTodayEnergy(WidgetTester tester) async {
  final header = find.text('Năng lượng đến từ');
  await tester.scrollUntilVisible(header, 300, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  await tester.ensureVisible(cardOf(header));
  await tester.pumpAndSettle();
}

/// Mở Nhật ký ngày (màn con `/diary`) từ màn chính, thay cho tab Nhật ký cũ (đặc tả today-diary-merge, PR 2). Người
/// dùng mở bằng nút cuối mục "Đã ghi hôm nay"; hàm này đi thẳng để test không phụ thuộc vị trí cuộn.
Future<void> openDiaryDay(WidgetTester tester) async {
  final home = tester.element(find.byType(HomeScreen));
  // Không chờ: route chỉ xong khi đóng màn.
  unawaited(home.push<void>(AppRoutes.diary));
  await tester.pumpAndSettle();
}

/// Mục của thanh tab theo tên (thiết kế floating-nav, đổi 12/12/2026): mục đang chọn có chữ, mục khác chỉ có biểu
/// tượng kèm lời nhắc khi nhấn giữ.
Finder tabItem(String label) => find.descendant(
  of: find.byType(FloatingTabBar),
  matching: find.byWidgetPredicate((w) => (w is Text && w.data == label) || (w is Tooltip && w.message == label)),
);

/// Thanh tab ẩn khi người dùng cuộn xuống: kéo nhẹ danh sách dọc đang hiện (như cuộn lên) để thanh hiện lại.
Future<void> revealTabBar(WidgetTester tester) async {
  final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
  await tester.drag(list.first, const Offset(0, 40));
  await tester.pumpAndSettle();
}
