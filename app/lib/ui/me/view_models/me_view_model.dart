/// ViewModel của tab Tôi và màn Hiển thị (refactor-plan GĐ6, PR 6.1: mẫu ViewModel và `Command` đầu tiên).
///
/// Đọc từ cache của `SettingsRepository` và lịch hôm nay của `ScheduleRepository`. Chỉ bắt đầu nghe khi màn gọi
/// `activate` (tab Tôi được mở), để không thêm truy vấn lúc khởi động.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/services/notification_service.dart';
import '../../../domain/backup_status.dart';
import '../../../domain/models/app_theme_mode.dart';
import '../../../domain/text_scale.dart';
import '../../../domain/use_cases/late_reminder_use_case.dart';

export '../../../domain/backup_status.dart' show BackupPlace;

class MeViewModel extends ChangeNotifier {
  /// [journalDay]: đếm ngày có nhật ký để biết có cần nhắc sao lưu (không có thì không nhắc).
  MeViewModel({
    required SettingsRepository settings,
    required ScheduleRepository schedules,
    required NotificationService notifications,
    JournalDayRepository? journalDay,
    HouseholdRepository? household,
    ValueListenable<TextScales>? textScales,
  }) : _settings = settings,
       _householdRepo = household,
       _textScales = textScales,
       _schedules = schedules,
       _notifications = notifications,
       _lateReminder = LateReminderUseCase(notifications: notifications, settings: settings),
       _journalDay = journalDay {
    setHideCalories = Command1<void, bool>(_settings.setHideCalories);
    setShowTipCard = Command1<void, bool>(_settings.setShowTipCard);
    setShowUpcomingDose = Command1<void, bool>(_settings.setShowUpcomingDose);
    setShowWaterCard = Command1<void, bool>(_settings.setShowWaterCard);
    setShowEnergyCard = Command1<void, bool>(_settings.setShowEnergyCard);
    setShowActivityCard = Command1<void, bool>(_settings.setShowActivityCard);
    setShowPlanCard = Command1<void, bool>(_settings.setShowPlanCard);
    setVitaminDIu = Command1<void, bool>((iu) => _settings.setVitaminDUnit(iu: iu));
    setThemeMode = Command1<void, AppThemeMode>(_settings.setThemeMode);
    setTextScale = Command1<void, double>(_settings.setTextScale);
    setFabLeft = Command1<void, bool>((left) => _settings.setFabLeft(left: left));
    setHouseholdEnabled = Command1<void, bool>((enabled) async {
      final repo = _householdRepo;
      if (repo == null) return const Result.ok(null);
      final r = await repo.setEnabled(enabled);
      // Bật lại: trừ kho các lần của người nhà đã tới giờ.
      if (enabled) unawaited(repo.deductDue(clock.now()));
      return r;
    });
  }

  final SettingsRepository _settings;
  final ScheduleRepository _schedules;
  final HouseholdRepository? _householdRepo;
  CacheHandle<HouseholdData>? _household;

  /// Kho dùng chung: đang bật và số người nhà (dòng ở nhóm Hồ sơ; đặc tả kho-dung-chung).
  ({bool enabled, int members}) get household {
    final d = _household?.value ?? HouseholdData.empty;
    return (enabled: d.enabled, members: d.members.length);
  }

  /// Bật, tắt kho dùng chung ngay trên dòng của tab Tôi (chủ dự án 20/12/2026).
  late final Command1<void, bool> setHouseholdEnabled;

  final NotificationService _notifications;
  final LateReminderUseCase _lateReminder;
  CacheHandle<SettingsData>? _handle;

  /// Ẩn hay hiện số calo.
  late final Command1<void, bool> setHideCalories;

  /// Hiện hay ẩn thẻ "Bạn có biết".
  late final Command1<void, bool> setShowTipCard;

  /// Hiện hay ẩn thẻ lần uống khi chưa tới giờ (đặc tả next-dose-card).
  late final Command1<void, bool> setShowUpcomingDose;

  /// Hiện hay ẩn thẻ Nước uống, thẻ Năng lượng ở Hôm nay (đặc tả today-compact, phần 4).
  late final Command1<void, bool> setShowWaterCard;
  late final Command1<void, bool> setShowEnergyCard;

  /// Hiện hay ẩn thẻ Vận động tuần này ở Hôm nay (đặc tả activity-weekly); mặc định tắt.
  late final Command1<void, bool> setShowActivityCard;

  /// Hiện hay ẩn thẻ "Buổi tập theo lịch" ở Hôm nay (thiết kế planner, đợt 4); mặc định bật.
  late final Command1<void, bool> setShowPlanCard;

  /// Hiện vitamin D theo IU (true) hay mcg (false) (đặc tả ui-batch-3, mục C).
  late final Command1<void, bool> setVitaminDIu;

  /// Đổi giao diện: theo máy, sáng hay tối.
  late final Command1<void, AppThemeMode> setThemeMode;
  late final Command1<void, double> setTextScale;

  /// Đặt nút tròn ghi món, thêm sản phẩm bên trái (true) hay bên phải (false).
  late final Command1<void, bool> setFabLeft;

