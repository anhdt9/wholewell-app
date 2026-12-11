/// Năng lượng: EER (NASEM 2023), calo vận động theo MET, phút vận động và tập tăng cơ.
library;

import 'dri.dart';
import 'models.dart';
import 'reference_pack.dart';

String _levelKey(ActivityLevel l) => switch (l) {
  ActivityLevel.inactive => 'inactive',
  ActivityLevel.lowActive => 'lowActive',
  ActivityLevel.active => 'active',
  ActivityLevel.veryActive => 'veryActive',
};

String _bmiKey(BmiClass b) => switch (b) {
  BmiClass.underweight => 'underweight',
  BmiClass.normal => 'normal',
  BmiClass.overweight => 'overweight',
  BmiClass.obese => 'obese',
};

double _tee(EerCoef c, Profile p, {int gestWeek = 0}) =>
    c.a + c.age * p.ageYears + c.height * p.heightCm + c.weight * p.weightKg + c.gestWeek * gestWeek;

/// Mục tiêu calo mỗi ngày (kcal, làm tròn số nguyên). Mức giữ cân.
///
/// Ném [NotComputed] khi nhóm tuổi trong gói chưa hỗ trợ EER hoặc thiếu tuần thai/BMI.
int eerKcal(ReferencePack pack, Profile p) {
  final group = driGroupDefFor(pack, p);
  if (group.eerType == EerType.none) {
    throw const NotComputed(NotComputedReason.eerUnderAge19);
  }
  final level = _levelKey(p.activityLevel);
  final sexKey = p.sex == Sex.male ? 'male' : 'female';
  final double kcal;
  switch (group.eerType) {
    case EerType.none:
      throw const NotComputed(NotComputedReason.eerUnderAge19);
    case EerType.pregnant:
      final week = p.gestationWeek;
      if (week == null) throw const NotComputed(NotComputedReason.missingGestationWeek);
      if (week <= pack.firstTrimesterMaxWeek) {
        kcal = _tee(pack.eerAdult['female']![level]!, p);
      } else {
        final bmi = p.prePregnancyBmi;
        if (bmi == null) throw const NotComputed(NotComputedReason.missingPrePregnancyBmi);
        kcal = _tee(pack.eerPregnancy[level]!, p, gestWeek: week) + pack.pregnancyDeposition[_bmiKey(bmi)]!;
      }
    case EerType.lactating:
      final base = _tee(pack.eerAdult['female']![level]!, p);
      final m = p.monthsPostpartum ?? 0;
      if (m <= 6) {
        kcal = base + pack.lactation0to6.milk - pack.lactation0to6.mobilization;
      } else if (m <= 12) {
        kcal = base + pack.lactation7to12.milk - pack.lactation7to12.mobilization;
      } else {
        kcal = base;
      }
    case EerType.adult:
      kcal = _tee(pack.eerAdult[sexKey]![level]!, p);
  }
  return kcal.round();
}

/// kcal ≈ MET × cân nặng (kg) × số giờ. Hoạt động tự thêm: calo của 1 giờ người dùng nhập × số giờ, không theo cân nặng
/// (đặc tả custom-activity); để trống thì `NotComputed`.
double workoutKcal(ReferencePack pack, Profile p, WorkoutEntry w) {
  if (w.custom != null) {
    return customWorkoutKcal(w) ?? (throw const NotComputed(NotComputedReason.customActivityNoKcal));
  }
  final a = pack.activities[w.activityCode];
  if (a == null) throw const NotComputed(NotComputedReason.unknownActivity);
  return a.met * p.weightKg * (w.minutes / 60);
}

/// Calo của buổi tập hoạt động tự thêm (đặc tả custom-activity): calo của 1 giờ người dùng nhập × số giờ, không cần hồ
/// sơ; null khi không phải hoạt động tự thêm hay người dùng để trống số calo.
double? customWorkoutKcal(WorkoutEntry w) {
  final perHour = w.custom?.kcalPerHour;
  return perHour == null ? null : perHour * (w.minutes / 60);
}

class ActivityMinutes {
  final double moderate;
  final double vigorous;
  const ActivityMinutes(this.moderate, this.vigorous);

  /// Phút tương đương vừa: phút mạnh tính gấp đôi (như Physical Activity Guidelines).
  double get moderateEquivalent => moderate + 2 * vigorous;
}

class ActivitySummary {
  final double moderateMinutes;
  final double vigorousMinutes;
  final double moderateEquivalentMinutes;
  final int strengthDays;
  final Range weeklyModerateMinRange;
  final int strengthDaysTarget;
  final ActivityLevel suggestedLevel;

