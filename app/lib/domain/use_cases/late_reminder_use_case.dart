/// "Nhắc giờ có thể trễ" (đặc tả exact-reminder-notice), dùng chung cho Hôm nay và tab Tôi: đã bật nhắc giờ, có quyền
/// gửi thông báo, hôm nay có lịch uống và máy chưa cho đặt báo thức chính xác.
library;

import '../../data/repositories/settings_repository.dart';
import '../../data/services/notification_service.dart';

class LateReminderUseCase {
  const LateReminderUseCase({required NotificationService notifications, required SettingsRepository settings})
    : _notifications = notifications,
      _settings = settings;

  final NotificationService _notifications;
  final SettingsRepository _settings;

  /// Đủ cả bốn điều kiện; [deviceMayDelay] là kết quả của [readDeviceMayDelay].
  static bool mayBeLate({required bool enabled, required bool hasScheduleToday, required bool deviceMayDelay}) =>
      enabled && hasScheduleToday && deviceMayDelay;

  /// Đọc quyền của máy: true khi thông báo nhắc có thể bị hoãn, tức có quyền gửi thông báo mà chưa được đặt báo thức
  /// chính xác (Android 11 trở xuống luôn được). Đọc lỗi thì coi như đã được cấp. Thấy đã được cấp thì bỏ ghi nhớ
  /// "Để sau", để lúc quyền bị thu hồi thẻ hiện lại.
  Future<bool> readDeviceMayDelay() async {
    try {
      if (!await _notifications.canScheduleExactAlarms()) return await _notifications.hasPermission();
    } on Exception {
      return false;
    }
    await _settings.setLateReminderNoticeHidden(hidden: false);
    return false;
  }

  /// Mở màn cho phép đặt báo thức chính xác trong cài đặt của máy.
  Future<void> openExactAlarmSettings() => _notifications.openExactAlarmSettings();
}
