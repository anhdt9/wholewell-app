/// ViewModel của màn Giờ trong ngày (`Tôi -> Giờ trong ngày`, bước xác nhận lần đầu khi Đặt lịch), PR 6.8b.
///
/// Giữ bản nháp đọc một lần từ cài đặt; lưu thì đánh dấu đã xác nhận giờ trong ngày.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';

class DayTimesViewModel extends ChangeNotifier {
  DayTimesViewModel({required SettingsRepository settings}) : _settings = settings {
    save = Command0(_save);
    unawaited(_load());
  }

  final SettingsRepository _settings;
  bool _disposed = false;

  /// Lưu bản nháp (đánh dấu đã xác nhận).
  late final Command0<void> save;

  DayTimesSettings? _draft;

  /// Bản đọc lúc mở màn, để biết bản nháp đã bị sửa.
  DayTimesSettings? _initial;

  /// Đã đọc cài đặt; trước đó màn hiện vòng chờ.
  bool get loaded => _draft != null;

  /// Bản nháp đang sửa.
  DayTimesSettings get draft => _draft ?? const DayTimesSettings();

  /// Bản nháp đã khác bản đọc lúc mở.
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

  Future<void> _load() async {
    final s = await _settings.read();
    if (_disposed) return;
    _draft = s.dayTimes;
    _initial = s.dayTimes;
    notifyListeners();
  }

  Future<Result<void>> _save() => _settings.saveDayTimes(draft.copyWith(dayTimesConfirmed: true));

  @override
  void dispose() {
    _disposed = true;
    save.dispose();
    super.dispose();
  }
}
