// Vận động theo tuần (đặc tả activity-weekly): chia buổi tập theo tuần lịch thứ hai tới chủ nhật, mỗi tuần khớp
// `activitySummary` của engine.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/activity_weeks.dart';

import '../helpers/pump_app.dart';

const _light = '17152'; // 2,8 MET
const _moderate = '17200'; // 4,8 MET
const _vigorous = '12030'; // 8,5 MET
const _strength = '02054'; // 3,5 MET, tăng cơ

var _id = 0;
WorkoutRecord _w(DateTime at, String code, double minutes) {
  final day = '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
  return WorkoutRecord(++_id, at, day, WorkoutEntry(activityCode: code, minutes: minutes, day: day));
}

void main() {
  test('thứ hai của tuần: chủ nhật thuộc tuần bắt đầu thứ hai trước đó', () {
    expect(mondayOf(DateTime(2026, 12, 14)), DateTime(2026, 12, 14));
    expect(mondayOf(DateTime(2026, 12, 20, 23, 59)), DateTime(2026, 12, 14));
    expect(mondayOf(DateTime(2026, 12, 16, 9)), DateTime(2026, 12, 14));
    // Qua năm.
    expect(mondayOf(DateTime(2027, 1, 2)), DateTime(2026, 12, 28));
    final (from, to) = activityWeeksRange(DateTime(2026, 12, 16), 5);
    expect(from, DateTime(2026, 11, 16));
    expect(to, DateTime(2026, 12, 20));
  });

  test('60 phút vừa và 30 phút mạnh: 120 phút tương đương, khớp activitySummary; buổi nhẹ không tính', () {
    final records = [
      _w(DateTime(2026, 12, 14, 7), _moderate, 60),
      _w(DateTime(2026, 12, 15, 7), _vigorous, 30),
      _w(DateTime(2026, 12, 16, 7), _light, 45),
    ];
    final week = activityWeeks(testPack, records, DateTime(2026, 12, 17), 1).single;
    final engine = activitySummary(testPack, [for (final r in records) r.workout]);
    expect(week.summary.moderateEquivalentMinutes, 120);
    expect(week.summary.moderateEquivalentMinutes, engine.moderateEquivalentMinutes);
    expect(week.summary.moderateMinutes, 60);
    expect(week.summary.vigorousMinutes, 30);
    expect(week.workouts, hasLength(3));
  });

  test('hai buổi tăng cơ cùng một ngày là 1 ngày tập tăng cơ', () {
    final week = activityWeeks(
      testPack,
      [_w(DateTime(2026, 12, 14, 7), _strength, 20), _w(DateTime(2026, 12, 14, 18), _strength, 30)],
      DateTime(2026, 12, 14),
      1,
    ).single;
    expect(week.summary.strengthDays, 1);
    expect(week.summary.strengthDaysTarget, testPack.strengthDaysPerWeek);
  });

  test(
    '5 tuần, tuần gần nhất trước; buổi chủ nhật 23 giờ ở tuần trước, thứ hai 0 giờ ở tuần mới; ngoài khoảng bỏ qua',
    () {
      final sundayLate = _w(DateTime(2026, 12, 13, 23), _moderate, 40);
      final mondayEarly = _w(DateTime(2026, 12, 14), _moderate, 50);
      final old = _w(DateTime(2026, 11, 15, 8), _moderate, 99); // trước tuần thứ 5
      final fourWeeksAgo = _w(DateTime(2026, 11, 16, 8), _vigorous, 10);
      final weeks = activityWeeks(testPack, [mondayEarly, old, sundayLate, fourWeeksAgo], DateTime(2026, 12, 18), 5);
      expect(weeks.map((w) => w.start), [
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 7),
        DateTime(2026, 11, 30),
        DateTime(2026, 11, 23),
        DateTime(2026, 11, 16),
      ]);
      expect(weeks[0].end, DateTime(2026, 12, 20));
      expect(weeks[0].summary.moderateEquivalentMinutes, 50);
      expect(weeks[1].summary.moderateEquivalentMinutes, 40);
      expect(weeks[2].isEmpty, isTrue);
      expect(weeks[2].summary.moderateEquivalentMinutes, 0);
      expect(weeks[4].summary.moderateEquivalentMinutes, 20);
      expect(weeks.expand((w) => w.workouts), isNot(contains(old)));
    },
  );

  test('mức gắng sức của buổi tập theo cách engine tính phút', () {
    WorkoutEntry e(String code) => WorkoutEntry(activityCode: code, minutes: 10);
    expect(workoutIntensityOf(testPack, e(_light))!.intensity, WorkoutIntensity.light);
    expect(workoutIntensityOf(testPack, e(_moderate))!.intensity, WorkoutIntensity.moderate);
    expect(workoutIntensityOf(testPack, e(_vigorous))!.intensity, WorkoutIntensity.vigorous);
    expect(workoutIntensityOf(testPack, e(_strength))!.strengthening, isTrue);
    expect(workoutIntensityOf(testPack, e('khong-co')), isNull);
    const custom = WorkoutEntry(
      activityCode: 'custom:1',
      minutes: 10,
      custom: CustomActivityParams(intensity: WorkoutIntensity.vigorous, muscleStrengthening: true),
    );
    expect(workoutIntensityOf(testPack, custom), (
      intensity: WorkoutIntensity.vigorous,
      strengthening: true,
      aerobic: true,
    ));
    const strengthOnly = WorkoutEntry(
      activityCode: 'custom:2',
      minutes: 10,
      custom: CustomActivityParams(intensity: WorkoutIntensity.vigorous, muscleStrengthening: true, aerobic: false),
    );
    expect(workoutIntensityOf(testPack, strengthOnly)!.aerobic, isFalse, reason: 'ghi "không tính vào phút"');
  });
}
