/// Tổng hợp một ngày và trung bình 7 ngày: vi chất (2 tổng), UL, calo, tỷ lệ đạm/béo/bột đường, đường bổ sung.
library;

import 'dri.dart';
import 'energy.dart';
import 'models.dart';
import 'reference_pack.dart';

enum RangeStatus { below, within, above }

class MacroShare {
  final String macro; // protein | fat | carbohydrate
  final double grams;

  /// Phần của **tổng** năng lượng (đạm, béo, bột đường và cồn). null khi không đánh giá tỷ lệ
  /// ([NotComputedReason.incompleteMacroData], [NotComputedReason.noMacroEnergy]).
  final double? percentEnergy;
  final Range amdr;
  const MacroShare(this.macro, this.grams, this.percentEnergy, this.amdr);

  RangeStatus? get status {
    final p = percentEnergy;
    if (p == null) return null;
    return p < amdr.min ? RangeStatus.below : (p > amdr.max ? RangeStatus.above : RangeStatus.within);
  }
}

class NutrientStatus {
  final String nutrientId;
  final double totalAmount;
  final double foodAmount;
  final double fortifiedAmount;
  final double supplementAmount;
  final Target? target;
  final double? ul;
  final double ulAmount;
  final UlScope ulScope;
  final String? ulNutrientId;

  const NutrientStatus({
    required this.nutrientId,
    required this.totalAmount,
    required this.foodAmount,
    required this.fortifiedAmount,
    required this.supplementAmount,
    required this.target,
    required this.ul,
    required this.ulAmount,
    required this.ulScope,
    required this.ulNutrientId,
  });

  /// Vượt giới hạn an toàn (cùng phép so với cờ của `checkUlDay`).
  bool get exceedsUl => ul != null && exceedsLimit(ulAmount, ul!);

  double get amount => totalAmount;
  double? get percentOfTarget => target == null || target!.value == 0 ? null : totalAmount / target!.value * 100;
}

class MealSugarAlert {
  final MealSlot meal;
  final double grams;
  final DateTime? startAt;
  final DateTime? endAt;
  final List<String> labels;

  const MealSugarAlert({required this.meal, required this.grams, this.startAt, this.endAt, required this.labels});
}

class SugarCheck {
  final double addedSugarG;

  /// Chỉ để hiển thị; Dietary Guidelines 2025–2030 không đặt giới hạn theo % năng lượng/ngày.
  final double percentEnergy;
  final List<MealSugarAlert> mealsOverLimit;
  final List<String> unknownSugarFoods;

  const SugarCheck(this.addedSugarG, this.percentEnergy, this.mealsOverLimit, [this.unknownSugarFoods = const []]);
}

class DailyReport {
  final double energyInKcal;

  /// null khi EER chưa tính được; xem [eerNotComputed].
  final int? eerKcal;
  final NotComputedReason? eerNotComputed;
  final double energyOutWorkoutKcal;
  final List<MacroShare> macros;

  /// Khác null khi tỷ lệ trong [macros] không được đánh giá; số gam đã biết vẫn có.
  final NotComputedReason? macroRatioNotComputed;

  /// Phần của tổng năng lượng đến từ cồn (đặc tả ruou-bia-nang-luong); cùng [macros] cộng lại 100%. Không có mức khuyến
  /// nghị. null khi tỷ lệ không được đánh giá.
  final double? alcoholPercentEnergy;

  /// Số món chưa rõ hết đạm, béo, bột đường ([IntakeItem.macrosKnown]).
  final int foodsMissingMacros;

  /// Số món chưa rõ hết năng lượng ([IntakeItem.energyKnown]); [energyInKcal] chỉ gồm phần đã biết.
  final int foodsMissingEnergy;
  final SugarCheck sugar;
  final List<NutrientStatus> nutrients;
  final List<UlFlag> ulFlags;
  final int loggedDaysCount;
  final ActivitySummary activity7Days;

