/// Pha của một lần uống theo lịch so với giờ hiện tại: còn sớm, trong khung ±2 giờ, quá giờ, đã uống, đã bỏ qua.
/// Thẻ lần uống kế tiếp ở Hôm nay và màn Lần uống hôm nay dùng [classifyNextDosePhase], chỉ vào khung từ đúng giờ uống
/// (chủ dự án sửa 06/12/2026: màn danh sách trước đây mở nút "Đã uống" sớm 2 giờ).
library;

import 'package:journal_db/models.dart';

/// Giờ của lần theo lịch: ngày [day] (`YYYY-MM-DD`) lúc [timeOfDay] (phút trong ngày).
DateTime scheduledAt(String day, int timeOfDay) {
  final d = DateTime.parse(day);
  return DateTime(d.year, d.month, d.day, timeOfDay ~/ 60, timeOfDay % 60);
}

enum ScheduleWindowPhase { early, inWindow, overdue, taken, skipped }

/// Trạng thái chung của một giờ uống, cho dấu trên dòng thời gian: [overdue] có lần quá giờ chưa đánh
/// dấu; [due] có lần đang đến giờ; [upcoming] còn lần chưa tới giờ; [settled] đã đánh dấu hết nhưng có lần bỏ qua; [taken] đã uống hết. Dùng cho
/// lịch uống bổ sung và thời gian biểu uống nước.
enum DoseSlotStatus { overdue, due, upcoming, settled, taken }

ScheduleWindowPhase classifySchedulePhase({
  required Schedule schedule,
  required String scheduleDay,
  required DateTime now,
  Occurrence? occurrence,
}) {
  if (occurrence != null) {
    return occurrence.status == OccurrenceStatus.taken ? ScheduleWindowPhase.taken : ScheduleWindowPhase.skipped;
  }
  // Lịch không giờ cố định: lúc nào trong ngày cũng đánh dấu được.
  if (schedule.anytime) return ScheduleWindowPhase.inWindow;
  final diffMin = now.difference(_scheduledAt(scheduleDay, schedule.timeOfDay)).inMinutes;
  if (diffMin < -120) return ScheduleWindowPhase.early;
  if (diffMin <= 120) return ScheduleWindowPhase.inWindow;
  return ScheduleWindowPhase.overdue;
}

/// Pha của thẻ lần uống kế tiếp ở Hôm nay (lần chưa đánh dấu): nút "Đã uống" chỉ hiện từ đúng giờ uống tới hết khung
/// (+2 giờ), để đánh dấu lần đã uống mà quên ghi; trước giờ uống là "còn sớm" dù đã trong khung ±2 giờ (chủ dự án duyệt
/// 05/12/2026). Màn Lần uống hôm nay giữ khung ±2 giờ.
ScheduleWindowPhase classifyNextDosePhase({
  required Schedule schedule,
  required String scheduleDay,
  required DateTime now,
}) {
  // Lịch không giờ cố định: lúc nào trong ngày cũng đánh dấu được.
  if (schedule.anytime) return ScheduleWindowPhase.inWindow;
  if (now.isBefore(_scheduledAt(scheduleDay, schedule.timeOfDay))) return ScheduleWindowPhase.early;
  return classifySchedulePhase(schedule: schedule, scheduleDay: scheduleDay, now: now);
}

/// Lần [timeOfDay] của ngày [day] đã quá giờ hơn 2 giờ lúc [now]: chưa đánh dấu thì là quên, giao diện làm nổi.
bool isDoseOverdue({required int timeOfDay, required String day, required DateTime now}) =>
    now.difference(scheduledAt(day, timeOfDay)).inMinutes > 120;

