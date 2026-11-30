/// Việc ở mức app, không gắn với màn nào, sống suốt vòng đời app (refactor-plan 3.2, PR 5d):
/// - vòng đời: quay lại tiền cảnh thì đọc lại khóa, đưa ngày đang xem về hôm nay, tự tăng tuổi, thử lại xóa Drive;
/// - thao tác từ thông báo (cả khởi động nguội) mở màn qua `go_router`;
/// - đồng bộ nhắc giờ: nghe Schedule (hôm nay thật), Supplement, Settings rồi gọi [ReminderSyncUseCase];
/// - hẹn giờ tới mốc 0 giờ kế tiếp để đổi "hôm nay" của phần nhắc giờ (không đổi ngày đang xem).
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/table_cache.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/services/drive_service.dart';
import '../data/services/session_lifecycle.dart';
import '../domain/use_cases/reminder_sync_use_case.dart';
import '../platform/notification_scheduler.dart';
import '../platform/perf_probe.dart';
import '../routing/app_router.dart';
import '../state/app_state.dart' show AppState;
import '../ui/schedule/view_models/reminder_confirm_view_model.dart';
import '../ui/schedule/widgets/reminder_confirm_sheet.dart';

class AppCoordinator {
  AppCoordinator({
    required SessionLifecycle lifecycle,
    required ViewedDayRepository viewedDay,
    required DriveService drive,
    required ReferencePack pack,
    required GoRouter router,
    required SessionRepository session,
    required NotificationScheduler notifications,
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required SupplementDoseRepository doses,
    @visibleForTesting bool Function()? atRootScreen,
  }) : _sessionLifecycle = lifecycle,
       _viewedDay = viewedDay,
       _drive = drive,
       _pack = pack,
       _router = router,
       _session = session,
       _notifications = notifications,
       _schedules = schedules,
       _supplements = supplements,
       _settings = settings,
       _journalDay = journalDay,
       _doses = doses,
       _reminders = ReminderSyncUseCase(notifications),
       _atRootOverride = atRootScreen;

  /// Lấy mọi phụ thuộc từ [app] (tới PR 6.9c, service và repository do `AppState` tạo).
  factory AppCoordinator.forApp(AppState app, GoRouter router, {@visibleForTesting bool Function()? atRootScreen}) =>
      AppCoordinator(
        lifecycle: app,
        viewedDay: app.viewedDay,
        drive: app.drive,
        pack: app.pack,
        router: router,
        session: app.sessionRepository,
        notifications: app.notificationScheduler,
        schedules: app.scheduleRepository,
        supplements: app.supplementRepository,
        settings: app.settingsRepository,
        journalDay: app.journalDayRepository,
        doses: app.supplementDoseRepository,
        atRootScreen: atRootScreen,
      );

  /// Mở lại phiên, tự tăng tuổi; báo nhật ký đã nạp.
  final SessionLifecycle _sessionLifecycle;
  final ViewedDayRepository _viewedDay;
  final DriveService _drive;
  final ReferencePack _pack;
  final GoRouter _router;
  final SessionRepository _session;
  final NotificationScheduler _notifications;
  final ScheduleRepository _schedules;
  final SupplementRepository _supplements;
  final SettingsRepository _settings;
  final JournalDayRepository _journalDay;
  final SupplementDoseRepository _doses;
  final ReminderSyncUseCase _reminders;
  final bool Function()? _atRootOverride;

  AppLifecycleListener? _lifecycle;
  StreamSubscription<NotificationAction>? _actionSub;
  Timer? _midnight;
  bool _started = false;
  bool _disposed = false;

  DateTime? _backgroundedAt;
  String _lastActiveDayKey = dayKey(clock.now());

  final _showTodayTab = ValueNotifier<int>(0);

