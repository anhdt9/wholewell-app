/// Việc ở mức app, không gắn với màn nào, sống suốt vòng đời app (refactor-plan 3.2, PR 5d):
/// - vòng đời: quay lại tiền cảnh thì đọc lại khóa, đưa ngày đang xem về hôm nay, tự tăng tuổi, thử lại xóa Drive;
/// - thao tác từ thông báo (cả khởi động nguội) mở màn qua `go_router`; yêu cầu ghi từ nút "Đã uống" thì ghi ngay
///   bằng [LogReminderDosesUseCase], không mở màn;
/// - đồng bộ nhắc giờ: nghe Schedule (hôm nay thật), Supplement, Settings rồi gọi [ReminderSyncUseCase];
/// - hẹn giờ tới mốc 0 giờ kế tiếp để đổi "hôm nay" của phần nhắc giờ (không đổi ngày đang xem);
/// - dữ liệu được thay (khôi phục, mở lại, xóa toàn bộ) thì đóng mọi thông báo (Hoàn tác đang chờ không còn).
library;

import 'dart:async';
import 'dart:convert';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart' show ReferencePack;
import 'package:journal_db/journal_db.dart' show JournalChange, JournalRepository;
import 'package:journal_db/models.dart';

import '../domain/use_cases/stock_overview_use_case.dart';
import '../data/repositories/household_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/table_cache.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/repositories/water_schedule_repository.dart';
import '../data/repositories/workout_plan_repository.dart';
import '../data/services/drive_service.dart';
import '../data/services/journal_db_service.dart';
import '../data/services/session_lifecycle.dart';
import '../domain/expiry_reminders.dart';
import '../domain/household.dart' show nextDueAfter;
import '../domain/low_stock.dart';
import '../domain/workout_plans.dart';
import '../l10n/app_localizations.dart';
import '../ui/labels.dart';
import '../domain/use_cases/log_reminder_doses_use_case.dart';
import '../domain/use_cases/log_reminder_water_use_case.dart';
import '../domain/use_cases/reminder_sync_use_case.dart';
import '../data/services/home_widget_service.dart';
import '../data/services/notification_service.dart';
import '../platform/perf_probe.dart';
import '../routing/app_router.dart';
import 'bootstrap.dart';

class AppCoordinator {
  AppCoordinator({
    required SessionLifecycle lifecycle,
    required ViewedDayRepository viewedDay,
    required DriveService drive,
    required GoRouter router,
    required SessionRepository session,
    required NotificationService notifications,
    HomeWidgetService? homeWidget,
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required SupplementDoseRepository doses,
    required WaterScheduleRepository water,
    WorkoutPlanRepository? workoutPlans,
    HouseholdRepository? household,
    required JournalDbService journalDb,
    ReferencePack? pack,
    @visibleForTesting bool Function()? atRootScreen,
    @visibleForTesting Duration Function()? timeZoneOffset,
  }) : _sessionLifecycle = lifecycle,
       _journalDb = journalDb,
       _pack = pack,
       _viewedDay = viewedDay,
       _drive = drive,
       _router = router,
       _session = session,
       _notifications = notifications,
       _homeWidget = homeWidget,
       _schedules = schedules,
       _supplements = supplements,
       _settings = settings,
       _reminders = ReminderSyncUseCase(notifications),
       _logReminder = LogReminderDosesUseCase(schedules: schedules, doses: doses, notifications: notifications),
       _waterRepo = water,
       _logWater = LogReminderWaterUseCase(water: water),
       _planRepo = workoutPlans,
       _household = household,
       _atRootOverride = atRootScreen,
       _timeZoneOffset = timeZoneOffset ?? (() => clock.now().timeZoneOffset) {
    _lastTimeZoneOffset = _timeZoneOffset();
  }

  /// Lấy mọi phụ thuộc từ gốc lắp ghép [app].
  factory AppCoordinator.forApp(
    AppBootstrap app,
    GoRouter router, {
    @visibleForTesting bool Function()? atRootScreen,
    @visibleForTesting Duration Function()? timeZoneOffset,
  }) => AppCoordinator(
    lifecycle: app,
    viewedDay: app.viewedDay,
    drive: app.drive,
    router: router,
    session: app.sessionRepository,
    notifications: app.notifications,
    homeWidget: app.homeWidget,
    schedules: app.scheduleRepository,
    supplements: app.supplementRepository,
    settings: app.settingsRepository,
    doses: app.supplementDoseRepository,
    water: app.waterScheduleRepository,
    workoutPlans: app.workoutPlanRepository,
    household: app.householdRepository,
    journalDb: app.journalDb,
    pack: app.pack,
    atRootScreen: atRootScreen,
    timeZoneOffset: timeZoneOffset,
  );

  /// Mở lại phiên, tự tăng tuổi; báo nhật ký đã nạp.
  final SessionLifecycle _sessionLifecycle;
  final ViewedDayRepository _viewedDay;
  final DriveService _drive;
  final GoRouter _router;
  final SessionRepository _session;
  final NotificationService _notifications;
  final HomeWidgetService? _homeWidget;
  final ScheduleRepository _schedules;
  final SupplementRepository _supplements;
  final JournalDbService _journalDb;

