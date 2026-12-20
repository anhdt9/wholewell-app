/// Kho dùng chung trong nhà (đặc tả kho-dung-chung): tóm tắt hôm nay, cảnh báo lịch theo người nhà, các dòng lịch sử
/// uống của một ngày. Thuần Dart, không đọc ghi gì.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'timetable.dart';
import 'use_cases/schedule_safety_use_case.dart';

/// Một lần theo lịch của người nhà: lịch, ngày (`YYYY-MM-DD`).
typedef MemberDose = ({Schedule schedule, String day});

/// Lúc tới giờ của lịch [s] vào ngày [day] (`YYYY-MM-DD`): lịch không giờ cố định tính từ đầu ngày (như tự trừ kho).
DateTime scheduleDueAt(Schedule s, String day) {
  final d = DateTime.parse(day);
  return s.anytime ? DateTime(d.year, d.month, d.day) : DateTime(d.year, d.month, d.day, 0, s.timeOfDay);
}

/// "Hôm nay: {done}/{total} lần": `total` là số lần hôm nay, `done` là số lần đã ghi đã uống (cùng số với kho và lịch
/// sử uống: lần tới giờ chỉ được tính sau khi đã tự trừ kho); `next` là giờ (phút trong ngày) của lần kế tiếp chưa tới,
/// null khi đã qua hết.
typedef MemberToday = ({int done, int total, int? next});

MemberToday memberToday(List<Schedule> upcoming, List<Occurrence> occurrences, DateTime now) {
  final today = dayKey(now);
  final taken = {
    for (final o in occurrences)
      if (o.status == OccurrenceStatus.taken) o.scheduleId,
  };
  var done = 0;
  var total = 0;
  int? next;
  for (final s in activeOn(upcoming, today)) {
    total++;
    if (taken.contains(s.id)) done++;
    if (scheduleDueAt(s, today).isAfter(now) && (next == null || s.timeOfDay < next)) next = s.timeOfDay;
  }
  return (done: done, total: total, next: next);
}

/// Lúc tới giờ kế tiếp, sau [now], của các lịch [schedules] trong hôm nay (để tự trừ kho khi app đang mở); null khi hôm
/// nay hết lần (qua 0 giờ thì tính lại).
DateTime? nextDueAfter(Iterable<Schedule> schedules, DateTime now) {
  final today = dayKey(now);
  DateTime? next;
  for (final s in activeOn(schedules, today)) {
    final at = scheduleDueAt(s, today);
    if (at.isAfter(now) && (next == null || at.isBefore(next))) next = at;
  }
  return next;
}

/// Số ngày xét khi kiểm lịch người nhà vượt giới hạn: đủ 7 thứ kể từ hôm nay.
const memberUlDays = 7;

/// Chất mà lịch của người nhà [member] vượt giới hạn an toàn theo tuổi, giới của họ (ngày nhiều nhất trong
/// [memberUlDays] ngày tới). Chưa so giới hạn thì rỗng.
List<UlFlag> memberUlFlags(
  ScheduleSafetyUseCase safety, {
  required HouseholdMember member,
  required List<Schedule> upcoming,
  required List<ProductSummary> products,
  required Map<int, List<ProductIngredient>> ingredients,
  required DateTime now,
}) {
  final subject = member.profile?.subjectAt(now);
  if (subject == null || upcoming.isEmpty) return const [];
  return safety.worstUlFlags(
    profile: subject,
    days: [
      for (var i = 0; i < memberUlDays; i++) activeOn(upcoming, dayKey(DateTime(now.year, now.month, now.day + i))),
    ],
    products: products,
    ingredients: ingredients,
  );
}

/// Số giờ khác nhau (lịch không giờ cố định tính một giờ chung) và số sản phẩm của các lịch [schedules].
({int hours, int products}) scheduleCounts(Iterable<Schedule> schedules) => (
  hours:
      {
        for (final s in schedules)
          if (!s.anytime) s.timeOfDay,
      }.length +
      (schedules.any((s) => s.anytime) ? 1 : 0),
  products: {for (final s in schedules) s.productId}.length,
);