/// Giờ ghi khi bấm "Đã uống" lúc [now] cho giờ [timeOfDay] của ngày [day]: luôn là giờ lịch, vì bấm nút là đánh dấu lần
/// đã uống theo thời gian biểu; uống lệch giờ thì người dùng sửa sau (chủ dự án yêu cầu 02/01/2027). Bấm trước giờ lịch
/// ("Uống sớm?") thì là lúc bấm, không ghi giờ chưa tới. Lịch không giờ cố định không dùng hàm này ở màn: ghi lúc bấm.
DateTime doseTimeAtTap({required int timeOfDay, required String day, required DateTime now}) {
  final at = scheduledAt(day, timeOfDay);
  return now.isBefore(at) ? now : at;
}

/// Thẻ lần uống kế tiếp ở Hôm nay chỉ mời "Uống sớm?" trong 1 giờ trước giờ uống (chủ dự án yêu cầu 05/12/2026);
/// sớm hơn thì thẻ không có nút.
bool offersTakeEarly({required Schedule schedule, required String scheduleDay, required DateTime now}) =>
    _offersEarly(_scheduledAt(scheduleDay, schedule.timeOfDay), now);

bool _offersEarly(DateTime at, DateTime now) =>
    now.isBefore(at) && !now.isBefore(at.subtract(const Duration(hours: 1)));

/// Pha của một giờ uống nước (đặc tả water-schedule, mục Đánh dấu), tính theo giờ hẹn [timeOfDay] của ngày [day]: đã có
/// dấu thì đã uống hay đã bỏ qua; trước giờ hẹn là còn sớm ("Uống sớm?" chỉ trong 1 giờ trước, [offersWaterEarly]); từ
/// đúng giờ tới 2 giờ sau là trong khung ("Đã uống"); sau đó là quá giờ ("Đánh dấu"). Cùng mốc với thẻ lần uống kế tiếp.
ScheduleWindowPhase classifyWaterPhase({
  required int timeOfDay,
  required String day,
  required DateTime now,
  WaterOccurrence? occurrence,
}) {
  if (occurrence != null) {
    return occurrence.status == OccurrenceStatus.taken ? ScheduleWindowPhase.taken : ScheduleWindowPhase.skipped;
  }
  final at = _scheduledAt(day, timeOfDay);
  if (now.isBefore(at)) return ScheduleWindowPhase.early;
  return now.difference(at).inMinutes <= 120 ? ScheduleWindowPhase.inWindow : ScheduleWindowPhase.overdue;
}

/// Giờ uống nước chưa tới chỉ mời "Uống sớm?" trong 1 giờ trước giờ hẹn; sớm hơn thì chỉ có "Bỏ qua".
bool offersWaterEarly({required int timeOfDay, required String day, required DateTime now}) =>
    _offersEarly(_scheduledAt(day, timeOfDay), now);

DateTime _scheduledAt(String day, int timeOfDay) {
  final p = day.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]), timeOfDay ~/ 60, timeOfDay % 60);
}

/// Thời điểm gần nhất sau [now] mà pha của một trong các giờ [timesOfDay] (phút trong ngày, lịch của ngày [now]) đổi,
/// kể cả 1 giờ trước giờ uống và đúng giờ uống (nút ở thẻ Hôm nay đổi lúc đó), hoặc nửa đêm kế tiếp (đổi ngày). Màn
/// hẹn giờ làm mới tới mốc này để nút và trạng thái tự đổi (rà soát 03/12, L1).
DateTime nextSchedulePhaseChange(Iterable<int> timesOfDay, DateTime now) {
  var next = DateTime(now.year, now.month, now.day + 1);
  for (final t in timesOfDay) {
    final at = DateTime(now.year, now.month, now.day, t ~/ 60, t % 60);
    // Trong khung khi số phút lệch (làm tròn về 0) trong [-120, 120]: vào khung ngay sau at − 121 phút, quá giờ từ
    // at + 121 phút.
    for (final b in [
      at.subtract(const Duration(minutes: 121, seconds: -1)),
      at.subtract(const Duration(hours: 1)),
      at,
      at.add(const Duration(minutes: 121)),
    ]) {
      if (b.isAfter(now) && b.isBefore(next)) next = b;
    }
  }
  return next;
}
