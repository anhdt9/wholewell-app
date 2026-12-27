/// Đánh giá 5 quy tắc lịch từ gói dữ liệu và khớp lần uống vào khung ±2 giờ.
library;

import 'dri.dart';
import 'reference_pack.dart';

class MealTimes {
  final int? breakfast;
  final int? lunch;
  final int? dinner;

  const MealTimes({this.breakfast, this.lunch, this.dinner});
}

class ScheduledNutrient {
  final String nutrientId;
  final String form;
  final double amount;

  const ScheduledNutrient({required this.nutrientId, this.form = 'unknown', required this.amount});
}

/// Một lần uống của ngày đang xét.
class ScheduledDoseInput {
  final int scheduleId;
  final int productId;
  final int timeOfDay;
  final List<ScheduledNutrient> nutrients;

  /// Lịch này cũng chạy vào ngày liền trước, liền sau: lần 23:55 và lần 00:05 chỉ gần nhau khi thật sự ở hai ngày liền
  /// nhau (kiểm toán dinh dưỡng D17).
  final bool runsPreviousDay;
  final bool runsNextDay;

  const ScheduledDoseInput({
    required this.scheduleId,
    required this.productId,
    required this.timeOfDay,
    required this.nutrients,
    this.runsPreviousDay = true,
    this.runsNextDay = true,
  });

  bool _runsOn(int dayOffset) => switch (dayOffset) {
    0 => true,
    -1 => runsPreviousDay,
    1 => runsNextDay,
    _ => false,
  };
}

class ScheduleNotice {
  final String ruleId;
  final String severity; // 'notice' | 'suggestion'
  final int timeOfDay;
  final List<int> productIds;
  final bool uncertain;
  final String messageVi;

  const ScheduleNotice({
    required this.ruleId,
    required this.severity,
    required this.timeOfDay,
    required this.productIds,
    required this.uncertain,
    required this.messageVi,
  });
}

class ScheduleCandidate {
  final int scheduleId;
  final int productId;
  final String day; // YYYY-MM-DD
  final int timeOfDay;

  const ScheduleCandidate({
    required this.scheduleId,
    required this.productId,
    required this.day,
    required this.timeOfDay,
  });
}

class ScheduleMatch {
  final int scheduleId;
  final String day;

  const ScheduleMatch({required this.scheduleId, required this.day});
}

int _clockDiffMinutes(int a, int b) {
  final d = (a - b).abs() % 1440;
  return d < 1440 - d ? d : 1440 - d;
}

/// Hai lần uống cách nhau không quá [window] phút, có ít nhất một lần ở ngày đang xét.
bool _within(ScheduledDoseInput a, ScheduledDoseInput b, int window) {
  final gap = (a.timeOfDay - b.timeOfDay).abs();
  if (gap <= window) return true;
  if (1440 - gap > window) return false;
  final (early, late) = a.timeOfDay < b.timeOfDay ? (a, b) : (b, a);
  return late.runsPreviousDay || early.runsNextDay;
}

