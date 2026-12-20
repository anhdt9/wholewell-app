/// Qua ngày cho các màn kho dùng chung: hẹn gọi lại lúc 0 giờ khi màn đang mở. Timer có thể trễ khi máy ngủ, nên màn
/// gọi thêm `refresh` của ViewModel khi quay lại app.
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

class DayRollover {
  DayRollover(this._onNewDay) {
    _arm();
  }

  final VoidCallback _onNewDay;
  Timer? _timer;

  void _arm() {
    final now = clock.now();
    // Tính lại mốc mỗi lần, không hẹn chu kỳ 24 giờ (đúng cả ở nơi có đổi giờ mùa hè).
    final next = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(next.difference(now), () {
      _onNewDay();
      _arm();
    });
  }

  void cancel() => _timer?.cancel();
}
