/// Vận động theo tuần (đặc tả activity-weekly): buổi tập chia theo tuần lịch thứ hai tới chủ nhật, mỗi tuần tổng hợp
/// bằng `activitySummary` của engine (phút vừa, mạnh, tương đương vừa, số ngày tập tăng cơ theo Physical Activity
/// Guidelines). Không có quy tắc mới: mức khuyến nghị đọc từ gói dữ liệu.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

/// Thứ hai của tuần chứa [day] (chỉ ngày).
DateTime mondayOf(DateTime day) => DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));

/// Khoảng ngày (thứ hai đầu tiên, chủ nhật cuối cùng) của [weeks] tuần tới hết tuần chứa [day].
(DateTime from, DateTime to) activityWeeksRange(DateTime day, int weeks) {
  final monday = mondayOf(day);
  return (
    DateTime(monday.year, monday.month, monday.day - 7 * (weeks - 1)),
    DateTime(monday.year, monday.month, monday.day + 6),
  );
}

/// Một tuần: thứ hai [start], chủ nhật [end], tổng hợp [summary] và buổi tập [workouts] (cũ trước).
class ActivityWeekView {
  const ActivityWeekView({required this.start, required this.end, required this.summary, required this.workouts});

  final DateTime start;
  final DateTime end;
  final ActivitySummary summary;
  final List<WorkoutRecord> workouts;

  bool get isEmpty => workouts.isEmpty;
}

/// [weeks] tuần tới hết tuần chứa [day], tuần gần nhất trước. Buổi tập tính vào ngày bắt đầu ([WorkoutRecord.day]);
/// buổi ngoài khoảng bị bỏ qua.
List<ActivityWeekView> activityWeeks(ReferencePack pack, Iterable<WorkoutRecord> records, DateTime day, int weeks) {
  final monday = mondayOf(day);
  final starts = [for (var i = 0; i < weeks; i++) DateTime(monday.year, monday.month, monday.day - 7 * i)];
  final byWeek = [for (var i = 0; i < weeks; i++) <WorkoutRecord>[]];
  final sorted = [...records]..sort((a, b) => a.startAt.compareTo(b.startAt));
  for (final r in sorted) {
    final d = DateTime.parse(r.day);
    final i = starts.indexWhere((s) => !d.isBefore(s) && d.isBefore(DateTime(s.year, s.month, s.day + 7)));
    if (i >= 0) byWeek[i].add(r);
  }
  return [
    for (var i = 0; i < weeks; i++)
      ActivityWeekView(
        start: starts[i],
        end: DateTime(starts[i].year, starts[i].month, starts[i].day + 6),
        summary: activitySummary(pack, [for (final r in byWeek[i]) r.workout]),
        workouts: byWeek[i],
      ),
  ];
}

/// Mức gắng sức của một buổi tập theo cách `activitySummary` tính (hoạt động tự thêm: mức người dùng chọn; thư viện:
/// theo MET và ngưỡng của gói); null khi không biết hoạt động. `aerobic` là false khi chỉ tập tăng cơ (tạ, chống đẩy):
/// phút không tính vào phút vừa, mạnh.
({WorkoutIntensity intensity, bool strengthening, bool aerobic})? workoutIntensityOf(
  ReferencePack pack,
  WorkoutEntry w,
) {
  if (w.custom case final c?) return (intensity: c.intensity, strengthening: c.muscleStrengthening, aerobic: c.aerobic);
  final a = pack.activities[w.activityCode];
  if (a == null) return null;
  final intensity = a.met >= pack.vigorousMinMet
      ? WorkoutIntensity.vigorous
      : a.met >= pack.moderateMinMet
      ? WorkoutIntensity.moderate
      : WorkoutIntensity.light;
  return (intensity: intensity, strengthening: a.muscleStrengthening, aerobic: a.aerobic);
}
