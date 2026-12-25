/// Báo cáo CSV theo khoảng ngày (đặc tả report-export). Hàm thuần, không I/O: nhận nhật ký đã đọc, tính lại đúng như
/// app (`dailyReport` mỗi ngày với 7 ngày tới ngày đó, `averageReport` các ngày có ghi) rồi ghi ra chuỗi CSV. Chỉ có số,
/// mức so sánh, cờ vượt giới hạn và tên cột; không có nhận xét. Chưa có số liệu thì để ô trống, không ghi 0
/// ([_DayNumbers]).
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import 'csv.dart';
import 'home_recipe_food.dart' show isEstimateFoodRef;

/// Khoảng dài nhất của một báo cáo.
const reportMaxDays = 30;

/// Chất không có trong phần vi chất: mức "tổng nước" của NASEM gồm cả nước trong thức ăn, app không so với nước đã uống
/// (đặc tả water-reference); ml đã ghi ở phần Nước uống.
const _notCompared = {'water'};

/// Nhật ký cho báo cáo: món, lần uống, buổi tập từ 6 ngày trước ngày đầu (để tính như app), nước trong khoảng.
typedef ReportJournal = ({
  Profile profile,
  bool caution,
  bool hideCalories,
  List<FoodEntry> foods,
  List<DoseEntry> doses,
  List<WorkoutRecord> workouts,
  List<WaterRecord> water,
});

/// Chữ trong tệp (lấy từ ARB ở tầng giao diện). Tên cột mỗi phần là một danh sách.
class ReportLabels {
  const ReportLabels({
    required this.title,
    required this.range,
    required this.exportedOn,
    required this.packVersion,
    required this.referenceGroup,
    required this.cautionMode,
    required this.sources,
    required this.sourcesValue,
    required this.note,
    required this.noteValue,
    required this.cautionNote,
    required this.yes,
    required this.no,
    required this.unknown,
    required this.noLoggedDays,
    required this.group,
    required this.unit,
    required this.dailyTitle,
    required this.dailyHeader,
    required this.dailyHeaderCaution,
    required this.averageTitle,
    required this.averageHeader,
    required this.energyTitle,
    required this.energyHeader,
    required this.dosesTitle,
    required this.dosesHeader,
    required this.doseKind,
    required this.foodsTitle,
    required this.foodsHeader,
    required this.meal,
    required this.waterTitle,
    required this.waterHeader,
    required this.workoutsTitle,
    required this.workoutsHeader,
    required this.intensity,
  });

  final String title;
  final String range;
  final String exportedOn;
  final String packVersion;
  final String referenceGroup;
  final String cautionMode;
  final String sources;
  final String sourcesValue;

  /// Dòng nói ô trống nghĩa là gì, tổng tính những gì.
  final String note;
  final String noteValue;
  final String cautionNote;
  final String yes;
  final String no;

  /// Cột vượt giới hạn khi app không có số liệu để so.
  final String unknown;
  final String noLoggedDays;

  /// Nhóm tham chiếu bằng lời ("Nam 31–50 tuổi").
  final String Function(Sex? sex, int minAge, int? maxAge) group;

  /// Đơn vị của gói dữ liệu (`ug_DFE`) bằng ký hiệu người đọc hiểu ("µg DFE").
  final String Function(String unit) unit;
  final String dailyTitle;
  final List<String> dailyHeader;

  /// Như [dailyHeader], cột mục tiêu ghi "Mức tham chiếu" (chế độ thận trọng).
  final List<String> dailyHeaderCaution;
  final String averageTitle;
  final List<String> averageHeader;
  final String energyTitle;

  /// Cột đầu sau "Ngày" là năng lượng, hai cột cuối là số món chưa rõ năng lượng và số món chưa rõ đạm, béo, carb. Ẩn số
  /// calo thì bỏ hai cột về năng lượng.
  final List<String> energyHeader;
  final String dosesTitle;
  final List<String> dosesHeader;
  final String Function(DoseKind kind) doseKind;
  final String foodsTitle;
  final List<String> foodsHeader;
  final String Function(Meal meal) meal;
  final String waterTitle;
  final List<String> waterHeader;
  final String workoutsTitle;
  final List<String> workoutsHeader;
  final String Function(WorkoutIntensity intensity) intensity;
}