  const DailyReport({
    required this.energyInKcal,
    required this.eerKcal,
    required this.eerNotComputed,
    required this.energyOutWorkoutKcal,
    required this.macros,
    this.macroRatioNotComputed,
    this.alcoholPercentEnergy,
    this.foodsMissingMacros = 0,
    this.foodsMissingEnergy = 0,
    required this.sugar,
    required this.nutrients,
    required this.ulFlags,
    required this.loggedDaysCount,
    required this.activity7Days,
  });
}

class PeriodReport {
  final int loggedDaysCount;
  final double averageEnergyInKcal;
  final int? eerKcal;
  final NotComputedReason? eerNotComputed;
  final List<MacroShare> macros;

  /// Khác null khi không ngày nào đủ số để đánh giá tỷ lệ.
  final NotComputedReason? macroRatioNotComputed;

  /// Như [DailyReport.alcoholPercentEnergy], tính trên tổng các ngày đủ số.
  final double? alcoholPercentEnergy;
  final double averageAddedSugarG;
  final double addedSugarPercentEnergy;
  final List<NutrientStatus> nutrients;
  final List<UlFlag> ulFlags;
  final ActivitySummary activity7Days;

  const PeriodReport({
    required this.loggedDaysCount,
    required this.averageEnergyInKcal,
    required this.eerKcal,
    required this.eerNotComputed,
    required this.macros,
    this.macroRatioNotComputed,
    this.alcoholPercentEnergy,
    required this.averageAddedSugarG,
    required this.addedSugarPercentEnergy,
    required this.nutrients,
    required this.ulFlags,
    required this.activity7Days,
  });
}

double _sum(Iterable<IntakeItem> items, String key) => items.fold(0.0, (s, it) => s + it.amount(key));

(int?, NotComputedReason?) _computeEer(ReferencePack pack, Profile p) {
  try {
    return (eerKcal(pack, p), null);
  } on NotComputed catch (e) {
    return (null, e.reason);
  }
}

/// Số lần ghi (theo [IntakeItem.entryId]; mục không có mã tính riêng) có mục thỏa [test].
int _entriesWhere(Iterable<IntakeItem> day, bool Function(IntakeItem) test) {
  final ids = <String>{};
  var anonymous = 0;
  for (final it in day) {
    if (!test(it)) continue;
    final id = it.entryId;
    if (id == null) {
      anonymous++;
    } else {
      ids.add(id);
    }
  }
  return ids.length + anonymous;
}

/// Ngày dùng để tính tỷ lệ đạm, béo, bột đường: không có món thiếu số. null khi có ngày nhưng không ngày nào đủ.
List<List<IntakeItem>>? _macroRatioDays(List<List<IntakeItem>> days) {
  final complete = [
    for (final d in days)
      if (d.every((it) => it.macrosKnown)) d,
  ];
  return days.isNotEmpty && complete.isEmpty ? null : complete;
}

const _macroKeys = ['protein', 'fat', 'carbohydrate'];

/// Phần trăm năng lượng của từng chất trong [_macroKeys] và của cồn; `percent` null khi không đánh giá, lý do ở `why`.
typedef _MacroRatio = ({Map<String, double>? percent, double? alcohol, NotComputedReason? why});

/// Mẫu số là tổng năng lượng: đạm, béo, bột đường **và cồn**, vì khoảng khuyến nghị tính theo tổng năng lượng nạp (đặc
/// tả ruou-bia-nang-luong). Cả ba chất đều làm tròn ra 0% (nước lọc, rượu mạnh) thì không có gì để so.
_MacroRatio _macroRatio(ReferencePack pack, List<List<IntakeItem>> days) {
  final ratioDays = _macroRatioDays(days);
  if (ratioDays == null) return (percent: null, alcohol: null, why: NotComputedReason.incompleteMacroData);
  final items = [for (final d in ratioDays) ...d];
  double kcal(String key) => _sum(items, key) * pack.energyPerGram[key]!;
  final byMacro = {for (final m in _macroKeys) m: kcal(m)};
  final alcohol = kcal('alcohol');
  final total = byMacro.values.fold(0.0, (a, b) => a + b) + alcohol;
  double percent(double v) => total == 0 ? 0.0 : v / total * 100;
  final percents = byMacro.map((m, v) => MapEntry(m, percent(v)));
  if (items.isNotEmpty && percents.values.every((v) => v < 0.5)) {
    return (percent: null, alcohol: null, why: NotComputedReason.noMacroEnergy);
  }
  return (percent: percents, alcohol: percent(alcohol), why: null);
}

