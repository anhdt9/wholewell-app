import 'package:journal_db/models.dart';
import 'package:test/test.dart';

void main() {
  test('số phút buổi tập hợp lệ: số nguyên 1–600 (lịch tập và Thêm, Sửa buổi tập dùng chung)', () {
    expect(validWorkoutMinutes(1), 1);
    expect(validWorkoutMinutes(600), 600);
    expect(validWorkoutMinutes(0), isNull);
    expect(validWorkoutMinutes(-5), isNull);
    expect(validWorkoutMinutes(601), isNull);
    expect(validWorkoutMinutes(null), isNull);
  });
}
