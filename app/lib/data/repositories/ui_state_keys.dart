/// Khóa `ui_state` mà app đọc.
abstract final class UiStateKeys {
  /// Các loại lưu ý lịch đã "Đã hiểu" (`acknowledged_notices.dart`; tên khóa giữ từ bản cũ).
  static const acknowledgedScheduleNotices = 'dismissed_schedule_notice_sig';
  static const hiddenTipDay = 'hidden_tip_day';

  /// Chất vượt giới hạn an toàn đã đọc hôm nay: "{ngày}|{chất},{chất}" (đặc tả alerts-improve-1, mục D).
  static const seenUlNutrients = 'seen_ul_nutrients';

  /// Cách xếp Nhật ký ngày: `meal` (mặc định) hoặc `time` (đặc tả diary-sort).
  static const diarySort = 'diary_sort';

  /// Đơn vị hiện vitamin D: `ug` (mặc định) hoặc `iu` (đặc tả ui-batch-3, mục C).
  static const vitaminDUnit = 'unit_vitD';
  static const lastFileBackupAt = 'last_file_backup_at';
  static const lastDriveBackupAt = 'last_drive_backup_at';

  /// Nhắc sao lưu ẩn tới lúc này (mili giây UTC), sau khi chọn "Để sau" (đặc tả audit-decisions-2026-12, T1).
  static const backupReminderSnoozedUntil = 'backup_reminder_snoozed_until';

  /// Đã bấm "Để sau" ở thẻ "Nhắc giờ có thể trễ"; xóa khi thấy máy cho đặt báo thức chính xác (đặc tả
  /// exact-reminder-notice).
  static const lateReminderNoticeHidden = 'late_reminder_notice_hidden';

  /// Đã mở lời mời bật nhắc giờ sau khi đặt lịch: chỉ mời một lần (chủ dự án duyệt 17/12/2026, đặc tả flow-ux).
  static const remindersInvited = 'reminders_invited';

  /// `0`: đã tắt "Lần uống sắp tới" ở Tôi → Hiển thị, thẻ chỉ hiện từ đúng giờ uống; không có khóa là bật (đặc tả
  /// next-dose-card).
  static const upcomingDoseCard = 'upcoming_dose_card';

  /// `0`: đã tắt thẻ Nước uống ở Tôi → Hiển thị; không có khóa là bật (đặc tả today-compact, phần 4).
  static const todayWaterCard = 'today_water_card';

  /// `0`: đã tắt thẻ Năng lượng ở Tôi → Hiển thị; không có khóa là bật (đặc tả today-compact, phần 4).
  static const todayEnergyCard = 'today_energy_card';

  /// `1`: thẻ Vận động tuần này đang bật ở Tôi → Hiển thị; không có khóa là tắt. Người cài mới được bật lúc xong
  /// onboarding, người đã cài giữ tắt (đặc tả activity-weekly, câu hỏi 2).
  static const todayActivityCard = 'today_activity_card';

  /// `0`: đã tắt thẻ "Buổi tập theo lịch" ở Tôi → Hiển thị; không có khóa là bật (thiết kế planner, đợt 4).
  static const todayPlanCard = 'today_plan_card';

  /// `0`: đã tắt "Báo khi sản phẩm sắp hết" ở Tôi → Nhắc giờ; không có khóa là bật (đặc tả planner, đợt 2).
  static const lowStockNotice = 'low_stock_notice';

  /// `1`: đang bật "Đọc to khi đến giờ uống" ở Tôi → Nhắc giờ; không có khóa là tắt (đặc tả doc-to-nhac-uong).
  static const reminderSpeech = 'reminder_speech';

  /// Giao diện: `light` hoặc `dark`; không có khóa là theo máy (Tôi → Hiển thị, 06/12/2026).
  static const themeMode = 'theme_mode';

  /// Cỡ chữ riêng của app, hệ số như "1.15"; thiếu là dùng cỡ chữ của máy (đặc tả co-chu-rieng).
  static const textScale = 'text_scale';

  /// `left`: nút tròn ghi món, thêm sản phẩm ở bên trái (Tôi → Hiển thị, chủ dự án duyệt 11/12/2026); không có khóa là
  /// bên phải.
  static const fabSide = 'fab_side';

  /// Lần uống đã ẩn thẻ bằng ✕ khi chưa tới giờ: "{ngày}|{phút trong ngày}" (đặc tả next-dose-card).
  static const hiddenDoseSlot = 'hidden_dose_slot';
}
