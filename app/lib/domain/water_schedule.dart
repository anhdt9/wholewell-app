/// Thời gian biểu uống nước (đặc tả water-schedule): các giờ của Tạo nhanh, trạng thái từng giờ trong ngày. Luật khung
/// giờ ở `schedule_phase.dart`.
library;

import 'package:journal_db/models.dart';

import 'schedule_phase.dart';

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

/// Một giờ uống nước trong một ngày: giờ, dấu (nếu có) và pha lúc đang xem.
class WaterSlotState {
  const WaterSlotState({required this.slot, required this.mark, required this.phase, required this.offersEarly});

  final WaterSlot slot;
  final WaterOccurrence? mark;
  final ScheduleWindowPhase phase;

  /// Chưa tới giờ, trong 1 giờ trước giờ hẹn: mời "Uống sớm?".
  final bool offersEarly;
}

/// Các giờ có hiệu lực vào [day] (theo giờ), kèm dấu trong [marks] và pha lúc [now].
List<WaterSlotState> waterSlotStates(WaterSchedule schedule, List<WaterOccurrence> marks, String day, DateTime now) {
  final byId = {
    for (final m in marks)
      if (m.day == day) m.slotId: m,
  };
  return [
    for (final s in schedule.slotsOn(day))
      WaterSlotState(
        slot: s,
        mark: byId[s.id],
        phase: classifyWaterPhase(timeOfDay: s.timeOfDay, day: day, now: now, occurrence: byId[s.id]),
        offersEarly: byId[s.id] == null && offersWaterEarly(timeOfDay: s.timeOfDay, day: day, now: now),
      ),
  ];
}

/// Giờ thẻ Nước hỏi "Đã uống": giờ muộn nhất đang trong khung (từ đúng giờ tới 2 giờ sau), chưa đánh dấu. Giờ trước đó
/// vẫn đánh dấu được ở màn thời gian biểu.
WaterSlotState? waterSlotDue(List<WaterSlotState> states) {
  WaterSlotState? due;
  for (final s in states) {
    if (s.phase == ScheduleWindowPhase.inWindow) due = s;
  }
  return due;
}

/// Giờ chưa đánh dấu kế tiếp, chưa tới giờ (đuôi "Lần tới" của thẻ Nước).
WaterSlotState? waterSlotNext(List<WaterSlotState> states) {
  for (final s in states) {
    if (s.phase == ScheduleWindowPhase.early) return s;
  }
  return null;
}