/// Trạng thái một lần ở lịch sử uống: chưa tới giờ (chỉ hôm nay), đã uống (mặc định khi qua giờ), không uống.
enum MemberDoseState { notYet, taken, skipped }

/// Một dòng lịch sử uống: lịch, trạng thái, kho không đủ khi trừ.
typedef MemberDoseRow = ({Schedule schedule, MemberDoseState state, bool outOfStock});

/// Các lần theo lịch của ngày [day] theo giờ, từ lịch có hiệu lực ngày đó. Lần đã qua giờ mà chưa có dấu (chưa tự trừ,
/// hoặc ngoài quãng bật) hiện như không uống: tích vào thì mới ghi.
List<MemberDoseRow> memberDoseRows({
  required String day,
  required List<Schedule> schedules,
  required List<Occurrence> occurrences,
  required List<DoseEntry> doses,
  required Map<int, double> unitsPerServing,
  required DateTime now,
}) {
  final byId = {for (final o in occurrences) o.scheduleId: o};
  final dosesById = {for (final d in doses) d.id: d};
  final ordered = [...schedules]
    ..sort((a, b) {
      final c = (a.anytime ? -1 : a.timeOfDay).compareTo(b.anytime ? -1 : b.timeOfDay);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  return [
    for (final s in ordered)
      () {
        final o = byId[s.id];
        if (o == null && scheduleDueAt(s, day).isAfter(now)) {
          return (schedule: s, state: MemberDoseState.notYet, outOfStock: false);
        }
        if (o?.status == OccurrenceStatus.taken) {
          final dose = dosesById[o!.doseEntryId];
          final need = doseUnits(s.servings, unitsPerServing[s.productId] ?? 1);
          final deducted = dose?.deductions.fold<double>(0, (sum, x) => sum + x.amount) ?? need;
          return (schedule: s, state: MemberDoseState.taken, outOfStock: deducted + 1e-9 < need);
        }
        return (schedule: s, state: MemberDoseState.skipped, outOfStock: false);
      }(),
  ];
}

/// Lượng một người dùng một sản phẩm: `name` null là chủ máy; `weekly`: các ngày khác nhau, `units` là lượng một tuần.
typedef ProductUsage = ({String? name, double units, bool weekly});

/// Sản phẩm có lịch của ít nhất một người nhà trong [members]: mỗi sản phẩm kèm ai dùng, bao nhiêu (người nhà theo thứ tự,
/// chủ máy cuối, theo [ownerSchedules]). Sản phẩm chỉ chủ máy dùng không có trong kết quả.
Map<int, List<ProductUsage>> sharedUsages({
  required Iterable<({String name, List<Schedule> upcoming})> members,
  required List<Schedule> ownerSchedules,
  required Iterable<Product> products,
  required String today,
}) {
  final out = <int, List<ProductUsage>>{};
  for (final p in products) {
    final usages = <ProductUsage>[
      for (final m in members)
        if (productUsage(m.upcoming, p, today) case final u?) (name: m.name, units: u.units, weekly: u.weekly),
    ];
    if (usages.isEmpty) continue;
    if (productUsage(ownerSchedules, p, today) case final own?) {
      usages.add((name: null, units: own.units, weekly: own.weekly));
    }
    out[p.id] = usages;
  }
  return out;
}

/// Lượng mỗi ngày (hay mỗi tuần, khi các ngày khác nhau) của các lịch [schedules] của sản phẩm [product], tính trên 7
/// ngày từ [today]. null khi không có lịch nào chạy.
({double units, bool weekly})? productUsage(Iterable<Schedule> schedules, Product product, String today) {
  final t = DateTime.parse(today);
  final perDay = [
    for (var i = 0; i < 7; i++)
      activeOn(schedules, dayKey(DateTime(t.year, t.month, t.day + i)))
          .where((s) => s.productId == product.id)
          .fold<double>(0, (sum, s) => sum + doseUnits(s.servings, product.unitsPerServing)),
  ];
  final week = perDay.fold<double>(0, (a, b) => a + b);
  if (week <= 0) return null;
  final daily = perDay.every((u) => (u - perDay.first).abs() < 1e-9);
  return daily ? (units: perDay.first, weekly: false) : (units: week, weekly: true);
}
