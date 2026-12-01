/// Khóa `ui_state` mà app đọc.
abstract final class UiStateKeys {
  static const dismissedScheduleNoticeSig = 'dismissed_schedule_notice_sig';
  static const hiddenTipDay = 'hidden_tip_day';

  /// Chất vượt giới hạn an toàn đã đọc hôm nay: "{ngày}|{chất},{chất}" (đặc tả alerts-improve-1, mục D).
  static const seenUlNutrients = 'seen_ul_nutrients';
  static const lastFileBackupAt = 'last_file_backup_at';
  static const lastDriveBackupAt = 'last_drive_backup_at';
}