  /// Độ lệch so với UTC của máy, đọc mỗi lần quay lại tiền cảnh.
  final Duration Function() _timeZoneOffset;
  late Duration _lastTimeZoneOffset;
  final SettingsRepository _settings;
  final ReminderSyncUseCase _reminders;
  final LogReminderDosesUseCase _logReminder;
  final WaterScheduleRepository _waterRepo;
  final LogReminderWaterUseCase _logWater;
  final WorkoutPlanRepository? _planRepo;
  final HouseholdRepository? _household;
  final ReferencePack? _pack;
  final bool Function()? _atRootOverride;

  AppLifecycleListener? _lifecycle;
  StreamSubscription<NotificationAction>? _actionSub;
  StreamSubscription<void>? _logSub;
  Timer? _midnight;

  /// Kho dùng chung: nghe lịch người nhà để hẹn tự trừ kho đúng giờ khi app đang mở.
  CacheHandle<HouseholdData>? _householdData;
  Timer? _householdDue;
  bool _started = false;
  bool _disposed = false;

  DateTime? _backgroundedAt;
  String _lastActiveDayKey = dayKey(clock.now());

  final _ulAlerts = ValueNotifier<int>(0);
  final _openSupplements = ValueNotifier<SupplementsRequest>((seq: 0, filter: null));

  void _requestSupplements(StockFilter? filter) =>
      _openSupplements.value = (seq: _openSupplements.value.seq + 1, filter: filter);

  /// Bắn khi thông báo cảnh báo giới hạn an toàn được chạm và app đã về màn gốc: màn chính mở bảng cảnh báo hôm nay.
  Listenable get ulAlertRequests => _ulAlerts;

  /// Bắn khi cần mở tab Bổ sung (chạm thông báo kho), kèm bộ lọc chọn sẵn.
  ValueListenable<SupplementsRequest> get supplementsRequests => _openSupplements;

  void start() {
    if (_started) return;
    _started = true;
    _lifecycle = AppLifecycleListener(
      onPause: _onBackground,
      onHide: () {
        PerfProbe.dumpFrameStats('to_background');
        _onBackground();
      },
      onResume: () => unawaited(resume()),
    );
    _actionSub = _notifications.onNotificationAction.listen((a) => unawaited(_handleAction(a)));
    _logSub = _notifications.onReminderLogRequests.listen((_) => unawaited(_logFromNotifications()));
    _journal = _journalDb.journal;
    _dbSub = _journalDb.changes.listen((_) => _onJournalChange());
    _sessionLifecycle.journalLoads.addListener(_onJournalLoaded);
    _wasReady = _sessionReady;
    _session.addListener(_onSessionChange);
    _router.routerDelegate.addListener(_maybeTakePending);
    if (_sessionLifecycle.journalLoads.value > 0) _onJournalLoaded();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTakePending());
    _armMidnight();
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Vòng đời app

  void _onBackground() {
    _backgroundedAt ??= clock.now();
    _householdDue?.cancel();
    _householdDue = null;
  }

  /// Phiên đã mở và xong khai báo: vào được màn chính.
  bool get _sessionReady => _session.status == DataStatus.ready && _session.stage == SessionStage.ready;

  /// [_sessionReady] ở lần phiên báo đổi trước.
  bool _wasReady = false;

  /// Vừa vào được màn chính (xong khai báo, khôi phục từ Chào mừng, mở khóa máy) thì xem hôm nay: ngày đang xem lấy lúc
  /// app khởi động, qua 0 giờ trong lúc chờ thì còn là hôm qua (thử trên máy ảo 24/12/2026).
  void _onSessionChange() {
    final ready = _sessionReady;
    if (ready && !_wasReady) _viewedDay.setDay(clock.now());
    _wasReady = ready;
    _maybeTakePending();
  }

  /// Kết nối nhật ký đang gắn; đổi sang kết nối khác là dữ liệu được thay.
  JournalRepository? _journal;
  StreamSubscription<JournalChange>? _dbSub;

  void _onJournalChange() {
    final now = _journalDb.journal;
    if (identical(now, _journal)) return;
    final replaced = _journal != null;
    _journal = now;
    if (replaced) _journalReplaced.value++;
  }

  final _journalReplaced = ValueNotifier<int>(0);

  /// Tăng mỗi khi dữ liệu được thay (khôi phục, xóa): app xóa các thông báo nổi cũ (giao diện tự làm, coordinator không
  /// import widget; rà soát Flutter 08/12/2026, mục 8).
  ValueListenable<int> get journalReplaced => _journalReplaced;

  /// Như khi app vào nền (test không giả lập vòng đời).
  @visibleForTesting
  void markBackgrounded() => _onBackground();

  /// Màn gốc: đang ở `/` và không có màn, sheet hay hộp thoại nào mở trên đó.
  bool _atRootScreen() =>
      _atRootOverride?.call() ??
      (_router.routerDelegate.currentConfiguration.uri.path == AppRoutes.home && !_router.canPop());

