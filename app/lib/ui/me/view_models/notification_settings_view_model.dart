/// ViewModel của màn Nhắc giờ (`Tôi -> Nhắc giờ`, màn xin đồng ý lần đầu sau khi đặt lịch), PR 6.8b.
///
/// Bật nhắc giờ: xin quyền rồi lưu đồng ý; `AppCoordinator` thấy đồng ý mới thì đặt lịch nhắc. Tắt: hủy lịch nhắc
/// trên máy rồi rút đồng ý. Quyền gửi thông báo và báo thức chính xác đọc lại sau mỗi thao tác.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart' show WaterSchedule, dayKey;

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/water_schedule_repository.dart';
import '../../../data/services/notification_service.dart';

class NotificationSettingsViewModel extends ChangeNotifier {
  NotificationSettingsViewModel({
    required SettingsRepository settings,
    required NotificationService notifications,
    WaterScheduleRepository? waterSchedule,
  }) : _settingsRepo = settings,
       _notifications = notifications {
    _settings = settings.watch(notifyListeners);
    _water = waterSchedule?.watchDay(dayKey(clock.now()), notifyListeners);
    enable = Command0(_enable);
    disable = Command0(_disable);
    setShowDetails = Command1(_setShowDetails);
    setLowStock = Command1(_settingsRepo.setLowStockNotice);
    unawaited(refreshPermissions());
  }

  /// Bản nội dung của đồng ý nhận thông báo. `notif-2` (10/12/2026): thêm nhắc uống nước, hiện giờ và lượng nước trên màn
  /// hình khóa; ai đã đồng ý `notif-1` thì giữ nguyên.
  static const consentVersion = 'notif-2';

  final SettingsRepository _settingsRepo;
  final NotificationService _notifications;
  late final CacheHandle<SettingsData> _settings;
  CacheHandle<WaterScheduleDay>? _water;
  bool _disposed = false;
  bool _hasPermission = true;
  bool _exactAlarmsOk = true;

  /// Bật nhắc giờ; kết quả `true` khi máy cho quyền gửi thông báo.
  late final Command0<bool> enable;

  /// Tắt nhắc giờ.
  late final Command0<void> disable;

  /// Hiện hay ẩn tên sản phẩm trên thông báo.
  late final Command1<void, bool> setShowDetails;

  /// Bật hay tắt thông báo "Có sản phẩm sắp hết" (đặc tả planner, đợt 2).
  late final Command1<void, bool> setLowStock;

  bool get enabled => _settings.value.notificationConsent != null;

  /// Có dòng "Thời gian biểu uống nước" (đặc tả water-schedule): khi app có thời gian biểu uống nước để mở.
  bool get hasWaterSchedule => _water != null;

  /// Thời gian biểu uống nước (dòng phụ "Đang bật · n giờ mỗi ngày", "Đang tắt", "Chưa có"); null khi chưa tạo.
  WaterSchedule? get waterSchedule => _water?.value.schedule;

  /// Thông báo "Có sản phẩm sắp hết" đang bật (mặc định bật; chỉ có tác dụng khi nhắc giờ bật).
  bool get lowStockNotice => _settings.value.uiState[UiStateKeys.lowStockNotice] != '0';
  bool get showDetails => _settings.value.dayTimes.reminderShowDetails;

  /// Máy cho quyền gửi thông báo (trước khi đọc xong thì coi là có, để không nháy cảnh báo).
  bool get hasPermission => _hasPermission;

  /// Máy cho đặt báo thức chính xác (tắt thì Android được hoãn thông báo, nhất là khi app đã đóng).
  bool get exactAlarmsOk => _exactAlarmsOk;

  /// Đã bật nhắc giờ và có quyền thông báo nhưng chưa được đặt báo thức chính xác: cần xin thêm.
  bool get needsExactAlarms => enabled && _hasPermission && !_exactAlarmsOk;

  /// Đang lưu một thay đổi bất kỳ của màn (bật, tắt, một công tắc): chạm thêm vào công tắc thì bỏ qua.
  bool get busy => enable.running || disable.running || setShowDetails.running || setLowStock.running;

  /// Đọc lại quyền gửi thông báo và báo thức chính xác.
  Future<void> refreshPermissions() async {
    final hasPerm = await _notifications.hasPermission();
    final exactOk = await _notifications.canScheduleExactAlarms();
    if (_disposed) return;
    _hasPermission = hasPerm;
    _exactAlarmsOk = exactOk;
    notifyListeners();
  }

  /// Mở cài đặt thông báo của hệ điều hành, quay lại thì đọc lại quyền.
  Future<void> openSystemSettings() async {
    await _notifications.openNotificationSettings();
    await refreshPermissions();
  }

  /// Mở màn cho phép báo thức chính xác. Cấp xong hệ thống báo cho phần native đặt lại chuông; màn đọc lại quyền khi
  /// người dùng quay lại app.
  Future<void> openExactAlarmSettings() async {
    await _notifications.openExactAlarmSettings();
    await refreshPermissions();
  }

  Future<Result<bool>> _enable() async {
    final granted = await _notifications.requestPermission();
    final saved = await _settingsRepo.grantNotificationConsent(consentVersion);
    await refreshPermissions();
    return switch (saved) {
      Ok() => Result.ok(granted),
      Err(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _disable() async {
    await _notifications.syncSchedules(const []);
    final res = await _settingsRepo.withdrawNotificationConsent();
    await refreshPermissions();
    return res;
  }

  Future<Result<void>> _setShowDetails(bool show) =>
      _settingsRepo.saveDayTimes(_settings.value.dayTimes.copyWith(reminderShowDetails: show));

  @override
  void dispose() {
    _disposed = true;
    _settings.cancel();
    _water?.cancel();
    enable.dispose();
    disable.dispose();
    setShowDetails.dispose();
    setLowStock.dispose();
    super.dispose();
  }
}