/// Số gam tính trên mọi ngày; tỷ lệ chỉ tính trên ngày đủ số (đặc tả audit-ux-2026-12-04, mục 3).
List<MacroShare> _computeMacros(
  ReferencePack pack,
  Profile p,
  List<List<IntakeItem>> days,
  _MacroRatio ratio, {
  required bool average,
}) {
  final gDef = driGroupDefFor(pack, p);
  final amdr = pack.amdr[gDef.amdrKey]!;
  final flat = [for (final d in days) ...d];
  final divisor = average && days.isNotEmpty ? days.length.toDouble() : 1.0;
  return [
    for (final m in _macroKeys)
      MacroShare(m, average && days.isEmpty ? 0.0 : _sum(flat, m) / divisor, ratio.percent?[m], amdr[m]!),
  ];
}

/// Tỷ lệ năng lượng từ đạm, béo, bột đường (tính trên tổng năng lượng, gồm cả cồn).
List<MacroShare> macroShares(ReferencePack pack, Profile p, List<IntakeItem> day) =>
    _computeMacros(pack, p, [day], _macroRatio(pack, [day]), average: false);

List<NutrientStatus> _computeNutrientStatuses(
  ReferencePack pack,
  Profile p,
  List<List<IntakeItem>> days, {
  required bool average,
}) {
  final ulTargetKeys = {
    for (final n in pack.nutrients.values)
      if (n.ulKey != null) n.ulKey!,
  };
  final nDays = days.length;
  final out = <NutrientStatus>[];
  for (final def in pack.nutrients.values) {
    if (ulTargetKeys.contains(def.id)) continue;
    final t = targetFor(pack, p, def.id);
    final ulDef = def.ulKey != null ? pack.nutrients[def.ulKey!]! : def;
    final ul = ulFor(pack, p, ulDef.id);
    if (t == null && ul == null) continue;

    var food = 0.0;
    var fort = 0.0;
    var supp = 0.0;
    var ulAmt = 0.0;
    for (final day in days) {
      for (final it in day) {
        final v = it.amount(def.id);
        switch (it.source) {
          case IntakeSource.food:
            food += v;
          case IntakeSource.fortified:
            fort += v;
          case IntakeSource.supplement:
            supp += v;
        }
      }
      ulAmt += amountForUl(ulDef, day);
    }
    if (average && nDays > 0) {
      food /= nDays;
      fort /= nDays;
      supp /= nDays;
      ulAmt /= nDays;
    } else if (average && nDays == 0) {
      food = fort = supp = ulAmt = 0.0;
    }
    out.add(
      NutrientStatus(
        nutrientId: def.id,
        totalAmount: food + fort + supp,
        foodAmount: food,
        fortifiedAmount: fort,
        supplementAmount: supp,
        target: t,
        ul: ul,
        ulAmount: ulAmt,
        ulScope: ulDef.ulScope,
        ulNutrientId: ul == null ? null : ulDef.id,
      ),
    );
  }
  return out;
}

class _SugarEntry {
  final String label;
  MealSlot? meal;
  final DateTime? at;
  double sugar;
  bool known;
  _SugarEntry(this.label, this.meal, this.at, this.sugar, this.known);
}

