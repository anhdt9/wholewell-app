/// Khóa `ui_state` mà app đọc.
abstract final class UiStateKeys {
  static const dismissedScheduleNoticeSig = 'dismissed_schedule_notice_sig';
  static const hiddenTipDay = 'hidden_tip_day';

  /// Chất vượt giới hạn an toàn đã đọc hôm nay: "{ngày}|{chất},{chất}" (đặc tả alerts-improve-1, mục D).
  static const seenUlNutrients = 'seen_ul_nutrients';

  /// Cách xếp tab Nhật ký: `meal` (mặc định) hoặc `time` (đặc tả diary-sort).
  static const diarySort = 'diary_sort';

  /// Đơn vị hiện vitamin D: `ug` (mặc định) hoặc `iu` (đặc tả ui-batch-3, mục C).
  static const vitaminDUnit = 'unit_vitD';
  static const lastFileBackupAt = 'last_file_backup_at';
  static const lastDriveBackupAt = 'last_drive_backup_at';
}
