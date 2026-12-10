/// Thời gian biểu uống nước (đặc tả water-schedule): các giờ của Tạo nhanh. Pha của từng giờ ở `schedule_phase.dart`.
library;

/// Các mức "Cách nhau" của Tạo nhanh (phút): 1 giờ, 1,5 giờ, 2 giờ, 3 giờ.
const waterQuickIntervals = [60, 90, 120, 180];

/// "Cách nhau" sẵn khi mở Tạo nhanh: 2 giờ.
const waterDefaultInterval = 120;

/// Các giờ của Tạo nhanh từ [from] tới [to] (phút trong ngày), cách nhau [interval] phút; giờ cuối không vượt [to].
/// [to] sớm hơn [from] thì không có giờ nào (màn báo lỗi dưới ô "Đến").
List<int> waterQuickTimes(int from, int to, int interval) {
  if (interval <= 0) throw ArgumentError.value(interval, 'interval');
  return [for (var t = from; t <= to; t += interval) t];
}
