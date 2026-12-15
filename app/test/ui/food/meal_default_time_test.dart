// Giờ mặc định theo bữa khi ghi món.
// (Tách từ `audit_decisions_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/meal_times.dart';

void main() {
  group('T6. Giờ mặc định theo bữa', () {
    const times = DayTimesSettings(breakfast: 7 * 60, lunch: 12 * 60, dinner: 19 * 60);
    final today = DateTime(2026, 12, 3);
    DateTime at(int h, int m) => DateTime(2026, 12, 3, h, m);

    test('bữa chính đã qua hơn 90 phút thì lấy giờ bữa; trong khoảng hay chưa tới thì giờ hiện tại', () {
      expect(defaultAtFor(today, Meal.lunch, now: at(15, 0), settings: times), at(12, 0));
      expect(defaultAtFor(today, Meal.lunch, now: at(12, 30), settings: times), at(12, 30));
      expect(
        defaultAtFor(today, Meal.lunch, now: at(13, 30), settings: times),
        at(13, 30),
        reason: 'đúng 90 phút',
      );
      expect(
        defaultAtFor(today, Meal.dinner, now: at(15, 0), settings: times),
        at(15, 0),
        reason: 'bữa chưa tới',
      );
      expect(defaultAtFor(today, Meal.breakfast, now: at(10, 0), settings: times), at(7, 0));
    });

    test('bữa phụ giữ giờ hiện tại; ngày cũ giữ như cũ', () {
      expect(defaultAtFor(today, Meal.snack, now: at(15, 0), settings: times), at(15, 0));
      final yesterday = DateTime(2026, 12, 2);
      expect(defaultAtFor(yesterday, Meal.lunch, now: at(15, 0), settings: times), DateTime(2026, 12, 2, 12));
      expect(defaultAtFor(yesterday, Meal.snack, now: at(15, 0), settings: times), DateTime(2026, 12, 2, 15));
    });
  });
}
