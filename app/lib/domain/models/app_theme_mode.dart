/// Giao diện của app: theo máy, sáng hay tối (Tôi → Hiển thị).
enum AppThemeMode {
  system,
  light,
  dark;

  /// Đọc giá trị đã lưu ở khóa `theme_mode` của `ui_state`; thiếu hay lạ thì theo máy.
  static AppThemeMode fromStored(String? value) => switch (value) {
    'light' => light,
    'dark' => dark,
    _ => system,
  };

  /// Giá trị lưu; null khi theo máy (xóa khóa).
  String? get stored => switch (this) {
    system => null,
    light => 'light',
    dark => 'dark',
  };
}
