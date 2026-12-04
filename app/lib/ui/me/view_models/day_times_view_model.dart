/// ViewModel của màn Giờ trong ngày (`Tôi -> Giờ trong ngày`, bước xác nhận lần đầu khi Đặt lịch), PR 6.8b.
///
/// Bản nháp lấy từ cache cài đặt; lưu thì đánh dấu đã xác nhận giờ trong ngày.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';

class DayTimesViewModel extends ChangeNotifier {
  DayTimesViewModel({required SettingsRepository settings}) : _settings = settings {
    save = Command0(_save);
    _handle = settings.watch(_follow);
    _follow();
  }

  final SettingsRepository _settings;
  CacheHandle<SettingsData>? _handle;

  /// Lưu bản nháp (đánh dấu đã xác nhận).
  late final Command0<void> save;

  DayTimesSettings? _draft;

  /// Giờ đang lưu trong cài đặt, để biết bản nháp đã bị sửa.
  DayTimesSettings? _initial;

  /// Đã có cài đặt; trước đó màn hiện vòng chờ.
  bool get loaded => _draft != null;

  /// Bản nháp đang sửa.
  DayTimesSettings get draft => _draft ?? const DayTimesSettings();

  /// Bản nháp đã khác giờ đang lưu.
  bool get hasChanges {
    final initial = _initial;
    return initial != null && _editable(draft) != _editable(initial);
  }

  /// Phần màn này sửa được, so theo giá trị.
  static Object _editable(DayTimesSettings s) =>
      (s.wake, s.breakfast, s.lunch, s.dinner, s.sleep, s.hasBreakfast, s.hasLunch, s.hasDinner);

  /// Đã tắt cả 3 bữa chính (món mới mặc định vào bữa phụ).
  bool get allMealsOff => !draft.hasBreakfast && !draft.hasLunch && !draft.hasDinner;

  /// Đổi bản nháp (chưa lưu).
  void update(DayTimesSettings Function(DayTimesSettings current) change) {
    if (!loaded || save.running) return;
    _draft = change(draft);
    notifyListeners();
  }

  /// Theo cài đặt cho tới khi người dùng sửa. Cache đã có thì lấy ngay trong hàm dựng: hiệu ứng chuyển màn chụp khung
  /// đầu và giữ tới hết hiệu ứng, nên khung đầu trống làm màn như mở chậm (chủ dự án báo 04/12/2026).
  void _follow() {
    final handle = _handle;
    if (handle == null || !handle.loaded || hasChanges) return;
    _initial = _draft = handle.value.dayTimes;
    notifyListeners();
  }

  Future<Result<void>> _save() => _settings.saveDayTimes(draft.copyWith(dayTimesConfirmed: true));

  @override
  void dispose() {
    _handle?.cancel();
    save.dispose();
    super.dispose();
  }
}