  /// Bắn khi thông báo cảnh báo giới hạn an toàn được chạm: màn chính chuyển về tab Hôm nay.
  Listenable get showTodayTabRequests => _showTodayTab;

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
    _sessionLifecycle.journalLoads.addListener(_onJournalLoaded);
    _session.addListener(_maybeTakePending);
    _router.routerDelegate.addListener(_maybeTakePending);
    if (_sessionLifecycle.journalLoads.value > 0) _onJournalLoaded();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTakePending());
    _armMidnight();
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Vòng đời app

  void _onBackground() => _backgroundedAt ??= clock.now();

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
    if (status == DataStatus.ready && _session.stage == SessionStage.ready) {
      if (_atRootScreen() && (crossedMidnight || longBackground) && dayKey(_viewedDay.day) != today) {
        _viewedDay.setDay(now);
      }
      await _sessionLifecycle.checkAgeBump();
    }
    await _drive.checkState(fromResume: true);
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Thao tác từ thông báo

  bool _pendingChecked = false;

  /// Màn chính đang trong cây (như trước PR 5d: `HomeScreen` nghe thông báo khi nó đang hiện).
  bool get _homeActive =>
      _session.status == DataStatus.ready &&
      _session.stage == SessionStage.ready &&
      isHomeLocation(_router.routerDelegate.currentConfiguration.uri.path);

  /// Khởi động nguội: lấy thao tác đang chờ một lần, sau khung hình đầu của màn chính đã có dữ liệu.
  void _maybeTakePending() {
    if (_disposed || _pendingChecked || !_homeActive || _settingsData?.value.profile == null) return;
    _pendingChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pending = await _notifications.takePendingNotificationAction();
      if (pending != null) await _handleAction(pending);
    });
  }

  Future<void> _handleAction(NotificationAction action) async {
    if (_disposed || !_homeActive) return;
    switch (action.kind) {
      case NotificationActionKind.markTaken:
        final tod = action.timeOfDayMinutes;
        final ctx = _router.routerDelegate.navigatorKey.currentContext;
        if (tod != null && ctx != null && ctx.mounted) {
          final vm = ReminderConfirmViewModel(
            schedules: _schedules,
            supplements: _supplements,
            journalDay: _journalDay,
            doses: _doses,
            notifications: _notifications,
            pack: _pack,
            timeOfDay: tod,
            scheduleIds: action.scheduleIds,
          );
          try {
            await showReminderConfirmSheet(ctx, vm);
          } finally {
            vm.dispose();
          }
        } else {
          unawaited(_router.push<void>(AppRoutes.todayDoses));
        }
      case NotificationActionKind.openTodayDoses:
        unawaited(_router.push<void>(AppRoutes.todayDoses));
      case NotificationActionKind.openUlAlerts:
        _showTodayTab.value++;
    }
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Đồng bộ nhắc giờ

  CacheHandle<ScheduleDay>? _today;
  String? _reminderDay;
  CacheHandle<SupplementCatalog>? _catalog;
  CacheHandle<SettingsData>? _settingsData;

  /// Đồng bộ ở lần tính kế tiếp dù khung giờ không đổi (vừa nạp nhật ký, vừa qua 0 giờ).
  bool _forceSync = false;
  bool? _syncedEnabled;
  List<ScheduledReminderSlot>? _syncedSlots;

  /// Khung giờ đã xử lý hết của [_reminderDay] ở lần tính trước; null: chưa có mốc so.
  Set<int>? _handledWindows;

  bool _applyScheduled = false;
  bool _applying = false;
  bool _applyAgain = false;

  /// Nhật ký vừa nạp xong (mở app, đồng ý lần đầu, nâng cấp, khôi phục): bắt đầu nghe hoặc đọc mới rồi đồng bộ.
  void _onJournalLoaded() {
    if (_disposed) return;
    if (_settingsData == null) {
      _reminderDay = dayKey(clock.now());
      _today = _schedules.watchDay(_reminderDay!, _onReminderData);
      _catalog = _supplements.watchCatalog(_onReminderData);
      _settingsData = _settings.watch(_onReminderData);
      _forceSync = true;
    } else {
      unawaited(_refreshReminderData());
    }
    _maybeTakePending();
  }

  Future<void> _refreshReminderData() async {
    try {
      await Future.wait([_today!.refresh(), _catalog!.refresh(), _settingsData!.refresh()]);
    } on Object {
      // Đọc lỗi: giữ giá trị cũ, lần ghi sau sẽ đọc lại.
    }
    if (_disposed) return;
    _forceSync = true;
    _onReminderData();
  }

  /// Qua 0 giờ: nghe lịch của ngày mới và đồng bộ lại (ngoại lệ thứ ba ở mục 1 của refactor-plan).
  void _rollReminderDay() {
    final today = dayKey(clock.now());
    final old = _today;
    if (old == null || today == _reminderDay) return;
    _reminderDay = today;
    _handledWindows = null;
    _forceSync = true;
    _today = _schedules.watchDay(today, _onReminderData);
    old.cancel();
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
        await _applyOnce();
      } while (_applyAgain && !_disposed);
    } finally {
      _applying = false;
    }
  }

  Future<void> _applyOnce() async {
    final day = _today;
    final catalog = _catalog;
    final settings = _settingsData;
    if (_disposed || day == null || catalog == null || settings == null) return;
    if (!day.loaded || !catalog.loaded || !settings.loaded) return;
    final enabled = settings.value.notificationConsent != null;
    final slots = ReminderSyncUseCase.slots(
      todaySchedules: day.value.schedules,
      products: catalog.value.products,
      showDetails: settings.value.dayTimes.reminderShowDetails,
    );
    if (_forceSync || enabled != _syncedEnabled || !_sameSlots(slots, _syncedSlots)) {
      _forceSync = false;
      final applied = await _reminders.sync(enabled: enabled, slots: slots);
      // Chưa có quyền thông báo: lần đổi dữ liệu sau thử lại.
      _syncedEnabled = applied ? enabled : null;
      _syncedSlots = applied ? slots : null;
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
      await _notifications.cancelWindow(t);
    }
  }

  static bool _sameSlots(List<ScheduledReminderSlot> a, List<ScheduledReminderSlot>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.timeOfDayMinutes != y.timeOfDayMinutes ||
          x.itemCount != y.itemCount ||
          x.detailText != y.detailText ||
          !listEquals(x.scheduleIds, y.scheduleIds)) {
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
    _midnight?.cancel();
    if (_started) {
      _sessionLifecycle.journalLoads.removeListener(_onJournalLoaded);
      _session.removeListener(_maybeTakePending);
      _router.routerDelegate.removeListener(_maybeTakePending);
    }
    _today?.cancel();
    _catalog?.cancel();
    _settingsData?.cancel();
    _showTodayTab.dispose();
  }
}
