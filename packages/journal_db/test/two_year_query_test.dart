// Truy vấn một ngày với 2 năm dữ liệu giả lập (đặc tả encrypted-db, mục "Thử máy thật"; closed-beta-checklist).
// Chạy tay: `dart test --run-skipped -t perf test/two_year_query_test.dart` trong packages/journal_db. Không chạy trên
// CI vì nạp dữ liệu mất vài chục giây; số đo trên máy tính chỉ để so trước và sau, không thay số đo trên máy Android.
@Tags(['perf'])
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _days = 730;
const _foodsPerDay = 8;
const _dosesPerDay = 6;
const _waterPerDay = 8;
const _limitMs = 50;

/// Dòng chất của một món: năng lượng, đạm, béo, bột đường và 21 vi chất (gần với món thư viện có đủ số).
const _foodNutrients = [
  'energyKcal', 'protein', 'fat', 'carbohydrate', 'calcium', 'iron', 'magnesium', 'phosphorus', 'potassium', //
  'sodium', 'zinc', 'copper', 'selenium', 'vitaminA', 'vitaminC', 'vitaminD', 'vitaminE', 'vitaminK', //
  'thiamin', 'riboflavin', 'niacin', 'vitaminB6', 'folate', 'vitaminB12', 'choline',
];

const _doseNutrients = [
  'calcium', 'magnesium', 'vitaminD', 'vitaminK', 'zinc', 'vitaminB6', 'vitaminB12', 'folate', 'thiamin', //
  'riboflavin', 'niacin', 'vitaminC',
];

List<IntakeLine> _lines(List<String> keys, IntakeSource source, int seed) => [
  for (final (i, k) in keys.indexed) IntakeLine(nutrientId: k, source: source, amounts: {k: (seed + i) % 97 + 1.0}),
];

Future<void> _seed(JournalRepository repo, DateTime first) async {
  for (var d = 0; d < _days; d++) {
    final day = DateTime(first.year, first.month, first.day + d);
    for (var i = 0; i < _foodsPerDay; i++) {
      await repo.addFood(
        FoodEntryInput(
          at: day.add(Duration(hours: 7 + i * 2)),
          meal: Meal.values[i % Meal.values.length],
          name: 'Món $i',
          foodRef: 'usda:${1000 + i}',
          portionUnit: 'g',
          portionQty: 150,
          addedSugarKnown: true,
          packVersion: testPack,
          lines: _lines(_foodNutrients, IntakeSource.food, d + i),
        ),
      );
    }
    for (var i = 0; i < _dosesPerDay; i++) {
      await repo.recordDose(
        DoseInput(
          at: day.add(Duration(hours: 8 + i * 2, minutes: 30)),
          name: 'Viên $i',
          kind: DoseKind.oneOff,
          servings: 1,
          packVersion: testPack,
          lines: _lines(_doseNutrients, IntakeSource.supplement, d + i),
          deductStock: false,
        ),
      );
    }
    for (var i = 0; i < _waterPerDay; i++) {
      await repo.addWater(day.add(Duration(hours: 7 + i * 2, minutes: 15)), 250);
    }
    await repo.addWorkout(day.add(const Duration(hours: 18)), const WorkoutEntry(activityCode: '12050', minutes: 30));
  }
}

/// Dữ liệu màn Hôm nay đọc cho một ngày: món, lần uống, buổi tập, nước, lịch và lần theo lịch.
Future<int> _loadDay(JournalRepository repo, String day) async {
  final (foods, doses, workouts, water, schedules, occurrences) = await (
    repo.foodsBetween(day, day),
    repo.dosesBetween(day, day),
    repo.workoutsBetween(day, day),
    repo.waterBetween(day, day),
    repo.schedulesOn(day),
    repo.occurrencesOn(day),
  ).wait;
  return foods.length + doses.length + workouts.length + water.length + schedules.length + occurrences.length;
}

/// Trung bình 7 ngày: món và lần uống của 7 ngày tới [day].
Future<int> _loadWeek(JournalRepository repo, String day) async {
  final p = day.split('-').map(int.parse).toList();
  final from = dayKey(DateTime(p[0], p[1], p[2] - 6));
  final (foods, doses) = await (repo.foodsBetween(from, day), repo.dosesBetween(from, day)).wait;
  return foods.length + doses.length;
}

({double median, double max}) _stats(List<int> us) {
  final s = [...us]..sort();
  return (median: s[s.length ~/ 2] / 1000, max: s.last / 1000);
}

/// In số đo ra màn khi chạy tay.
// Test đo chạy tay, số đo phải hiện ra màn kể cả khi đạt.
// ignore: avoid_print
void _report(String line) => print(line);

void main() {
  test('2 năm dữ liệu: đọc một ngày và 7 ngày dưới $_limitMs ms', () async {
    final first = DateTime(2024, 11, 25);
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    final seed = Stopwatch()..start();
    await _seed(repo, first);
    _report('nạp $_days ngày: ${seed.elapsedMilliseconds} ms');

    // Ngày rải đều trong 2 năm, kể cả ngày đầu và ngày cuối.
    final days = [
      for (var d = 0; d < _days; d += 37) dayKey(DateTime(first.year, first.month, first.day + d)),
      dayKey(DateTime(first.year, first.month, first.day + _days - 1)),
    ];
    await _loadDay(repo, days.first); // làm nóng
    final dayUs = <int>[];
    final weekUs = <int>[];
    for (final day in days) {
      final sw = Stopwatch()..start();
      expect(await _loadDay(repo, day), _foodsPerDay + _dosesPerDay + _waterPerDay + 1);
      dayUs.add(sw.elapsedMicroseconds);
      sw.reset();
      expect(await _loadWeek(repo, day), greaterThan(0));
      weekUs.add(sw.elapsedMicroseconds);
    }
    final dayStats = _stats(dayUs);
    final weekStats = _stats(weekUs);
    _report('một ngày: trung vị ${dayStats.median} ms, lớn nhất ${dayStats.max} ms (n=${days.length})');
    _report('7 ngày: trung vị ${weekStats.median} ms, lớn nhất ${weekStats.max} ms');
    expect(dayStats.max, lessThan(_limitMs));
    expect(weekStats.max, lessThan(_limitMs));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
