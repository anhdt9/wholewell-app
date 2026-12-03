/// Bữa và giờ mặc định khi ghi (theo giờ trong ngày người dùng đặt). Hàm thuần, dùng chung cho các ViewModel.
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

/// Giờ mặc định khi ghi cho [day] và [meal]:
/// - hôm nay: giờ hiện tại; riêng bữa chính (sáng, trưa, tối) đã qua giờ bữa hơn 90 phút thì lấy giờ của bữa đó (ghi
///   bù, đặc tả audit-decisions-2026-12, T6);
/// - ngày cũ: giờ đại diện bữa (bữa phụ 15:00).
DateTime defaultAtFor(DateTime day, Meal meal, {DateTime? now, DayTimesSettings? settings}) {
  final current = now ?? clock.now();
  final s = settings ?? const DayTimesSettings();
  final mealMins = switch (meal) {
    Meal.breakfast => s.breakfast,
    Meal.lunch => s.lunch,
    Meal.dinner => s.dinner,
    Meal.snack => null,
  };
  if (dayKey(day) == dayKey(current)) {
    final nowMins = current.hour * 60 + current.minute;
    if (mealMins != null && nowMins - mealMins > 90) {
      return DateTime(day.year, day.month, day.day, mealMins ~/ 60, mealMins % 60);
    }
    return DateTime(day.year, day.month, day.day, current.hour, current.minute, current.second);
  }
  final mins = mealMins ?? 15 * 60;
  return DateTime(day.year, day.month, day.day, mins ~/ 60, mins % 60);
}
