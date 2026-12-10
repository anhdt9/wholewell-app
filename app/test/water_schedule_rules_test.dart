// Thời gian biểu uống nước (docs/specs/water-schedule.md): giờ của Tạo nhanh, pha của từng giờ, ghi nhanh không gộp vào
// lần ghi theo lịch.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/schedule_phase.dart';
import 'package:wholewell/domain/water_quick_add.dart';
import 'package:wholewell/domain/water_schedule.dart';

void main() {
  test(
    'Tạo nhanh 07:00 tới 21:00, cách 2 giờ: 8 giờ; giờ cuối không vượt "Đến"; "Đến" sớm hơn "Từ" thì không có giờ',
    () {
      expect(waterQuickTimes(420, 1260, 120), [420, 540, 660, 780, 900, 1020, 1140, 1260]);
      expect(waterQuickTimes(420, 1290, 120).last, 1260);
      expect(waterQuickTimes(420, 420, 120), [420]);
      expect(waterQuickTimes(600, 420, 120), isEmpty);
      expect(waterQuickTimes(0, 1439, 60), hasLength(maxWaterSlots), reason: 'cách 1 giờ cả ngày vừa đủ 24 giờ');
      expect(waterQuickIntervals, [60, 90, 120, 180]);
      expect(waterDefaultInterval, 120);
      expect(() => waterQuickTimes(420, 1260, 0), throwsArgumentError);
    },
  );

  test('nút theo giờ hẹn 10:00: 61 phút trước, 60 phút trước, đúng giờ, 120 phút sau, 121 phút sau', () {
    const day = '2026-12-10';
    final at = DateTime(2026, 12, 10, 10);
    ScheduleWindowPhase phase(DateTime now) => classifyWaterPhase(timeOfDay: 600, day: day, now: now);
    bool early(DateTime now) => offersWaterEarly(timeOfDay: 600, day: day, now: now);

    final m61 = at.subtract(const Duration(minutes: 61));
    final m60 = at.subtract(const Duration(minutes: 60));
    expect((phase(m61), early(m61)), (ScheduleWindowPhase.early, false), reason: 'chỉ "Bỏ qua"');
    expect((phase(m60), early(m60)), (ScheduleWindowPhase.early, true), reason: '"Uống sớm?", "Bỏ qua"');
    expect((phase(at), early(at)), (ScheduleWindowPhase.inWindow, false), reason: '"Đã uống", "Bỏ qua"');
    expect(phase(at.add(const Duration(minutes: 120))), ScheduleWindowPhase.inWindow);
    expect(phase(at.add(const Duration(minutes: 121))), ScheduleWindowPhase.overdue, reason: '"Đánh dấu", "Bỏ qua"');

    const taken = WaterOccurrence(1, day, OccurrenceStatus.taken, 5);
    const skipped = WaterOccurrence(1, day, OccurrenceStatus.skipped, null);
    expect(classifyWaterPhase(timeOfDay: 600, day: day, now: m61, occurrence: taken), ScheduleWindowPhase.taken);
    expect(classifyWaterPhase(timeOfDay: 600, day: day, now: m61, occurrence: skipped), ScheduleWindowPhase.skipped);
  });

  test('"+50 ml" ngay sau khi đánh dấu: thành lần ghi riêng, lượng của lịch giữ nguyên', () {
    final now = DateTime(2026, 12, 10, 10, 6);
    final scheduled = WaterRecord(1, DateTime(2026, 12, 10, 10, 5), 250, scheduled: true);
    expect(waterMergeTarget([scheduled], now, 50), isNull);
    final manual = WaterRecord(2, DateTime(2026, 12, 10, 10, 2), 100);
    expect(waterMergeTarget([scheduled, manual], now, 50), same(manual), reason: 'lần ghi tay gần nhất vẫn gộp');
  });
}