List<_SugarEntry> _groupSugarEntries(List<IntakeItem> day) {
  final out = <_SugarEntry>[];
  final byEid = <String, _SugarEntry>{};
  for (final it in day) {
    final eid = it.entryId;
    if (eid != null && byEid.containsKey(eid)) {
      final g = byEid[eid]!;
      g.sugar += it.amount('addedSugar');
      if (!it.addedSugarKnown) g.known = false;
    } else {
      final g = _SugarEntry(it.label, it.meal, it.at, it.amount('addedSugar'), it.addedSugarKnown);
      out.add(g);
      if (eid != null) byEid[eid] = g;
    }
  }
  _assignDoseMeals(out);
  return out;
}

/// Mục không thuộc bữa (lần uống bổ sung) có đường bổ sung: vào bữa chính có món cách dưới 30 phút (gần nhất), không thì
/// là bữa phụ (nối chuỗi 30 phút như món bữa phụ). Chủ dự án duyệt 17/12/2026 (docs/cho-quyet-2026-12-17.md, mục 7).
void _assignDoseMeals(List<_SugarEntry> entries) {
  const mainMeals = {MealSlot.breakfast, MealSlot.lunch, MealSlot.dinner};
  final mains = [
    for (final g in entries)
      if (mainMeals.contains(g.meal) && g.at != null) g,
  ];
  for (final g in entries) {
    if (g.meal != null || g.sugar <= 0) continue;
    final t = g.at;
    if (t == null) {
      g.meal = MealSlot.snack;
      continue;
    }
    _SugarEntry? best;
    var bestGap = 0;
    for (final m in mains) {
      final gap = m.at!.difference(t).inSeconds.abs();
      if (gap < 30 * 60 && (best == null || gap < bestGap)) {
        best = m;
        bestGap = gap;
      }
    }
    g.meal = best?.meal ?? MealSlot.snack;
  }
}

class _SnackCluster {
  final DateTime? startAt;
  DateTime? endAt;
  double grams;
  final List<String> labels;
  _SnackCluster(this.startAt, this.endAt, this.grams, this.labels);
}

SugarCheck sugarCheck(ReferencePack pack, List<IntakeItem> day) {
  final totalSugar = _sum(day, 'addedSugar');
  var energy = _sum(day, 'energyKcal');
  if (energy <= 0) {
    energy = _sum(day, 'protein') * 4 + _sum(day, 'carbohydrate') * 4 + _sum(day, 'fat') * 9;
  }
  final pct = energy <= 0 ? 0.0 : totalSugar * 4 / energy * 100;
  final limit = pack.addedSugarMaxGramsPerMeal;
  final entries = _groupSugarEntries(day);
  final alerts = <MealSugarAlert>[];

  for (final m in const [MealSlot.breakfast, MealSlot.lunch, MealSlot.dinner]) {
    final ms = [
      for (final g in entries)
        if (g.meal == m) g,
    ];
    final sum = ms.fold(0.0, (s, g) => s + g.sugar);
    if (exceedsLimit(sum, limit)) {
      alerts.add(MealSugarAlert(meal: m, grams: sum, labels: [for (final g in ms) g.label]));
    }
  }

  final snacks = [
    for (final g in entries)
      if (g.meal == MealSlot.snack) g,
  ];
  final timed = [
    for (final g in snacks)
      if (g.at != null) g,
  ]..sort((a, b) => a.at!.compareTo(b.at!));
  final untimed = [
    for (final g in snacks)
      if (g.at == null) g,
  ];

  final clusters = <_SnackCluster>[];
  for (final g in timed) {
    final t = g.at!;
    if (clusters.isEmpty || t.difference(clusters.last.endAt!).inSeconds >= 30 * 60) {
      clusters.add(_SnackCluster(t, t, g.sugar, [g.label]));
    } else {
      final c = clusters.last;
      c.endAt = t;
      c.grams += g.sugar;
      c.labels.add(g.label);
    }
  }
  for (final g in untimed) {
    clusters.add(_SnackCluster(null, null, g.sugar, [g.label]));
  }
  for (final c in clusters) {
    if (exceedsLimit(c.grams, limit)) {
      alerts.add(
        MealSugarAlert(meal: MealSlot.snack, grams: c.grams, startAt: c.startAt, endAt: c.endAt, labels: c.labels),
      );
    }
  }

  final unknown = [
    for (final g in entries)
      if (!g.known) g.label,
  ];
  return SugarCheck(totalSugar, pct, alerts, unknown);
}

