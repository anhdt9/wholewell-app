/// Ngày đang xem (refactor-plan 3.2, PR 5a-3a): chỉ giữ trong bộ nhớ, không đọc CSDL.
///
/// Một chỗ giữ ngày cho mọi màn, để màn cũ (`DiaryController`) và màn mới không lệch ngày. Repository khác nhận
/// `day` làm tham số; ViewModel hoặc use case đọc ngày ở đây rồi truyền vào.
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

abstract interface class ViewedDayRepository implements Listenable {
  /// Ngày đang xem (chỉ ngày, 0 giờ theo giờ máy).
  DateTime get day;

  /// Đổi ngày đang xem; báo người nghe khi ngày thực sự đổi.
  void setDay(DateTime d);
}

class InMemoryViewedDayRepository extends ChangeNotifier implements ViewedDayRepository {
  InMemoryViewedDayRepository({DateTime? initialDay}) : _day = _dateOnly(initialDay ?? clock.now());

  DateTime _day;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  DateTime get day => _day;

  @override
  void setDay(DateTime d) {
    final next = _dateOnly(d);
    if (next == _day) return;
    _day = next;
    notifyListeners();
  }
}
