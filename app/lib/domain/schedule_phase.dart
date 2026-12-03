/// Pha của một lần uống theo lịch so với giờ hiện tại: còn sớm, trong khung ±2 giờ, quá giờ, đã uống, đã bỏ qua.
library;

import 'package:journal_db/models.dart';

enum ScheduleWindowPhase { early, inWindow, overdue, taken, skipped }

ScheduleWindowPhase classifySchedulePhase({
  required Schedule schedule,
  required String scheduleDay,
  required DateTime now,
  Occurrence? occurrence,
}) {
  if (occurrence != null) {
    return occurrence.status == OccurrenceStatus.taken ? ScheduleWindowPhase.taken : ScheduleWindowPhase.skipped;
  }
  final p = scheduleDay.split('-');
  final schedAt = DateTime(
    int.parse(p[0]),
    int.parse(p[1]),
    int.parse(p[2]),
    schedule.timeOfDay ~/ 60,
    schedule.timeOfDay % 60,
  );
  final diffMin = now.difference(schedAt).inMinutes;
  if (diffMin < -120) return ScheduleWindowPhase.early;
  if (diffMin <= 120) return ScheduleWindowPhase.inWindow;
  return ScheduleWindowPhase.overdue;
}

/// Thời điểm gần nhất sau [now] mà pha của một trong các giờ [timesOfDay] (phút trong ngày, lịch của ngày [now]) đổi,
/// hoặc nửa đêm kế tiếp (đổi ngày). Màn hẹn giờ làm mới tới mốc này để nút và trạng thái tự đổi (rà soát 03/12, L1).
DateTime nextSchedulePhaseChange(Iterable<int> timesOfDay, DateTime now) {
  var next = DateTime(now.year, now.month, now.day + 1);
  for (final t in timesOfDay) {
    final at = DateTime(now.year, now.month, now.day, t ~/ 60, t % 60);
    // Trong khung khi số phút lệch (làm tròn về 0) trong [-120, 120]: vào khung ngay sau at − 121 phút, quá giờ từ
    // at + 121 phút.
    for (final b in [at.subtract(const Duration(minutes: 121, seconds: -1)), at.add(const Duration(minutes: 121))]) {
      if (b.isAfter(now) && b.isBefore(next)) next = b;
    }
  }
  return next;
}