/// Tên tệp: chỉ có khoảng ngày, không có dữ liệu sức khỏe.
String reportFileName(DateTime from, DateTime to) => 'wholewell-bao-cao-${dayKey(from)}-${dayKey(to)}.csv';

/// Ngày đầu đọc nhật ký cho báo cáo từ [from]: lùi 6 ngày để báo cáo mỗi ngày tính như app.
DateTime reportReadFrom(DateTime from) => DateTime(from.year, from.month, from.day - 6);

/// Số ngày trong khoảng có ghi món, lần uống, nước hay buổi tập.
int reportLoggedDays(ReportJournal j, DateTime from, DateTime to) {
  final a = dayKey(from);
  final b = dayKey(to);
  bool inRange(String d) => d.compareTo(a) >= 0 && d.compareTo(b) <= 0;
  return {
    for (final f in j.foods)
      if (inRange(f.day)) f.day,
    for (final d in j.doses)
      if (inRange(d.day)) d.day,
    for (final w in j.workouts)
      if (inRange(w.day)) w.day,
    for (final w in j.water)
      if (inRange(dayKey(w.at.toLocal()))) dayKey(w.at.toLocal()),
  }.length;
}

/// App có số liệu gì trong một ngày, để báo cáo phân biệt "chưa có số liệu" với 0 (kiểm toán dinh dưỡng 24/12/2026, D12).
///
/// Không mục nào ghi số của một chất thì chưa kết luận là 0: nhãn có thể không ghi chất đó, nguồn của món thư viện có thể
/// thiếu số (thư viện không lưu số 0 của vi chất nên không phân biệt được), hoặc ngày đó chưa ghi món nào.
class _DayNumbers {
  const _DayNumbers(this.items);

  final List<IntakeItem> items;

  static const _macros = {'protein', 'fat', 'carbohydrate'};

  static bool _isFood(IntakeItem it) => it.source != IntakeSource.supplement;

  static bool _hasLimitPart(IntakeItem it, String id) => it.ulNutrients?.containsKey(id) ?? false;

  bool get hasFood => items.any(_isFood);

  /// Có món ghi số của [id]. Đạm, béo, bột đường của món đã đủ số (món thư viện luôn coi là đủ) mà không có dòng thì là 0.
  bool food(String id) =>
      items.any((it) => _isFood(it) && (it.nutrients.containsKey(id) || (_macros.contains(id) && it.macrosKnown)));

  /// Biết lượng [id] từ bổ sung. Lần uống trong ngày không có chất này thì đúng là 0; chỉ chưa rõ khi sản phẩm mới có
  /// phần để so giới hạn (nhãn ghi lượng hợp chất).
  bool supplement(String id) =>
      !items.any((it) => !_isFood(it) && !it.nutrients.containsKey(id) && _hasLimitPart(it, id));

  /// Có số để cộng vào tổng của [id].
  bool total(String id) => food(id) || items.any((it) => !_isFood(it) && it.nutrients.containsKey(id));

  /// Có số để so với giới hạn của [s]. Giới hạn chỉ tính từ bổ sung thì luôn biết, vì các lần uống trong ngày đã ghi đủ.
  bool limit(NutrientStatus s) {
    final limitId = s.ulNutrientId ?? s.nutrientId;
    return s.ulScope == UlScope.supplement ||
        items.any((it) => {s.nutrientId, limitId}.any((id) => it.nutrients.containsKey(id) || _hasLimitPart(it, id)));
  }
}

