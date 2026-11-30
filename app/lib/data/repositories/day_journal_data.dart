/// Dữ liệu nhật ký của một ngày và cửa sổ 7 ngày, cùng cách đọc từ CSDL (tách khỏi `JournalDayRepository` ở PR 6.9a
/// để repository ghi món và lần uống tính phản hồi giới hạn an toàn mà không phụ thuộc repository khác).
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

class DayJournalData {
  final List<FoodEntry> foods;
  final List<DoseEntry> doses;
  final List<WorkoutRecord> workouts;
  final List<WaterRecord> waters;
  final List<List<IntakeItem>> last7;
  final List<({DateTime day, List<IntakeItem> items})> window7Days;
  final List<WorkoutEntry> workouts7;

  const DayJournalData({
    required this.foods,
    required this.doses,
    required this.workouts,
    required this.waters,
    required this.last7,
    this.window7Days = const [],
    required this.workouts7,
  });

  static const empty = DayJournalData(
    foods: [],
    doses: [],
    workouts: [],
    waters: [],
    last7: [],
    window7Days: [],
    workouts7: [],
  );
}

/// Món, lần uống, buổi tập của 7 ngày tới [day] và nước của [day] (4 truy vấn).
Future<DayJournalData> loadDayJournalData(JournalRepository repo, DateTime day) async {
  final toDay = dayKey(day);
  final fromDay = dayKey(day.subtract(const Duration(days: 6)));

  final results = await Future.wait([
    repo.foodsBetween(fromDay, toDay),
    repo.dosesBetween(fromDay, toDay),
    repo.workoutsBetween(fromDay, toDay),
    repo.waterOn(toDay),
  ]);

  final allFoods = results[0] as List<FoodEntry>;
  final allDoses = results[1] as List<DoseEntry>;
  final allWorkouts = results[2] as List<WorkoutRecord>;
  final waters = results[3] as List<WaterRecord>;

  final foodsByDay = <String, List<FoodEntry>>{};
  for (final f in allFoods) {
    (foodsByDay[f.day] ??= []).add(f);
  }
  final dosesByDay = <String, List<DoseEntry>>{};
  for (final d in allDoses) {
    (dosesByDay[d.day] ??= []).add(d);
  }

  final last7 = <List<IntakeItem>>[];
  final window7 = <({DateTime day, List<IntakeItem> items})>[];
  for (var i = 6; i >= 0; i--) {
    final d = _dateOnly(day.subtract(Duration(days: i)));
    final k = dayKey(d);
    final items = intakeItemsFor(foodsByDay[k] ?? const [], dosesByDay[k] ?? const []);
    window7.add((day: d, items: items));
    if (items.isNotEmpty) last7.add(items);
  }

  return DayJournalData(
    foods: foodsByDay[toDay] ?? const [],
    doses: dosesByDay[toDay] ?? const [],
    workouts: [
      for (final w in allWorkouts)
        if (w.day == toDay) w,
    ],
    waters: waters,
    last7: last7,
    window7Days: window7,
    workouts7: [for (final w in allWorkouts) w.workout],
  );
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Báo cáo của ngày [day] đọc thẳng từ nhật ký; null khi chưa có hồ sơ. Dùng cho phản hồi trước và sau một lần ghi,
/// khi ngày đó có thể khác ngày đang xem.
Future<DailyReport?> readDayReport(JournalRepository journal, ReferencePack pack, DateTime day) async {
  final p = await journal.loadProfile();
  if (p == null) return null;
  final data = await loadDayJournalData(journal, day);
  return dailyReport(
    pack,
    p,
    intakeItemsFor(data.foods, data.doses),
    workouts: [for (final w in data.workouts) w.workout],
    last7Days: data.last7,
    workouts7: data.workouts7,
  );
}