  /// Quay lại tiền cảnh: máy đang khóa thì mở lại phiên; đã mở thì đưa ngày đang xem về hôm nay (đang ở màn gốc và
  /// qua nửa đêm hoặc ở nền quá 5 phút), tự tăng tuổi; cuối cùng kiểm cờ chờ xóa Drive.
  Future<void> resume() async {
    // Máy đổi múi giờ khi app ở nền (thử trên S24 21/12/2026): `DateTime` đã đọc giữ giờ, phút theo múi cũ, nên tải
    // lại mọi dữ liệu để tính lại theo múi mới.
    final offset = _timeZoneOffset();
    if (offset != _lastTimeZoneOffset) {
      _lastTimeZoneOffset = offset;
      _journalDb.refreshAll();
    }
    final now = clock.now();
    final today = dayKey(now);
    final crossedMidnight = today != _lastActiveDayKey;
    final bg = _backgroundedAt;
    final longBackground = bg != null && now.difference(bg) > const Duration(minutes: 5);
    _backgroundedAt = null;
    _lastActiveDayKey = today;
    // Timer có thể trễ khi app ở nền: kiểm lại mốc 0 giờ.
    _rollReminderDay();
    _armMidnight();

    final status = _session.status;
    if (status == DataStatus.waitingForUnlock || status == DataStatus.lowStorage) {
      await _sessionLifecycle.start();
      return;
    }
    if (_sessionReady) {
      if (_atRootScreen() && (crossedMidnight || longBackground) && dayKey(_viewedDay.day) != today) {
        _viewedDay.setDay(now);
      }
      await _sessionLifecycle.checkAgeBump();
      _deductHousehold();
      _armHouseholdDue();
      // Chưa gửi widget lần nào thì lần gửi đầu tự hỏi; không chờ thêm ở đây (giữ thứ tự các bước của lần quay lại).
      if (_hasDoseWidget != null) await _refreshWidgetPresence();
    }
    await _drive.checkState(fromResume: true);
  }

  /// Quay lại app: người dùng có thể vừa đặt hay gỡ widget. Đổi thì gửi lại bản chụp, có hay không có chi tiết (kiểm toán
  /// S24 22/12/2026, mục 10).
  Future<void> _refreshWidgetPresence() async {
    final widget = _homeWidget;
    if (widget == null) return;
    final has = await _askHasWidget(widget);
    if (_disposed || has == _hasDoseWidget) return;
    _hasDoseWidget = has;
    _onReminderData();
  }

  /// Đọc lỗi thì coi như chưa có widget: không lưu tên sản phẩm ra ngoài CSDL mã hóa.
  static Future<bool> _askHasWidget(HomeWidgetService widget) async {
    try {
      return await widget.hasDoseWidget();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'app_coordinator');
      return false;
    }
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Thao tác từ thông báo

  bool _pendingChecked = false;

  /// Màn chính đang trong cây (như trước PR 5d: `HomeScreen` nghe thông báo khi nó đang hiện).
  bool get _homeActive => _sessionReady && isHomeLocation(_router.routerDelegate.currentConfiguration.uri.path);