  const ActivitySummary({
    required this.moderateMinutes,
    required this.vigorousMinutes,
    required this.moderateEquivalentMinutes,
    required this.strengthDays,
    required this.weeklyModerateMinRange,
    required this.strengthDaysTarget,
    required this.suggestedLevel,
  });
}

/// Tổng hợp vận động theo Physical Activity Guidelines (phút vừa, mạnh, tương đương vừa, số ngày tập tăng cơ).
ActivitySummary activitySummary(ReferencePack pack, Iterable<WorkoutEntry> workouts, {int days = 7}) {
  var mod = 0.0;
  var vig = 0.0;
  final strengthDayKeys = <String>{};
  var anonIndex = 0;
  for (final w in workouts) {
    final WorkoutIntensity intensity;
    final bool strengthening;
    if (w.custom case final c?) {
      // Hoạt động tự thêm: mức gắng sức người dùng chọn (đặc tả custom-activity).
      intensity = c.intensity;
      strengthening = c.muscleStrengthening;
    } else if (pack.activities[w.activityCode] case final a?) {
      intensity = a.met >= pack.vigorousMinMet
          ? WorkoutIntensity.vigorous
          : a.met >= pack.moderateMinMet
          ? WorkoutIntensity.moderate
          : WorkoutIntensity.light;
      strengthening = a.muscleStrengthening;
    } else {
      continue;
    }
    switch (intensity) {
      case WorkoutIntensity.vigorous:
        vig += w.minutes;
      case WorkoutIntensity.moderate:
        mod += w.minutes;
      case WorkoutIntensity.light:
        break;
    }
    if (strengthening) {
      strengthDayKeys.add(w.day ?? '__anon_${anonIndex++}');
    }
  }
  final eq = mod + 2 * vig;
  final perDay = eq / days;
  final t = pack.palSuggestionThresholds;
  final ActivityLevel suggested;
  if (perDay >= t['veryActive']!) {
    suggested = ActivityLevel.veryActive;
  } else if (perDay >= t['active']!) {
    suggested = ActivityLevel.active;
  } else if (perDay >= t['lowActive']!) {
    suggested = ActivityLevel.lowActive;
  } else {
    suggested = ActivityLevel.inactive;
  }
  return ActivitySummary(
    moderateMinutes: mod,
    vigorousMinutes: vig,
    moderateEquivalentMinutes: eq,
    strengthDays: strengthDayKeys.length,
    weeklyModerateMinRange: pack.weeklyModerateMin,
    strengthDaysTarget: pack.strengthDaysPerWeek,
    suggestedLevel: suggested,
  );
}

/// Phút vận động vừa (3–5,9 MET) và mạnh (từ 6 MET).
ActivityMinutes activityMinutes(ReferencePack pack, Iterable<WorkoutEntry> ws) {
  final s = activitySummary(pack, ws);
  return ActivityMinutes(s.moderateMinutes, s.vigorousMinutes);
}

/// Gợi ý mức vận động kèm cơ sở của gợi ý, để giao diện nói rõ cho người dùng.
class ActivitySuggestion {
  const ActivitySuggestion({
    required this.level,
    required this.workoutCount,
    required this.moderateEquivalentMinPerDay,
  });

  final ActivityLevel level;
  final int workoutCount;

  /// Phút vận động vừa mỗi ngày (phút mạnh tính gấp đôi), làm tròn xuống để không hiện số của mức trên.
  final int moderateEquivalentMinPerDay;
}

/// Gợi ý mức vận động cho EER từ buổi tập trong [days] ngày gần nhất, trong đó [loggedDays] ngày có mục nhật ký.
///
/// null khi chưa đủ dữ liệu: ít ngày có ghi hơn mức tối thiểu của gói, hoặc không có buổi tập nào. Đây là quy tắc của
/// app (không phải chuẩn NASEM); người dùng tự xác nhận.
ActivitySuggestion? suggestActivityLevel(
  ReferencePack pack,
  Iterable<WorkoutEntry> lastDays, {
  required int loggedDays,
  int days = 7,
}) {
  final known = [
    for (final w in lastDays)
      if (w.custom != null || pack.activities.containsKey(w.activityCode)) w,
  ];
  if (loggedDays < pack.palSuggestionMinLoggedDays || known.isEmpty) return null;
  final s = activitySummary(pack, known, days: days);
  return ActivitySuggestion(
    level: s.suggestedLevel,
    workoutCount: known.length,
    moderateEquivalentMinPerDay: (s.moderateEquivalentMinutes / days).floor(),
  );
}
