/// Buổi theo lịch tập (đặc tả planner, đợt 4; thiết kế planner, "Đợt 4. Lịch tập"): buổi của một ngày và trạng thái,
/// buổi chưa đánh dấu của 7 ngày trước, các lịch còn hiện, giờ ghi khi bấm "Đã tập", tổng theo lịch của tuần.
///
/// Hàm thuần: nhận lịch, dấu bỏ qua và buổi tập đã ghi theo lịch (thường từ `WorkoutPlanRepository`).
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

/// Ngày cách [day] (`YYYY-MM-DD`) [delta] ngày.
String shiftDay(String day, int delta) {
  final p = day.split('-').map(int.parse).toList();
  return dayKey(DateTime(p[0], p[1], p[2] + delta, 12));
}

/// Lúc 00:00 của [day] (`YYYY-MM-DD`) theo giờ máy.
DateTime dayStart(String day) {
  final p = day.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// Tên hoạt động [code]: của thư viện, hay tự thêm (kể cả đã ẩn); không có thì chính mã.
String planActivityName(ReferencePack pack, List<CustomActivity> custom, String code) {
  if (pack.activities[code] case final a?) return a.nameVi;
  final id = customActivityIdOf(code);
  for (final c in custom) {
    if (c.id == id) return c.name;
  }
  return code;
}

enum PlanSessionStatus { pending, done, skipped }

/// Ghi một buổi theo lịch khác dự kiến: các hoạt động được tích và giờ bắt đầu.
typedef PlanSessionLog = ({PlanSession session, List<WorkoutPlanItem> items, DateTime at});

/// Một buổi theo lịch: lịch [plan] vào ngày [day], trạng thái và các buổi tập đã ghi thuộc nó.
class PlanSession {
  final WorkoutPlan plan;
  final String day;
  final PlanSessionStatus status;

  /// Buổi tập đã ghi thuộc buổi này (đã tập khi khác rỗng), theo giờ.
  final List<WorkoutRecord> logged;

  const PlanSession(this.plan, this.day, this.status, this.logged);

  WorkoutPlanSession get ref => (planId: plan.id, day: day);

  /// Giờ của buổi theo lịch.
  DateTime get scheduledAt => dayStart(day).add(Duration(minutes: plan.timeOfDay));

  /// Giờ bắt đầu của buổi đã tập (sớm nhất); null khi chưa tập.
  DateTime? get doneAt => logged.isEmpty ? null : logged.first.startAt;

  /// Tổng phút đã ghi.
  double get loggedMinutes => logged.fold(0, (sum, w) => sum + w.workout.minutes);
}

/// Các buổi của [day], theo giờ rồi mã lịch.
List<PlanSession> planSessionsOn(
  String day, {
  required List<WorkoutPlan> plans,
  required List<WorkoutPlanSkip> skips,
  required List<WorkoutRecord> logged,
}) {
  final skipped = {
    for (final s in skips)
      if (s.day == day) s.planId,
  };
  final byPlan = <int, List<WorkoutRecord>>{};
  for (final w in logged) {
    final p = w.plan;
    if (p != null && p.day == day) (byPlan[p.planId] ??= []).add(w);
  }
  final sessions =
      [
        for (final p in plans)
          if (p.runsOn(day) || byPlan.containsKey(p.id))
            PlanSession(
              p,
              day,
              byPlan.containsKey(p.id)
                  ? PlanSessionStatus.done
                  : skipped.contains(p.id)
                  ? PlanSessionStatus.skipped
                  : PlanSessionStatus.pending,
              [...?byPlan[p.id]]..sort((a, b) => a.startAt.compareTo(b.startAt)),
            ),
      ]..sort(
        (a, b) => a.plan.timeOfDay != b.plan.timeOfDay
            ? a.plan.timeOfDay.compareTo(b.plan.timeOfDay)
            : a.plan.id.compareTo(b.plan.id),
      );
  return sessions;
}

/// Buổi chưa đánh dấu của [days] ngày trước [today], mới nhất trước.
List<PlanSession> unmarkedPlanSessions(
  String today, {
  required List<WorkoutPlan> plans,
  required List<WorkoutPlanSkip> skips,
  required List<WorkoutRecord> logged,
  int days = 7,
}) => [
  for (var d = 1; d <= days; d++)
    ...planSessionsOn(
      shiftDay(today, -d),
      plans: plans,
      skips: skips,
      logged: logged,
    ).where((s) => s.status == PlanSessionStatus.pending).toList().reversed,
];

/// Các lịch hiện ở "Các lịch": chưa hết hạn tính tới [today] (gồm lịch sắp bắt đầu) và chưa bị bản sửa thay (bản cũ
/// chỉ còn là lịch của buổi hôm nay đã đánh dấu), theo giờ rồi mã.
List<WorkoutPlan> listedPlans(List<WorkoutPlan> plans, String today) => [
  for (final p in plans)
    if (p.replacedBy == null && (p.validTo == null || p.validTo!.compareTo(today) > 0)) p,
];

/// Giờ ghi khi bấm "Đã tập" / "Tập sớm?": đã tới giờ của buổi thì theo giờ lịch, chưa tới (chỉ hôm nay) thì giờ hiện tại.
DateTime planLogTime(PlanSession s, DateTime now) {
  final at = s.scheduledAt;
  return at.isAfter(now) ? DateTime(now.year, now.month, now.day, now.hour, now.minute) : at;
}

/// Buổi tập theo lịch chưa đến giờ bắt đầu tại thời điểm [now].
bool isWorkoutSessionEarly(PlanSession s, DateTime now) => s.scheduledAt.isAfter(now);

/// Buổi tập của một hoạt động trong lịch, để tính calo hay tổng vận động; [custom] để lấy số của hoạt động tự thêm.
WorkoutEntry planItemEntry(WorkoutPlanItem item, String day, Map<int, CustomActivity> custom) {
  final id = customActivityIdOf(item.activityCode);
  return WorkoutEntry(
    activityCode: item.activityCode,
    minutes: item.minutes.toDouble(),
    day: day,
    custom: id == null ? null : custom[id]?.params,
  );
}

/// Tổng theo lịch của tuần chứa [today] (thứ hai tới chủ nhật), mọi buổi theo lịch kể cả ngày đã qua, không xét đã tập
/// hay chưa; `unknown` là số hoạt động chưa rõ mức gắng sức (không vào tổng).
({ActivitySummary summary, int unknown}) plannedWeek(
  ReferencePack pack,
  String today, {
  required List<WorkoutPlan> plans,
  required List<CustomActivity> custom,
}) {
  final monday = shiftDay(today, -weekdayIndexOf(today));
  final byId = {for (final c in custom) c.id: c};
  final entries = <WorkoutEntry>[];
  var unknown = 0;
  for (var i = 0; i < 7; i++) {
    final day = shiftDay(monday, i);
    for (final p in plans) {
      if (!p.runsOn(day)) continue;
      for (final item in p.items) {
        final e = planItemEntry(item, day, byId);
        if (e.custom == null && !pack.activities.containsKey(e.activityCode)) {
          unknown++;
        } else {
          entries.add(e);
        }
      }
    }
  }
  return (summary: activitySummary(pack, entries), unknown: unknown);
}

/// Buổi theo lịch chưa đánh dấu trong [sessions] có hoạt động [activityCode], gần [at] nhất; null khi không có. Dùng ở màn
/// Thêm buổi tập để hỏi "Thay cho buổi theo lịch" hay "Ghi thêm".
PlanSession? matchingPlanSession(List<PlanSession> sessions, String activityCode, DateTime at) {
  PlanSession? best;
  Duration? bestGap;
  for (final s in sessions) {
    if (s.status != PlanSessionStatus.pending || !s.plan.items.any((i) => i.activityCode == activityCode)) continue;
    final gap = s.scheduledAt.difference(at).abs();
    if (bestGap == null || gap < bestGap) {
      best = s;
      bestGap = gap;
    }
  }
  return best;
}

/// Buổi [session] gần giờ [at]: lệch không quá 2 giờ, như ghi lần uống gần giờ lịch ([scheduleMatchWindowMinutes]). Ghi
/// nhanh chỉ đánh dấu buổi gần giờ; Thêm buổi tập chọn sẵn "Thay cho buổi theo lịch" khi gần giờ, xa hơn chọn sẵn "Ghi
/// thêm" (đặc tả kiem-toan-s24-muc-2-9-10, mục 9).
bool isNearPlanSession(PlanSession session, DateTime at) =>
    session.scheduledAt.difference(at).abs() <= const Duration(minutes: scheduleMatchWindowMinutes);

/// Lịch tập có nhắc, chưa kết thúc tính tới [today] (gồm lịch sắp bắt đầu): phần native chọn lịch theo ngày chuông kêu.
List<WorkoutPlan> remindedPlans(List<WorkoutPlan> plans, String today) => [
  for (final p in plans)
    if (p.remind && (p.validTo == null || p.validTo!.compareTo(today) > 0)) p,
];

/// Mã các lịch đã đánh dấu (đã tập hay bỏ qua) trong [day]: chuông ngày đó bỏ qua các lịch này.
List<int> handledPlanIds(
  String day, {
  required List<WorkoutPlan> plans,
  required List<WorkoutPlanSkip> skips,
  required List<WorkoutRecord> logged,
}) => [
  for (final s in planSessionsOn(day, plans: plans, skips: skips, logged: logged))
    if (s.status != PlanSessionStatus.pending) s.plan.id,
];
