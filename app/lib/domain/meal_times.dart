/// Bữa và giờ mặc định khi ghi (theo giờ trong ngày người dùng đặt). Hàm thuần, dùng chung cho ViewModel và
/// `DiaryController` (tới PR 6.9).
library;

import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';

/// Bữa mặc định theo giờ trong ngày (theo các bữa chính đang bật, ± 1,5 giờ).
Meal defaultMealFor(DateTime now, [DayTimesSettings? settings]) {
  final s = settings ?? const DayTimesSettings();
  final mins = now.hour * 60 + now.minute;
  if (s.hasBreakfast && (mins - s.breakfast).abs() <= 90) return Meal.breakfast;
  if (s.hasLunch && (mins - s.lunch).abs() <= 90) return Meal.lunch;
  if (s.hasDinner && (mins - s.dinner).abs() <= 90) return Meal.dinner;
  return Meal.snack;
}

/// Giờ mặc định khi ghi cho [day] và [meal]: hôm nay -> giờ hiện tại; ngày cũ -> giờ đại diện bữa.
DateTime defaultAtFor(DateTime day, Meal meal, {DateTime? now, DayTimesSettings? settings}) {
  final current = now ?? clock.now();
  if (dayKey(day) == dayKey(current)) {
    return DateTime(day.year, day.month, day.day, current.hour, current.minute, current.second);
  }
  final s = settings ?? const DayTimesSettings();
  final mins = switch (meal) {
    Meal.breakfast => s.breakfast,
    Meal.lunch => s.lunch,
    Meal.dinner => s.dinner,
    Meal.snack => 15 * 60,
  };
  return DateTime(day.year, day.month, day.day, mins ~/ 60, mins % 60);
}