  /// Khởi động nguội: lấy thao tác đang chờ một lần, sau khung hình đầu của màn chính đã có dữ liệu.
  void _maybeTakePending() {
    if (_disposed || _pendingChecked || !_homeActive || _settingsData?.value.profile == null) return;
    _pendingChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pending = await _notifications.takePendingNotificationAction();
      if (pending != null) await _handleAction(pending);
    });
  }

  /// Lần uống hôm nay, cuộn sẵn tới giờ của lần nhắc khi thông báo có giờ (rà soát UX 09/12/2026, U2).
  static String _todayDosesAt(int? timeOfDay) =>
      timeOfDay == null ? AppRoutes.todayDoses : AppRoutes.todayDosesAt(timeOfDay);

  Future<void> _handleAction(NotificationAction action) async {
    if (_disposed || !_homeActive) return;
    switch (action.kind) {
      case NotificationActionKind.markTaken:
        final tod = action.timeOfDayMinutes;
        final shown =
            tod != null &&
            await presentReminderConfirm(_router, timeOfDay: tod, scheduleIds: action.scheduleIds, day: action.day);
        if (!shown) unawaited(_router.push<void>(_todayDosesAt(tod)));
      case NotificationActionKind.openTodayDoses:
        await _openFromNotification(AppRoutes.todayDoses, _todayDosesAt(action.timeOfDayMinutes));
      case NotificationActionKind.openUlAlerts:
        // Đặc tả schedule-reminders: chạm thì mở Chi tiết cảnh báo (rà soát UX 04/12/2026, mục 9).
        if (await _popToRoot() && !_disposed) _ulAlerts.value++;
      case NotificationActionKind.openSupplements:
        // Đặc tả planner, đợt 2: "Có sản phẩm sắp hết" mở tab Bổ sung.
        if (await _popToRoot() && !_disposed) _requestSupplements(null);
      case NotificationActionKind.openStock:
        // Đặc tả stock-overview-expiry (đổi 20/12/2026): "Có sản phẩm sắp hết" mở tab Bổ sung, lọc "Sắp hết".
        if (await _popToRoot() && !_disposed) _requestSupplements(StockFilter.low);
      case NotificationActionKind.openExpiring:
        // "Có hộp tới tháng hết hạn" mở tab Bổ sung, lọc "Sắp hết hạn".
        if (await _popToRoot() && !_disposed) _requestSupplements(StockFilter.expiring);
      case NotificationActionKind.openWorkoutPlans:
        // Thiết kế planner, đợt 4: chạm thông báo "Đến giờ tập" mở Lịch tập.
        await _openFromNotification(AppRoutes.workoutPlans, AppRoutes.workoutPlans);
      case NotificationActionKind.openWaterSchedule:
        // Đặc tả water-schedule: chạm thông báo "Đến giờ uống nước" mở thời gian biểu, mục Hôm nay.
        await _openFromNotification(AppRoutes.waterSchedule, AppRoutes.waterSchedule);
    }
  }

  /// Mở màn [location] từ thông báo trên màn gốc: đang ở đúng màn đó ([path]) thì thôi; còn màn khác thì đóng trước, biểu
  /// mẫu đang nhập dở hỏi "Bỏ thay đổi?" và người dùng ở lại thì không mở (như thông báo cảnh báo; rà soát luồng màn hình
  /// 17/12/2026, mục 2.7). Riêng bảng "Đến giờ uống" (markTaken) là bảng ghi nhanh nên vẫn hiện trên màn đang mở.
  Future<void> _openFromNotification(String path, String location) async {
    final top = _router.routerDelegate.currentConfiguration.lastOrNull?.matchedLocation;
    if (top == path) return;
    if (await _popToRoot() && !_disposed) unawaited(_router.push<void>(location));
  }

  /// Đóng các màn, bảng, hộp thoại đang mở để về màn gốc. Màn chặn đóng (biểu mẫu đã sửa hỏi "Bỏ thay đổi?") thì dừng
  /// để người dùng quyết, không bỏ nội dung đang nhập; false khi chưa về được màn gốc.
  Future<bool> _popToRoot() async {
    final navigator = _router.routerDelegate.navigatorKey.currentState;
    if (navigator == null) return false;
    Route<Object?>? topRoute() {
      Route<Object?>? top;
      navigator.popUntil((r) {
        top = r;
        return true;
      });
      return top;
    }

    // Biểu mẫu mở trong cùng màn với bước trước cần hai lần đóng; giới hạn để không lặp khi màn không chịu đóng.
    for (var i = 0; i < 20; i++) {
      final top = topRoute();
      if (top == null || top.isFirst) return true;
      await navigator.maybePop();
      if (top.isActive && !identical(topRoute(), top)) return false;
    }
    return false;
  }

  bool _logging = false;
  bool _logAgain = false;

  /// Ghi các yêu cầu từ nút "Đã uống" khi app đang chạy; màn đang mở tự cập nhật. Nhật ký chưa nạp thì để đó, nạp xong
  /// gọi lại; quá hạn thì phần Android tự báo chưa ghi được.
  Future<void> _logFromNotifications() async {
    if (_logging) {
      _logAgain = true;
      return;
    }
    _logging = true;
    try {
      do {
        _logAgain = false;
        while (!_disposed && _session.status == DataStatus.ready && _journalDb.journal != null) {
          final request = await _notifications.takeReminderLogRequest();
          if (request == null) break;
          final outcome = request.waterSlotId == null ? await _logReminder.log(request) : await _logWater.log(request);
          await _notifications.completeReminderLogRequest(
            request.id,
            outcome.result,
            confirmCount: outcome.confirmCount,
          );
        }
      } while (_logAgain && !_disposed);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'app_coordinator');
      // Kênh lỗi: phần Android tự báo chưa ghi được khi quá hạn.
    } finally {
      _logging = false;
    }
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Đồng bộ nhắc giờ

  CacheHandle<ScheduleDay>? _today;

  /// Mọi lịch chưa kết thúc tính tới [_reminderDay] (phần native tự chọn lịch theo ngày chuông kêu).
  CacheHandle<List<Schedule>>? _upcoming;
  String? _reminderDay;
  CacheHandle<SupplementCatalog>? _catalog;
  CacheHandle<SettingsData>? _settingsData;

  /// Thời gian biểu uống nước và dấu của [_reminderDay] (đặc tả water-schedule).
  CacheHandle<WaterScheduleDay>? _water;

  /// Khóa của lần đồng bộ nhắc uống nước gần nhất; null: chưa đồng bộ (hoặc cần đồng bộ lại).
  String? _syncedWaterKey;

  /// Lịch tập quanh [_reminderDay] (thiết kế planner, đợt 4) và khóa của lần đồng bộ nhắc tập gần nhất.
  CacheHandle<WorkoutPlanData>? _plans;
  String? _syncedPlansKey;

  /// Đồng bộ ở lần tính kế tiếp dù khung giờ không đổi (vừa nạp nhật ký, vừa qua 0 giờ).
  bool _forceSync = false;
  bool? _syncedEnabled;
  List<ScheduledReminderSlot>? _syncedSlots;

  /// Khóa của lần đồng bộ "sắp hết" gần nhất ([planLowStock]); null: chưa đồng bộ.
  String? _syncedLowKey;

  /// Khóa của lần đồng bộ "tới tháng hết hạn" gần nhất ([planExpiryReminders]); null: chưa đồng bộ.
  String? _syncedExpiryKey;

  /// Khung giờ đã xử lý hết của [_reminderDay] ở lần tính trước; null: chưa có mốc so.
  Set<int>? _handledWindows;

  /// Lần báo phần native gần nhất: các lịch đã đánh dấu của ngày (`ngày|mã,mã`); null: chưa báo.
  String? _sentHandled;

  /// Màn hình chính có widget lần uống không (null: chưa hỏi). Hỏi lại mỗi lần quay lại app vì người dùng đặt, gỡ widget
  /// ngoài app.
  bool? _hasDoseWidget;

  /// Lần gửi widget gần nhất (để không gửi lại khi không đổi).
  ({String slotsJson, String day, bool hasSchedule, String handled, String detailsJson})? _sentWidget;
  bool _applyScheduled = false;
  bool _applying = false;
  bool _applyAgain = false;

  /// Nhật ký vừa nạp xong (mở app, đồng ý lần đầu, nâng cấp, khôi phục): bắt đầu nghe hoặc đọc mới rồi đồng bộ.
  void _onJournalLoaded() {
    if (_disposed) return;
    if (_settingsData == null) {
      _reminderDay = dayKey(clock.now());
      _today = _schedules.watchDay(_reminderDay!, _onReminderData);
      _upcoming = _schedules.watchFrom(_reminderDay!, _onReminderData);
      _catalog = _supplements.watchCatalog(_onReminderData);
      _settingsData = _settings.watch(_onReminderData);
      _water = _waterRepo.watchDay(_reminderDay!, _onReminderData);
      _plans = _planRepo?.watch(_reminderDay!, _onReminderData);
      _householdData = _household?.watch(_reminderDay!, _armHouseholdDue);
      _armHouseholdDue();
      _forceSync = true;
    } else {
      unawaited(_refreshReminderData());
    }
    unawaited(_logFromNotifications());
    _deductHousehold();
    _maybeTakePending();
  }

  /// Kho dùng chung: trừ kho các lần theo lịch của người nhà đã tới giờ (đặc tả kho-dung-chung). Tắt thì không làm gì.
  void _deductHousehold() {
    final household = _household;
    if (household != null) unawaited(household.deductDue(clock.now()));
  }

  /// Hẹn tự trừ kho ở lần tới giờ kế tiếp hôm nay khi app đang mở (tính lại mỗi khi lịch, người nhà, cài đặt đổi; qua 0
  /// giờ thì [_armMidnight] trừ và hẹn lại). App ở nền thì không hẹn; quay lại thì [resume] trừ bù và hẹn lại.
  void _armHouseholdDue() {
    _householdDue?.cancel();
    _householdDue = null;
    final data = _householdData;
    if (_disposed || _backgroundedAt != null || data == null || !data.loaded || !data.value.enabled) return;
    final now = clock.now();
    final next = nextDueAfter([for (final m in data.value.members) ...m.upcoming], now);
    if (next == null) return;
    // Trễ một giây để chắc chắn đã qua giờ khi đọc đồng hồ.
    _householdDue = Timer(next.difference(now) + const Duration(seconds: 1), () {
      _deductHousehold();
      _armHouseholdDue();
    });
  }

  Future<void> _refreshReminderData() async {
    try {
      await Future.wait([
        _today!.refresh(),
        _upcoming!.refresh(),
        _catalog!.refresh(),
        _settingsData!.refresh(),
        ?_water?.refresh(),
        ?_plans?.refresh(),
      ]);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'app_coordinator');
      // Đọc lỗi: giữ giá trị cũ, lần ghi sau sẽ đọc lại.
    }
    if (_disposed) return;
    _forceSync = true;
    _syncedWaterKey = null;
    _syncedPlansKey = null;
    _sentWidget = null;
    _onReminderData();
  }

  /// Qua 0 giờ: nghe lịch của ngày mới và đồng bộ lại (ngoại lệ thứ ba ở mục 1 của refactor-plan).
  void _rollReminderDay() {
    final today = dayKey(clock.now());
    final old = _today;
    final oldUpcoming = _upcoming;
    if (old == null || today == _reminderDay) return;
    _reminderDay = today;
    _handledWindows = null;
    _forceSync = true;
    _today = _schedules.watchDay(today, _onReminderData);
    _upcoming = _schedules.watchFrom(today, _onReminderData);
    _syncedWaterKey = null;
    _syncedPlansKey = null;
    final oldWater = _water;
    final oldPlans = _plans;
    _water = _waterRepo.watchDay(today, _onReminderData);
    _plans = _planRepo?.watch(today, _onReminderData);
    final oldHousehold = _householdData;
    _householdData = _household?.watch(today, _armHouseholdDue);
    oldHousehold?.cancel();
    _armHouseholdDue();
    old.cancel();
    oldUpcoming?.cancel();
    oldWater?.cancel();
    oldPlans?.cancel();
  }

  void _armMidnight() {
    _midnight?.cancel();
    if (_disposed) return;
    final now = clock.now();
    // Tính lại mốc mỗi lần, không hẹn chu kỳ 24 giờ (đúng cả ở nơi có đổi giờ mùa hè).
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), () {
      _rollReminderDay();
      _armMidnight();
      // Lịch không giờ cố định của người nhà tới giờ từ đầu ngày.
      if (_session.status == DataStatus.ready) _deductHousehold();
    });
  }

  void _onReminderData() {
    // Cache cài đặt vừa có hồ sơ: lấy thao tác thông báo đang chờ (khởi động nguội).
    _maybeTakePending();
    if (_applyScheduled || _disposed) return;
    _applyScheduled = true;
    scheduleMicrotask(() {
      _applyScheduled = false;
      unawaited(_apply());
    });
  }

  Future<void> _apply() async {
    if (_applying) {
      _applyAgain = true;
      return;
    }
    _applying = true;
    try {
      do {
        _applyAgain = false;
        try {
          await _applyOnce();
        } on Object catch (e, st) {
          // Phần native lỗi (vd. đặt chuông): ghi log; lần đổi dữ liệu sau đồng bộ lại (rà soát Flutter best practices
          // 08/12/2026, mục 4.4).
          ErrorReporter.report(e, st, source: 'app_coordinator');
        }
      } while (_applyAgain && !_disposed);
    } finally {
      _applying = false;
    }
  }

  /// Nhắc uống nước: chuông cho các giờ của thời gian biểu đang bật khi đã đồng ý nhắc giờ; giờ đã đánh dấu hôm nay thì
  /// không kêu. Lỗi ở đây không chặn nhắc uống bổ sung.
  Future<void> _applyWater() async {
    final water = _water;
    final settings = _settingsData;
    final day = _reminderDay;
    if (_disposed || water == null || settings == null || day == null || !water.loaded || !settings.loaded) return;
    final schedule = water.value.schedule;
    final enabled = settings.value.notificationConsent != null && schedule != null && schedule.enabled;
    final l10n = lookupAppLocalizations(const Locale('vi'));
    final slots = enabled
        ? waterReminderSlots(schedule, amountText: (ml) => l10n.todayWaterTotal(fmtWaterMl(ml)))
        : const <WaterReminderSlot>[];
    final handled = enabled ? waterHandledIds(water.value.occurrences, day) : const <int>[];
    final key = '$enabled|$day|${slots.join(';')}|${handled.join(',')}';
    if (key == _syncedWaterKey) return;
    _syncedWaterKey = key;
    try {
      await _notifications.syncWater(enabled: enabled, slots: slots, day: day, handledSlotIds: handled);
    } on Object catch (e, st) {
      _syncedWaterKey = null;
      ErrorReporter.report(e, st, source: 'app_coordinator');
    }
  }

  /// Nhắc tập: chuông cho các lịch tập có nhắc khi đã đồng ý nhắc giờ; buổi đã đánh dấu hôm nay thì không kêu. Lỗi ở
  /// đây không chặn nhắc khác.
  Future<void> _applyWorkouts() async {
    final plans = _plans;
    final settings = _settingsData;
    final day = _reminderDay;
    if (_disposed || plans == null || settings == null || day == null || !plans.loaded || !settings.loaded) return;
    final d = plans.value;
    final enabled = settings.value.notificationConsent != null;
    final l10n = lookupAppLocalizations(const Locale('vi'));
    final list = <WorkoutReminderPlan>[
      if (enabled)
        for (final p in remindedPlans(d.plans, day))
          (
            planId: p.id,
            timeOfDayMinutes: p.timeOfDay,
            validFrom: p.validFrom,
            validTo: p.validTo,
            weekdays: p.weekdays,
            text: l10n.planCountLine(p.items.length, p.totalMinutes),
          ),
    ];
    final handled = enabled ? handledPlanIds(day, plans: d.plans, skips: d.skips, logged: d.logged) : const <int>[];
    final key = '$enabled|$day|${list.join(';')}|${handled.join(',')}';
    if (key == _syncedPlansKey) return;
    _syncedPlansKey = key;
    try {
      await _notifications.syncWorkouts(enabled: enabled, plans: list, day: day, handledPlanIds: handled);
    } on Object catch (e, st) {
      _syncedPlansKey = null;
      ErrorReporter.report(e, st, source: 'app_coordinator');
    }
  }

  Future<void> _applyOnce() async {
    await _applyWater();
    await _applyWorkouts();
    final day = _today;
    final upcoming = _upcoming;
    final catalog = _catalog;
    final settings = _settingsData;
    final reminderDay = _reminderDay;
    if (_disposed || day == null || upcoming == null || catalog == null || settings == null) return;
    if (!day.loaded || !upcoming.loaded || !catalog.loaded || !settings.loaded || reminderDay == null) return;
    final enabled = settings.value.notificationConsent != null;
    final slots = ReminderSyncUseCase.slots(
      schedules: upcoming.value,
      products: catalog.value.products,
      unitLabel: lookupAppLocalizations(const Locale('vi')).countUnit,
      speech: settings.value.reminderSpeech,
    );
    // Widget lần uống (đặc tả home-widget): luôn gửi, không phụ thuộc nhắc giờ.
    await _applyWidget(day.value, reminderDay, upcoming.value.isNotEmpty, catalog.value);
    if (_forceSync) _syncedLowKey = null;
    if (_forceSync || enabled != _syncedEnabled || !_sameSlots(slots, _syncedSlots)) {
      // Xóa cờ trước khi chờ: yêu cầu đồng bộ mới đến trong lúc chờ không bị xóa theo. Lỗi thì đặt lại cờ để lần sau
      // đồng bộ lại dù khung giờ không đổi.
      _forceSync = false;
      final bool applied;
      try {
        applied = await _reminders.sync(enabled: enabled, slots: slots);
      } on Object {
        _forceSync = true;
        rethrow;
      }
      // Chưa có quyền thông báo: lần đổi dữ liệu sau thử lại.
      _syncedEnabled = applied ? enabled : null;
      _syncedSlots = applied ? slots : null;
      if (!applied) _sentHandled = null;
    }
    // Thông báo "Có sản phẩm sắp hết": chỉ khi nhắc giờ đang bật, đã đặt được và công tắc riêng còn bật.
    final lowOn = (_syncedEnabled ?? false) && settings.value.uiState[UiStateKeys.lowStockNotice] != '0';
    final low = lowOn
        ? planLowStock(catalog.value.products, clock.now())
        : (entries: const <LowStockItem>[], lowProductIds: const <int>[]);
    // Tên và số còn lại của từng sản phẩm (chủ dự án yêu cầu 08/12/2026; luôn hiện từ 11/12/2026).
    final l10n = lookupAppLocalizations(const Locale('vi'));
    final byId = {for (final p in catalog.value.products) p.product.id: p.product};
    final lowEntries = <LowStockEntry>[
      for (final e in low.entries)
        (
          productId: e.productId,
          day: e.day,
          text: switch (byId[e.productId]) {
            final product? => l10n.lowStockNotifLine(
              product.name.replaceAll(RegExp(r'\s+'), ' '),
              fmt(e.remaining.roundToDouble()),
              l10n.countUnit(product.countUnit),
            ),
            null => null,
          },
        ),
    ];
    final lowKey =
        '$lowOn|${[for (final e in lowEntries) '${e.productId}@${e.day}@${e.text}'].join(',')}|'
        '${low.lowProductIds.join(',')}';
    if (lowKey != _syncedLowKey) {
      _syncedLowKey = lowKey;
      await _send(
        () => _notifications.syncLowStock(enabled: lowOn, entries: lowEntries, lowProductIds: low.lowProductIds),
        forget: () => _syncedLowKey = null,
      );
    }
    // Thông báo "Có hộp tới tháng hết hạn" (đặc tả stock-overview-expiry): khi nhắc giờ đang bật và đã đặt được.
    final expiryOn = _syncedEnabled ?? false;
    final expiry = expiryOn
        ? planExpiryReminders(catalog.value.products, clock.now())
        : (entries: const <ExpiryItem>[], dueBoxIds: const <int>[]);
    final expiryEntries = <ExpiryEntry>[
      for (final e in expiry.entries)
        (
          boxId: e.boxId,
          day: e.day,
          text: l10n.expiryNotifLine(e.productName.replaceAll(RegExp(r'\s+'), ' '), fmtExpiryMonth(e.expiryMonth)),
        ),
    ];
    final expiryKey =
        '$expiryOn|${[for (final e in expiryEntries) '${e.boxId}@${e.day}@${e.text}'].join(',')}|'
        '${expiry.dueBoxIds.join(',')}';
    if (expiryKey != _syncedExpiryKey) {
      _syncedExpiryKey = expiryKey;
      await _send(
        () => _notifications.syncExpiry(enabled: expiryOn, entries: expiryEntries, dueBoxIds: expiry.dueBoxIds),
        forget: () => _syncedExpiryKey = null,
      );
    }
    // Báo phần native các lịch đã đánh dấu hôm nay để chuông bỏ qua (chỉ khi nhắc giờ đang bật và đã đặt được).
    if (_syncedEnabled ?? false) {
      final ids = ReminderSyncUseCase.handledIds(day.value.occurrences);
      final key = '$reminderDay|${ids.join(',')}';
      if (key != _sentHandled) {
        _sentHandled = key;
        await _send(() => _notifications.markHandled(reminderDay, ids), forget: () => _sentHandled = null);
      }
    } else {
      _sentHandled = null;
    }
    // Khung vừa xử lý hết (uống hoặc bỏ qua mọi lịch trong khung) thì gỡ thông báo đang hiện của khung đó.
    final handled = ReminderSyncUseCase.handledWindows(
      todaySchedules: day.value.schedules,
      todayOccurrences: day.value.occurrences,
    );
    final before = _handledWindows;
    _handledWindows = handled;
    if (before == null) return;
    for (final t in handled.difference(before)) {
      await _send(
        () => _notifications.cancelWindow(t),
        forget: () => _handledWindows = {...?_handledWindows}..remove(t),
      );
    }
  }

  Future<void> _applyWidget(ScheduleDay data, String day, bool hasSchedule, SupplementCatalog catalog) async {
    final widget = _homeWidget;
    if (widget == null || _session.status != DataStatus.ready || _journalDb.journal == null) return;
    // Chưa có widget: chỉ gửi phần giờ, không gửi tên sản phẩm, lượng uống, thành phần (kiểm toán S24 22/12/2026, mục 10).
    final withDetails = _hasDoseWidget ??= await _askHasWidget(widget);
    if (_disposed) return;
    final productsById = {for (final p in catalog.products) p.product.id: p.product};
    final l10n = lookupAppLocalizations(const Locale('vi'));
    final slots = <int, Map<int, List<int>>>{};
    final details = <String, Map<String, Object?>>{};
    for (final schedule in data.schedules) {
      if (schedule.anytime && !schedule.remind) continue;
      final products = slots.putIfAbsent(schedule.timeOfDay, () => {});
      products.putIfAbsent(schedule.productId, () => []).add(schedule.id);
      if (!withDetails) continue;
      details['${schedule.id}'] = _widgetScheduleDetail(
        schedule,
        product: productsById[schedule.productId],
        ingredients: catalog.ingredients[schedule.productId] ?? const [],
        l10n: l10n,
      );
    }
    // Một nhóm mã lịch cho mỗi sản phẩm cùng giờ kèm tên, lượng uống và chất đã xác nhận.
    final slotsJson = jsonEncode({for (final slot in slots.entries) slot.key.toString(): slot.value.values.toList()});
    final detailsJson = jsonEncode(details);
    final handled = ReminderSyncUseCase.handledIds(data.occurrences);
    final key = (
      slotsJson: slotsJson,
      day: day,
      hasSchedule: hasSchedule,
      handled: handled.join(','),
      detailsJson: detailsJson,
    );
    if (key == _sentWidget) return;
    _sentWidget = key;
    await _send(
      () => widget.updateDoseWidget((
        slotsJson: slotsJson,
        day: day,
        hasSchedule: hasSchedule,
        handledScheduleIds: handled,
        detailsJson: detailsJson,
      )),
      forget: () => _sentWidget = null,
    );
  }

  Map<String, Object?> _widgetScheduleDetail(
    Schedule schedule, {
    required Product? product,
    required List<ProductIngredient> ingredients,
    required AppLocalizations l10n,
  }) {
    final rawName = product?.name.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
    final name = rawName.isEmpty ? l10n.doseProductFallback('${schedule.id}') : rawName;
    final amount = l10n.doseAmount(schedule.servings, productId: schedule.productId, product: product);
    final title = amount == null || amount.isEmpty ? name : '$name · $amount';
    final parts = <String>[];
    for (final ing in ingredients) {
      if (!ing.confirmed) continue;
      final nutName = switch (ing.nutrientId) {
        final id? => (_pack == null ? id : l10n.ingredientNutrientName(_pack, id)).trim(),
        null => ing.freeName?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '',
      };
      if (nutName.isEmpty) continue;
      // Hợp chất: số trên nhãn là khối lượng hợp chất, không phải lượng chất. Dùng lượng nguyên tố app đã quy đổi (cùng số
      // với chi tiết sản phẩm, nhật ký); chưa quy đổi được thì chỉ hiện tên chất (kiểm toán S24 22/12/2026, mục 2).
      final (rawAmt, rawUnit) = ing.isCompound
          ? (ing.amountPerServing, ing.unit)
          : (ing.labelAmount ?? ing.amountPerServing, ing.labelUnit ?? ing.unit);
      final String part;
      if (rawAmt != null && rawAmt > 0) {
        final val = fmtGrouped(rawAmt * schedule.servings);
        part = rawUnit != null && rawUnit.trim().isNotEmpty
            ? '$nutName $val ${unitLabel(rawUnit.trim())}'
            : '$nutName $val';
      } else {
        part = nutName;
      }
      if (!parts.contains(part)) parts.add(part);
    }
    return {'name': name, 'title': title, 'parts': parts};
  }

  /// Gửi một lệnh xuống phần native. Lỗi thì [forget] (bỏ ghi nhớ "đã gửi") để lần đồng bộ sau gửi lại, và không chặn
  /// các lệnh còn lại (rà soát logic các luồng 17/12/2026, mục 5).
  static Future<void> _send(Future<void> Function() call, {required VoidCallback forget}) async {
    try {
      await call();
    } on Object catch (e, st) {
      forget();
      ErrorReporter.report(e, st, source: 'app_coordinator');
    }
  }

  static bool _sameSlots(List<ScheduledReminderSlot> a, List<ScheduledReminderSlot>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.timeOfDayMinutes != y.timeOfDayMinutes || !listEquals(x.entries, y.entries)) {
        return false;
      }
    }
    return true;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _lifecycle?.dispose();
    unawaited(_actionSub?.cancel());
    unawaited(_logSub?.cancel());
    unawaited(_dbSub?.cancel());
    _midnight?.cancel();
    _householdDue?.cancel();
    _householdData?.cancel();
    if (_started) {
      _sessionLifecycle.journalLoads.removeListener(_onJournalLoaded);
      _session.removeListener(_onSessionChange);
      _router.routerDelegate.removeListener(_maybeTakePending);
    }
    _today?.cancel();
    _upcoming?.cancel();
    _catalog?.cancel();
    _settingsData?.cancel();
    _water?.cancel();
    _plans?.cancel();
    _ulAlerts.dispose();
    _openSupplements.dispose();
    _journalReplaced.dispose();
  }
}