/// Báo cáo một ngày. [last7Days] (tự lọc bỏ ngày rỗng) dùng cho cờ UL trung bình.
DailyReport dailyReport(
  ReferencePack pack,
  Profile p,
  List<IntakeItem> today, {
  List<WorkoutEntry> workouts = const [],
  List<List<IntakeItem>> last7Days = const [],
  List<WorkoutEntry> workouts7 = const [],
}) {
  final (eer, why) = _computeEer(pack, p);
  final nonEmpty = [
    for (final d in last7Days)
      if (d.isNotEmpty) d,
  ];
  final flags = <UlFlag>[...checkUlDay(pack, p, today), ...checkUlAverage(pack, p, nonEmpty)];
  sortUlFlags(flags);
  final ratio = _macroRatio(pack, [today]);

  return DailyReport(
    energyInKcal: _sum(today, 'energyKcal'),
    eerKcal: eer,
    eerNotComputed: why,
    // Hoạt động tự thêm không có số calo thì không cộng (đặc tả custom-activity).
    energyOutWorkoutKcal: workouts.fold(
      0.0,
      (s, w) => w.custom != null && w.custom!.kcalPerHour == null ? s : s + workoutKcal(pack, p, w),
    ),
    macros: _computeMacros(pack, p, [today], ratio, average: false),
    macroRatioNotComputed: ratio.why,
    alcoholPercentEnergy: ratio.alcohol,
    foodsMissingMacros: _entriesWhere(today, (it) => !it.macrosKnown),
    foodsMissingEnergy: _entriesWhere(today, (it) => !it.energyKnown),
    sugar: sugarCheck(pack, today),
    nutrients: _computeNutrientStatuses(pack, p, [today], average: false),
    ulFlags: flags,
    loggedDaysCount: nonEmpty.length,
    activity7Days: activitySummary(pack, workouts7),
  );
}

/// Báo cáo trung bình các ngày có ghi (dùng cho chế độ "7 ngày").
PeriodReport averageReport(
  ReferencePack pack,
  Profile p,
  List<List<IntakeItem>> loggedDays, {
  List<WorkoutEntry> workouts7 = const [],
}) {
  final nonEmpty = [
    for (final d in loggedDays)
      if (d.isNotEmpty) d,
  ];
  final n = nonEmpty.length;
  final (eer, why) = _computeEer(pack, p);
  final flat = [for (final d in nonEmpty) ...d];
  final totEnergy = _sum(flat, 'energyKcal');
  final totSugar = _sum(flat, 'addedSugar');
  final denomEnergy = totEnergy > 0
      ? totEnergy
      : _sum(flat, 'protein') * 4 + _sum(flat, 'carbohydrate') * 4 + _sum(flat, 'fat') * 9;
  final ratio = _macroRatio(pack, nonEmpty);

  return PeriodReport(
    loggedDaysCount: n,
    averageEnergyInKcal: n == 0 ? 0.0 : totEnergy / n,
    eerKcal: eer,
    eerNotComputed: why,
    macros: _computeMacros(pack, p, nonEmpty, ratio, average: true),
    macroRatioNotComputed: ratio.why,
    alcoholPercentEnergy: ratio.alcohol,
    averageAddedSugarG: n == 0 ? 0.0 : totSugar / n,
    addedSugarPercentEnergy: denomEnergy <= 0 ? 0.0 : totSugar * 4 / denomEnergy * 100,
    nutrients: _computeNutrientStatuses(pack, p, nonEmpty, average: true),
    ulFlags: checkUlAverage(pack, p, nonEmpty),
    activity7Days: activitySummary(pack, workouts7),
  );
}