  /// Bắt đầu nghe cài đặt (gọi lại không sao).
  void activate() {
    if (_handle != null) return;
    _handle = _settings.watch(notifyListeners);
    _textScales?.addListener(notifyListeners);
    _household = _householdRepo?.watch(dayKey(clock.now()), notifyListeners);
    unawaited(_loadJournalDays());
    unawaited(refreshReminderAccess());
  }

  CacheHandle<ScheduleDay>? _today;
  String? _todayKey;

  /// Chưa đọc xong quyền thì coi là không trễ.
  bool _deviceMayDelay = false;

  /// Máy chưa cho gửi thông báo. Chưa đọc xong hay đọc lỗi thì coi là có quyền (đặc tả ui-fixes-batch-3, mục A).
  bool _noPermission = false;

  /// Đọc lại quyền của máy và nghe lịch của hôm nay (mở tab, quay lại app, có thể đã sang ngày mới).
  Future<void> refreshReminderAccess() async {
    if (_disposed) return;
    final day = dayKey(clock.now());
    if (day != _todayKey) {
      _today?.cancel();
      _todayKey = day;
      _today = _schedules.watchDay(day, notifyListeners);
    }
    final mayDelay = await _lateReminder.readDeviceMayDelay();
    if (_disposed) return;
    _deviceMayDelay = mayDelay;
    try {
      final granted = await _notifications.hasPermission();
      if (_disposed) return;
      _noPermission = !granted;
    } on Exception {
      // Giữ giá trị cũ: không báo thiếu quyền khi không chắc.
    }
    notifyListeners();
  }

  /// Nhắc giờ đang bật mà máy chưa cho gửi thông báo: dòng "Nhắc giờ" ở tab Tôi báo, ưu tiên hơn "có thể trễ".
  bool get remindersNoPermission => notificationsEnabled && _noPermission;

  /// Nhắc giờ đang bật mà thông báo có thể trễ (đặc tả exact-reminder-notice); "Để sau" ở Hôm nay không đổi giá trị
  /// này.
  bool get remindersMayBeLate => LateReminderUseCase.mayBeLate(
    enabled: notificationsEnabled,
    hasScheduleToday: _today?.value.schedules.isNotEmpty ?? false,
    deviceMayDelay: _deviceMayDelay,
  );

  final JournalDayRepository? _journalDay;
  int _journalDays = 0;
  bool _disposed = false;

  Future<void> _loadJournalDays() async {
    final n = await _journalDay?.entryDayCount(atMost: backupRemindMinDays) ?? 0;
    if (_disposed || n == _journalDays) return;
    _journalDays = n;
    notifyListeners();
  }

  /// Lần sao lưu gần nhất của cả tệp và Drive, và có cần nhắc (đặc tả audit-decisions-2026-12, T1).
  BackupStatus get backupStatus => backupStatusFromUiState(_data.uiState, journalDays: _journalDays, now: clock.now());

  SettingsData get _data => _handle?.value ?? SettingsData.empty;

  /// null khi chưa xong Hồ sơ cơ thể.
  Profile? get profile => _data.profile;
  DayTimesSettings get dayTimes => _data.dayTimes;
  bool get notificationsEnabled => _data.notificationConsent != null;
  bool get hideCalories => _data.hideCalories ?? false;
  bool get showTipCard => _data.dayTimes.showTipCard;
  bool get showUpcomingDose => _data.uiState[UiStateKeys.upcomingDoseCard] != '0';
  bool get showWaterCard => _data.uiState[UiStateKeys.todayWaterCard] != '0';
  bool get showEnergyCard => _data.uiState[UiStateKeys.todayEnergyCard] != '0';
  bool get showActivityCard => _data.uiState[UiStateKeys.todayActivityCard] == '1';
  bool get showPlanCard => _data.uiState[UiStateKeys.todayPlanCard] != '0';

  /// Giao diện đang chọn; mặc định theo máy.
  /// Các mức của thanh cỡ chữ trên máy này.
  TextScales get textScales => _textScales?.value ?? TextScales.standard;
  final ValueListenable<TextScales>? _textScales;

  /// Cỡ chữ riêng đã chọn; null khi chưa chọn (dùng cỡ chữ của máy).
  double? get textScale => TextScales.fromStored(_data.uiState[UiStateKeys.textScale]);

  AppThemeMode get themeMode => AppThemeMode.fromStored(_data.uiState[UiStateKeys.themeMode]);

  /// Mặc định IU; chỉ µg khi người dùng chọn.
  bool get vitaminDIu => _data.uiState[UiStateKeys.vitaminDUnit] != 'ug';

  /// Nút tròn ở bên trái; mặc định bên phải.
  bool get fabLeft => _data.uiState[UiStateKeys.fabSide] == 'left';

  @override
  void dispose() {
    _disposed = true;
    _handle?.cancel();
    _textScales?.removeListener(notifyListeners);
    _today?.cancel();
    _household?.cancel();
    setHouseholdEnabled.dispose();
    setHideCalories.dispose();
    setShowTipCard.dispose();
    setShowUpcomingDose.dispose();
    setShowWaterCard.dispose();
    setShowEnergyCard.dispose();
    setShowActivityCard.dispose();
    setShowPlanCard.dispose();
    setVitaminDIu.dispose();
    setThemeMode.dispose();
    setTextScale.dispose();
    setFabLeft.dispose();
    super.dispose();
  }
}