/// Nội dung CSV (có BOM) của khoảng [from]–[to].
String buildReportCsv({
  required ReferencePack pack,
  required ReportJournal journal,
  required DateTime from,
  required DateTime to,
  required DateTime exportedAt,
  required ReportLabels labels,
}) {
  final l = labels;
  final p = journal.profile;
  final w = CsvWriter();
  final days = <DateTime>[
    for (var d = DateTime(from.year, from.month, from.day); !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) d,
  ];

  final foodsByDay = <String, List<FoodEntry>>{};
  for (final f in journal.foods) {
    (foodsByDay[f.day] ??= []).add(f);
  }
  final dosesByDay = <String, List<DoseEntry>>{};
  for (final d in journal.doses) {
    (dosesByDay[d.day] ??= []).add(d);
  }
  final workoutsByDay = <String, List<WorkoutEntry>>{};
  for (final r in journal.workouts) {
    (workoutsByDay[r.day] ??= []).add(r.workout);
  }
  List<IntakeItem> itemsOn(DateTime d) =>
      intakeItemsFor(foodsByDay[dayKey(d)] ?? const [], dosesByDay[dayKey(d)] ?? const []);

  // Báo cáo mỗi ngày có ghi món hay lần uống, tính như màn Hôm nay của ngày đó.
  final reports = <(DateTime, _DayNumbers, DailyReport)>[];
  for (final d in days) {
    final items = itemsOn(d);
    if (items.isEmpty) continue;
    final window = [for (var i = 6; i >= 0; i--) DateTime(d.year, d.month, d.day - i)];
    reports.add((
      d,
      _DayNumbers(items),
      dailyReport(
        pack,
        p,
        items,
        workouts: workoutsByDay[dayKey(d)] ?? const [],
        last7Days: [for (final x in window) itemsOn(x)],
        workouts7: [for (final x in window) ...?workoutsByDay[dayKey(x)]],
      ),
    ));
  }

  // 1. Thông tin.
  final g = driGroupDefFor(pack, p);
  w
    ..row([l.title])
    ..row([l.range, dayKey(from), dayKey(to)])
    ..row([l.exportedOn, dayKey(exportedAt)])
    ..row([l.packVersion, pack.version])
    ..row([l.referenceGroup, l.group(g.sex, g.minAge, g.maxAge)])
    ..row([l.cautionMode, journal.caution ? l.yes : l.no]);
  if (journal.caution) w.row([l.cautionNote]);
  w
    ..row([l.sources, l.sourcesValue])
    ..row([l.note, l.noteValue]);
  if (reportLoggedDays(journal, from, to) == 0) w.row([l.noLoggedDays]);

  String name(String id) => pack.nutrients[id]?.nameVi ?? id;
  String unit(String id) => l.unit(pack.nutrients[id]?.unit ?? '');
  bool over(DailyReport r, NutrientStatus s) => r.ulFlags.any(
    (f) => f.kind == UlFlagKind.daily && (f.nutrientId == s.nutrientId || f.nutrientId == s.ulNutrientId),
  );

  // 2. Vi chất theo ngày.
  w
    ..blank()
    ..row([l.dailyTitle])
    ..row(journal.caution ? l.dailyHeaderCaution : l.dailyHeader);
  for (final (d, has, r) in reports) {
    for (final s in r.nutrients) {
      final id = s.nutrientId;
      if (_notCompared.contains(id)) continue;
      final t = s.target;
      final pct = s.percentOfTarget;
      final knownTotal = has.total(id);
      final knownLimit = s.ul != null && has.limit(s);
      // Hai cột cuối nói giới hạn áp cho chất nào, đơn vị gì (vd. folate tính theo µg DFE nhưng giới hạn chỉ tính axit
      // folic theo µg): đọc riêng tệp vẫn hiểu đúng (rà soát code và luồng 18/12/2026, mục 6).
      final limitId = s.ul == null ? null : (s.ulNutrientId ?? id);
      w.row([
        dayKey(d),
        name(id),
        unit(id),
        if (knownTotal) s.totalAmount else null,
        if (has.food(id)) s.foodAmount + s.fortifiedAmount else null,
        if (has.supplement(id)) s.supplementAmount else null,
        t?.value,
        if (knownTotal) pct?.round() else null,
        t == null ? null : (t.isEstimate ? l.yes : l.no),
        if (knownLimit) s.ulAmount else null,
        s.ul,
        s.ul == null
            ? null
            : over(r, s)
            ? l.yes
            : knownLimit
            ? l.no
            : l.unknown,
        if (limitId != null) name(limitId) else null,
        if (limitId != null) unit(limitId) else null,
      ]);
    }
  }

  // 3. Trung bình các ngày có ghi.
  w
    ..blank()
    ..row([l.averageTitle])
    ..row(l.averageHeader);
  if (reports.isNotEmpty) {
    final avg = averageReport(pack, p, [for (final (_, has, _) in reports) has.items]);
    for (final s in avg.nutrients) {
      final id = s.nutrientId;
      if (_notCompared.contains(id)) continue;
      final knownDays = reports.where((x) => x.$2.total(id)).length;
      final knownLimit = s.ul != null && reports.any((x) => x.$2.limit(s));
      w.row([
        name(id),
        unit(id),
        if (knownDays > 0) s.totalAmount else null,
        avg.loggedDaysCount,
        if (knownLimit) reports.where((x) => over(x.$3, s)).length else null,
        knownDays,
      ]);
    }
  }

  // 4. Năng lượng và đạm, béo, bột đường theo ngày, kèm số món chưa đủ số như màn Hôm nay (ẩn số calo thì bỏ hai cột về
  // năng lượng).
  final energyHeader = [
    for (final (i, h) in l.energyHeader.indexed)
      if (!journal.hideCalories || (i != 1 && i != 6)) h,
  ];
  w
    ..blank()
    ..row([l.energyTitle])
    ..row(energyHeader);
  for (final (d, has, r) in reports) {
    double? grams(String macro) => has.total(macro) ? r.macros.where((m) => m.macro == macro).firstOrNull?.grams : null;
    final fiber = r.nutrients.where((n) => n.nutrientId == 'fiber').firstOrNull?.totalAmount;
    w.row([
      dayKey(d),
      if (!journal.hideCalories) has.total('energyKcal') ? r.energyInKcal : null,
      grams('protein'),
      grams('fat'),
      grams('carbohydrate'),
      if (has.total('fiber')) fiber else null,
      if (!journal.hideCalories) has.hasFood ? r.foodsMissingEnergy : null,
      if (has.hasFood) r.foodsMissingMacros else null,
    ]);
  }

  bool inRange(String day) => day.compareTo(dayKey(from)) >= 0 && day.compareTo(dayKey(to)) <= 0;

  // 5. Lần uống bổ sung.
  w
    ..blank()
    ..row([l.dosesTitle])
    ..row(l.dosesHeader);
  for (final d in [...journal.doses]..sort((a, b) => a.at.compareTo(b.at))) {
    if (!inRange(d.day)) continue;
    w.row([_dateTime(d.at), d.name ?? '', d.servings, l.doseKind(d.kind)]);
  }

  // 6. Món đã ghi.
  w
    ..blank()
    ..row([l.foodsTitle])
    ..row(l.foodsHeader);
  for (final f in [...journal.foods]..sort((a, b) => a.at.compareTo(b.at))) {
    if (!inRange(f.day)) continue;
    final estimate = isEstimateFoodRef(f.foodRef);
    w.row([_dateTime(f.at), l.meal(f.meal), f.name, f.portionQty, f.portionUnit, estimate ? l.yes : l.no]);
  }

  // 7. Nước, buổi tập.
  final waterByDay = <String, double>{};
  for (final x in journal.water) {
    final k = dayKey(x.at.toLocal());
    if (inRange(k)) waterByDay[k] = (waterByDay[k] ?? 0) + x.ml;
  }
  w
    ..blank()
    ..row([l.waterTitle])
    ..row(l.waterHeader);
  for (final k in waterByDay.keys.toList()..sort()) {
    w.row([k, waterByDay[k]]);
  }
  w
    ..blank()
    ..row([l.workoutsTitle])
    ..row(l.workoutsHeader);
  for (final r in [...journal.workouts]..sort((a, b) => a.startAt.compareTo(b.startAt))) {
    if (!inRange(r.day)) continue;
    final x = r.workout;
    final lib = pack.activities[x.activityCode];
    final custom = x.custom;
    final intensity =
        custom?.intensity ??
        (lib == null
            ? null
            : lib.met >= pack.vigorousMinMet
            ? WorkoutIntensity.vigorous
            : lib.met >= pack.moderateMinMet
            ? WorkoutIntensity.moderate
            : WorkoutIntensity.light);
    final strength = custom?.muscleStrengthening ?? lib?.muscleStrengthening ?? false;
    w.row([
      _dateTime(r.startAt),
      r.customName ?? lib?.nameVi ?? x.activityCode,
      x.minutes,
      intensity == null ? null : l.intensity(intensity),
      strength ? l.yes : l.no,
    ]);
  }
  return '$csvBom$w';
}

/// "2026-12-04 08:02" theo giờ máy.
String _dateTime(DateTime t) {
  final l = t.toLocal();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${dayKey(l)} ${p(l.hour)}:${p(l.minute)}';
}
