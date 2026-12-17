/// Hẹn giờ 0 giờ cho ViewModel có "hôm nay": màn mở qua đêm tự chuyển sang ngày mới (rà soát luồng màn hình 17/12/2026,
/// mục 3.3).
library;

import 'dart:async';

import 'package:clock/clock.dart';

class MidnightTimer {
  MidnightTimer(this._onMidnight) {
    _arm();
  }

  final void Function() _onMidnight;
  Timer? _timer;

  /// Tính lại mốc mỗi lần, không hẹn chu kỳ 24 giờ (đúng cả ở nơi có đổi giờ mùa hè).
  void _arm() {
    final now = clock.now();
    _timer = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), () {
      _onMidnight();
      _arm();
    });
  }

  void cancel() => _timer?.cancel();
}
