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
