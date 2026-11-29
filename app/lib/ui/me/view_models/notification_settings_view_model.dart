/// ViewModel của màn Nhắc giờ (`Tôi -> Nhắc giờ`, màn xin đồng ý lần đầu sau khi đặt lịch), PR 6.8b.
///
/// Bật nhắc giờ: xin quyền rồi lưu đồng ý; `AppCoordinator` thấy đồng ý mới thì đặt lịch nhắc. Tắt: hủy lịch nhắc
/// trên máy rồi rút đồng ý. Quyền gửi thông báo và báo thức chính xác đọc lại sau mỗi thao tác.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../platform/notification_scheduler.dart';

class NotificationSettingsViewModel extends ChangeNotifier {
  NotificationSettingsViewModel({required SettingsRepository settings, required NotificationScheduler notifications})
    : _settingsRepo = settings,
      _notifications = notifications {
    _settings = settings.watch(notifyListeners);
    enable = Command0(_enable);
    disable = Command0(_disable);
    setShowDetails = Command1(_setShowDetails);
    unawaited(refreshPermissions());
  }

  /// Bản nội dung của đồng ý nhận thông báo.
  static const consentVersion = 'notif-1';

  final SettingsRepository _settingsRepo;
  final NotificationScheduler _notifications;
  late final CacheHandle<SettingsData> _settings;
  bool _disposed = false;
  bool _hasPermission = true;
  bool _exactAlarmsOk = true;

  /// Bật nhắc giờ; kết quả `true` khi máy cho quyền gửi thông báo.
  late final Command0<bool> enable;

  /// Tắt nhắc giờ.
  late final Command0<void> disable;

  /// Hiện hay ẩn tên sản phẩm trên thông báo.
  late final Command1<void, bool> setShowDetails;

  bool get enabled => _settings.value.notificationConsent != null;
  bool get showDetails => _settings.value.dayTimes.reminderShowDetails;

  /// Máy cho quyền gửi thông báo (trước khi đọc xong thì coi là có, để không nháy cảnh báo).
  bool get hasPermission => _hasPermission;

  /// Máy cho đặt báo thức chính xác (tắt thì thông báo có thể lệch vài phút).
  bool get exactAlarmsOk => _exactAlarmsOk;

  bool get busy => enable.running || disable.running || setShowDetails.running;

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
    enable.dispose();
    disable.dispose();
    setShowDetails.dispose();
    super.dispose();
  }
}