/// Đánh giá toàn bộ `scheduleRules` trong [pack] thuần bằng dữ liệu.
List<ScheduleNotice> evaluateScheduleRules(ReferencePack pack, MealTimes mealTimes, List<ScheduledDoseInput> doses) {
  final meals = <int>[
    if (mealTimes.breakfast != null) mealTimes.breakfast!,
    if (mealTimes.lunch != null) mealTimes.lunch!,
    if (mealTimes.dinner != null) mealTimes.dinner!,
  ];
  final out = <ScheduleNotice>[];

  for (final r in pack.scheduleRules) {
    final reqForms = r.forms.toSet();
    final window = r.windowMinutes;

    switch (r.type) {
      case 'single_dose_max':
        final targetNid = r.nutrients.first;
        final threshold = r.threshold ?? 0;
        final byTime = <int, ({double amount, Set<int> productIds})>{};
        for (final d in doses) {
          var total = 0.0;
          for (final item in d.nutrients) {
            if (item.nutrientId == targetNid && (reqForms.isEmpty || reqForms.contains(item.form))) {
              total += item.amount;
            }
          }
          if (total > 0) {
            final cur = byTime[d.timeOfDay] ?? (amount: 0.0, productIds: <int>{});
            cur.productIds.add(d.productId);
            byTime[d.timeOfDay] = (amount: cur.amount + total, productIds: cur.productIds);
          }
        }
        final times = byTime.keys.toList()..sort();
        for (final t in times) {
          final entry = byTime[t]!;
          if (exceedsLimit(entry.amount, threshold)) {
            final pids = entry.productIds.toList()..sort();
            out.add(
              ScheduleNotice(
                ruleId: r.id,
                severity: r.severity,
                timeOfDay: t,
                productIds: pids,
                uncertain: r.uncertain,
                messageVi: r.messageVi,
              ),
            );
          }
        }

      case 'take_with_meal':
        final targetNid = r.nutrients.first;
        for (final d in doses) {
          final matched = d.nutrients.any(
            (it) => it.nutrientId == targetNid && it.amount > 0 && (reqForms.isEmpty || reqForms.contains(it.form)),
          );
          if (!matched) continue;
          final nearMeal = meals.any((m) => _clockDiffMinutes(d.timeOfDay, m) <= window);
          if (!nearMeal) {
            out.add(
              ScheduleNotice(
                ruleId: r.id,
                severity: r.severity,
                timeOfDay: d.timeOfDay,
                productIds: [d.productId],
                uncertain: r.uncertain,
                messageVi: r.messageVi,
              ),
            );
          }
        }

      case 'co_timing_caution':
        final nA = r.nutrients[0];
        final nB = r.nutrients[1];
        final listA = [
          for (final d in doses)
            if (d.nutrients.any((it) => it.nutrientId == nA && it.amount > 0)) d,
        ];
        final listB = [
          for (final d in doses)
            if (d.nutrients.any((it) => it.nutrientId == nB && it.amount > 0)) d,
        ];
        // Mỗi cặp sản phẩm ở cùng cặp giờ một lưu ý (rà soát logic các luồng 17/12/2026, mục 9).
        final seen = <(int, int, int, int)>{};
        for (final da in listA) {
          for (final db in listB) {
            // Cùng một sản phẩm (vd. viên tổng hợp có cả canxi và sắt) thì không tách giờ được: bỏ qua (rà soát dinh
            // dưỡng thể thao 11/12/2026, mục 5).
            if (da.productId == db.productId) continue;
            if (_within(da, db, window)) {
              final lo = da.timeOfDay < db.timeOfDay ? da.timeOfDay : db.timeOfDay;
              final hi = da.timeOfDay < db.timeOfDay ? db.timeOfDay : da.timeOfDay;
              final pids = ({da.productId, db.productId}).toList()..sort();
              if (!seen.add((lo, hi, pids.first, pids.last))) continue;
              out.add(
                ScheduleNotice(
                  ruleId: r.id,
                  severity: r.severity,
                  timeOfDay: da.timeOfDay,
                  productIds: pids,
                  uncertain: r.uncertain,
                  messageVi: r.messageVi,
                ),
              );
            }
          }
        }

      case 'co_timing_threshold':
        final nTrigger = r.nutrients[0];
        final nAffected = r.nutrients[1];
        final threshold = r.threshold ?? 0;
        final listAff = [
          for (final d in doses)
            if (d.nutrients.any((it) => it.nutrientId == nAffected && it.amount > 0)) d,
        ];
        final listTrig = [
          for (final d in doses)
            if (d.nutrients.any((it) => it.nutrientId == nTrigger && it.amount > 0)) d,
        ];
        final seen = <String>{};
        for (final da in listAff) {
          // Lần này của ngày đang xét, rồi của ngày liền trước, liền sau (gần một lần của ngày đang xét qua nửa đêm).
          final found = <Set<int>>[];
          for (final day in const [0, -1, 1]) {
            if (!da._runsOn(day)) continue;
            // Các lần có chất gây ảnh hưởng quanh lần này: lệch bao nhiêu phút, lượng, sản phẩm, có ở ngày đang xét.
            final near = <({int offset, double amount, int productId, bool sameDay})>[];
            for (final dt in listTrig) {
              final offset = (dt.timeOfDay - da.timeOfDay + 720) % 1440 - 720;
              if (offset.abs() > window) continue;
              final minute = da.timeOfDay + offset;
              final doseDay = day + (minute < 0 ? -1 : (minute >= 1440 ? 1 : 0));
              if (!dt._runsOn(doseDay)) continue;
              var amount = 0.0;
              for (final it in dt.nutrients) {
                if (it.nutrientId == nTrigger) amount += it.amount;
              }
              near.add((offset: offset, amount: amount, productId: dt.productId, sameDay: doseDay == 0));
            }
            // Chỉ cộng các lần nằm gọn trong một khung `window` phút có lần này: sắt lúc 8 giờ và 10 giờ không cộng với
            // nhau dù cùng cách kẽm lúc 9 giờ 60 phút (kiểm toán dinh dưỡng D17).
            final pids = <int>{da.productId};
            var touchesDay = day == 0;
            for (final start in {
              0,
              for (final n in near)
                if (n.offset < 0) n.offset,
            }) {
              final frame = near.where((n) => n.offset >= start && n.offset <= start + window).toList();
              final total = frame.fold(0.0, (sum, n) => sum + n.amount);
              if (exceedsLimit(threshold, total)) continue;
              pids.addAll(frame.map((n) => n.productId));
              touchesDay = touchesDay || frame.any((n) => n.sameDay);
            }
            // Cả hai chất chỉ nằm trong một sản phẩm thì không tách giờ được: bỏ qua, như canxi và sắt.
            if (touchesDay && pids.length > 1) found.add(pids);
          }
          for (final (i, pids) in found.indexed) {
            // Nhóm nằm gọn trong nhóm khác của cùng lần này thì không nêu riêng.
            if (found.any((o) => o.length > pids.length && o.containsAll(pids))) continue;
            if (found.take(i).any((o) => o.length == pids.length && o.containsAll(pids))) continue;
            final sortedPids = pids.toList()..sort();
            if (!seen.add('${da.timeOfDay}|${sortedPids.join(',')}')) continue;
            out.add(
              ScheduleNotice(
                ruleId: r.id,
                severity: r.severity,
                timeOfDay: da.timeOfDay,
                productIds: sortedPids,
                uncertain: r.uncertain,
                messageVi: r.messageVi,
              ),
            );
          }
        }
    }
  }
  return out;
}

