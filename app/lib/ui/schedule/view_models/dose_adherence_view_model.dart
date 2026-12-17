/// ViewModel của màn Xem lại lịch uống (đặc tả dose-adherence): khoảng 7 hoặc 30 ngày kết thúc ở hôm qua, tổng, mỗi lịch
/// một khối với lưới ngày. Đọc một lần 30 ngày; đổi khoảng chỉ tính lại.
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/dose_adherence_use_case.dart';
import '../../core/midnight_timer.dart';

export '../../../domain/use_cases/dose_adherence_use_case.dart' show AdherenceRow, AdherenceStatus, DoseAdherence;

class DoseAdherenceViewModel extends ChangeNotifier {
  DoseAdherenceViewModel({required ScheduleRepository schedules})
    : _schedules = schedules,
      today = dayKey(clock.now()) {
    _data = schedules.watchAdherence(today, notifyListeners);
    _midnight = MidnightTimer(_rollDay);
  }

  final ScheduleRepository _schedules;
  late final MidnightTimer _midnight;

  /// Qua 0 giờ: khoảng kết thúc ở hôm qua mới.
  void _rollDay() {
    today = dayKey(clock.now());
    final old = _data;
    _data = _schedules.watchAdherence(today, notifyListeners);
    old.cancel();
    notifyListeners();
  }

  /// Hôm nay (`YYYY-MM-DD`); khoảng kết thúc ở ngày trước đó.
  String today;

  late CacheHandle<AdherenceData> _data;
  bool _disposed = false;

  /// Khoảng đã chọn, nhớ khi app còn mở (thiết kế: mặc định 7 ngày).
  static int _rememberedDays = 7;

  int get days => _rememberedDays;

  @visibleForTesting
  static void resetRememberedDays() => _rememberedDays = 7;

  void setDays(int days) {
    if (days == _rememberedDays) return;
    _rememberedDays = days;
    notifyListeners();
  }

  bool get loaded => _data.loaded;
  bool get failed => _data.error != null;

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    try {
      await _data.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    if (!_disposed) notifyListeners();
  }

  AdherenceData? _memoData;
  int? _memoDays;
  DoseAdherence? _memo;

  DoseAdherence get adherence {
    final data = _data.value;
    if (identical(data, _memoData) && _memoDays == days && _memo != null) return _memo!;
    _memoData = data;
    _memoDays = days;
    return _memo = const DoseAdherenceUseCase().build(data, today: today, days: days);
  }

  /// Ô chưa đánh dấu của [row] ở ngày [day] mở được màn "Lần chưa đánh dấu": lịch có giờ và ngày nằm trong
  /// [unmarkedDays] ngày trước hôm nay (màn đó chỉ có các ngày này).
  bool canMark(AdherenceRow row, String day) {
    if (row.timeOfDay == null) return false;
    final t = DateTime.parse(today);
    final first = dayKey(DateTime(t.year, t.month, t.day - unmarkedDays, 12));
    return day.compareTo(first) >= 0 && day.compareTo(today) < 0;
  }

  @override
  void dispose() {
    _disposed = true;
    _midnight.cancel();
    _data.cancel();
    super.dispose();
  }
}