/// Khung "ghi gần giờ lịch" (quy tắc của app, đặc tả planner): lần ghi lệch giờ theo lịch không quá 2 giờ, tính cả hai
/// chiều, đúng 2 giờ vẫn tính. Ghi nhanh buổi tập dùng cùng khung (đặc tả kiem-toan-s24-muc-2-9-10, mục 9).
const scheduleMatchWindowMinutes = 120;

/// Khớp một lần ghi [doseAt] của [productId] với lần uống theo lịch chưa đánh dấu
/// trong khung ±2 giờ (kể cả lịch ngày trước kéo qua nửa đêm). Chọn lần gần giờ nhất.
ScheduleMatch? matchDoseToScheduleWindow(DateTime doseAt, int productId, List<ScheduleCandidate> unmarkedCandidates) {
  double? bestDiff;
  DateTime? bestSchedAt;
  ScheduleCandidate? best;

  for (final c in unmarkedCandidates) {
    if (c.productId != productId) continue;
    final parts = c.day.split('-');
    if (parts.length != 3) continue;
    final schedAt = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      c.timeOfDay ~/ 60,
      c.timeOfDay % 60,
    );
    final diffMin = doseAt.difference(schedAt).inSeconds.abs() / 60.0;
    if (diffMin <= scheduleMatchWindowMinutes + 1e-9) {
      final better =
          best == null ||
          diffMin < bestDiff! - 1e-9 ||
          ((diffMin - bestDiff).abs() <= 1e-9 &&
              (schedAt.isBefore(bestSchedAt!) ||
                  (schedAt.isAtSameMomentAs(bestSchedAt) && c.scheduleId < best.scheduleId)));
      if (better) {
        bestDiff = diffMin;
        bestSchedAt = schedAt;
        best = c;
      }
    }
  }
  return best == null ? null : ScheduleMatch(scheduleId: best.scheduleId, day: best.day);
}
