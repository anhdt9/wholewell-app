// Thời gian biểu uống (docs/specs/planner.md, đợt 1): phần thuần Dart. Nhóm theo giờ, nhận ra lịch tạm dừng, thay đổi
// khi lưu một giờ, tạm dừng, cho uống lại, và các ngày cần xét giới hạn trước khi lưu.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/timetable.dart';

/// Thứ bảy 05/12/2026.
const _today = '2026-12-05';
const _tomorrow = '2026-12-06';
const _nextWeek = '2026-12-12';
const _past = '2026-11-01';

Schedule _s(int id, int product, int time, {double servings = 1, String from = _past, String? to}) =>
    Schedule(id, product, time, servings, from, to);

List<String> _text(Iterable<ScheduleEdit> edits) => [for (final e in edits) '$e'];

void main() {
  group('nhóm theo giờ', () {
    test('đang áp dụng, đến hết hôm nay, từ ngày mai, tạm dừng; lịch đã hết không hiện', () {
      final t = buildTimetable([
        _s(1, 1, 420),
        _s(2, 2, 1320, to: _tomorrow),
        _s(3, 2, 1380, from: _tomorrow),
        _s(4, 3, 1380, from: _nextWeek),
        _s(5, 3, 600, to: _today),
        _s(6, 3, 700, from: _nextWeek, to: _nextWeek),
      ], _today);

      expect([for (final slot in t.slots) slot.timeOfDay], [420, 1320, 1380]);
      expect(t.stateOf(1), ScheduleRowState.current);
      expect(t.stateOf(2), ScheduleRowState.untilToday);
      expect(t.stateOf(3), ScheduleRowState.fromTomorrow, reason: 'nối tiếp lịch 22:00 đổi giờ');
      expect(t.stateOf(4), ScheduleRowState.paused);
      expect(t.stateOf(5), isNull);
      expect(t.stateOf(6), isNull);
      expect([for (final r in t.slots.last.rows) r.schedule.id], [3], reason: 'lịch tạm dừng không nằm trong giờ');
      expect([for (final g in t.paused) (g.productId, g.resumeDay, g.schedules.single.id)], [(3, _nextWeek, 4)]);
      expect(t.runningProducts, {1, 2});
      expect(t.editableAt(1320), isEmpty);
      expect([for (final s in t.editableAt(1380)) s.id], [3]);
      expect(
        [
          for (final s in t.openSchedules({2, 3})) s.id,
        ],
        [3, 4],
      );
    });

    test('ghép lịch nối tiếp ưu tiên cùng giờ; giờ còn lại của sản phẩm tạm dừng tới ngày mai vẫn là tạm dừng', () {
      final t = buildTimetable([
        // Sản phẩm 4 tạm dừng tới ngày mai: 08:00 hôm nay đã đánh dấu, 20:00 chưa (lịch cũ kết thúc hôm nay).
        _s(7, 4, 480, to: _tomorrow),
        _s(8, 4, 1200, from: _tomorrow),
        _s(9, 4, 480, from: _tomorrow),
        // Sản phẩm 5: 20:00 đổi sang 21:00, 08:00 đổi lượng.
        _s(10, 5, 480, to: _tomorrow),
        _s(11, 5, 1200, to: _tomorrow),
        _s(12, 5, 1260, from: _tomorrow),
        _s(13, 5, 480, servings: 2, from: _tomorrow),
      ], _today);

      expect(t.stateOf(9), ScheduleRowState.fromTomorrow);
      expect(t.stateOf(8), ScheduleRowState.paused);
      expect(t.stateOf(13), ScheduleRowState.fromTomorrow);
      expect(t.stateOf(12), ScheduleRowState.fromTomorrow);
    });

    test('một sản phẩm tạm dừng nhiều giờ thành một nhóm theo ngày uống lại, uống lại sớm đứng trước', () {
      final t = buildTimetable([
        _s(1, 1, 1380, from: '2026-12-20'),
        _s(2, 2, 480, from: _nextWeek),
        _s(3, 2, 1200, from: _nextWeek),
      ], _today);
      expect(t.slots, isEmpty);
      expect(
        [
          for (final g in t.paused) (g.productId, g.resumeDay, [for (final s in g.schedules) s.id].join(',')),
        ],
        [(2, _nextWeek, '2,3'), (1, '2026-12-20', '1')],
      );
    });
  });

  group('lưu một giờ', () {
    test('chỉ ghi phần đổi: sửa lượng, bỏ sản phẩm, thêm sản phẩm', () {
      final a = _s(1, 1, 480);
      final b = _s(2, 2, 480);
      final c = _s(3, 3, 480);
      final edits = slotEdits(
        [
          (existing: a, productId: 1, servings: 1.0),
          (existing: b, productId: 2, servings: 2.0),
          (existing: c, productId: 3, servings: null),
          (existing: null, productId: 4, servings: 1.5),
          (existing: null, productId: 5, servings: null),
        ],
        timeOfDay: 480,
        all: [a, b, c],
        today: _today,
      );
      expect(_text(edits), ['revise:2:480:2.0', 'stop:3', 'start:4:480:1.5:$_today']);
    });

    test('đổi giờ là đổi mọi lịch còn tích', () {
      final a = _s(1, 1, 480);
      final b = _s(2, 2, 480);
      final edits = slotEdits(
        [(existing: a, productId: 1, servings: 1.0), (existing: b, productId: 2, servings: 1.0)],
        timeOfDay: 540,
        all: [a, b],
        today: _today,
      );
      expect(_text(edits), ['revise:1:540:1.0', 'revise:2:540:1.0']);
    });

    test('thêm lại sản phẩm còn lịch đến hết hôm nay ở đúng giờ đó thì bắt đầu từ ngày mai', () {
      final ending = _s(1, 1, 480, to: _tomorrow);
      List<String> add(int time) => _text(
        slotEdits([(existing: null, productId: 1, servings: 1.0)], timeOfDay: time, all: [ending], today: _today),
      );
      expect(add(480), ['start:1:480:1.0:$_tomorrow']);
      expect(add(720), ['start:1:720:1.0:$_today']);
    });
  });

  group('tạm dừng và uống lại', () {
    test('tạm dừng: lịch đang chạy kết thúc và hẹn lại; đổi ngày cho lịch đang tạm dừng; lịch đã đóng giữ nguyên', () {
      final edits = pauseEdits(
        [
          _s(1, 1, 480),
          _s(2, 1, 720, from: _nextWeek),
          _s(3, 1, 900, from: '2026-12-20'),
          _s(4, 1, 1000, to: _tomorrow),
        ],
        resumeDay: _nextWeek,
        today: _today,
      );
      expect(_text(edits), ['stop:1', 'start:1:480:1.0:$_nextWeek', 'stop:3', 'start:1:900:1.0:$_nextWeek']);
    });

    test('uống lại từ hôm nay; giờ còn lịch đến hết hôm nay thì từ ngày mai', () {
      final paused = [_s(2, 1, 480, from: _nextWeek), _s(3, 1, 720, from: _nextWeek)];
      final ending = _s(1, 1, 480, to: _tomorrow);
      expect(_text(resumeEdits(paused, [ending, ...paused], _today)), [
        'stop:2',
        'start:1:480:1.0:$_tomorrow',
        'stop:3',
        'start:1:720:1.0:$_today',
      ]);
    });
  });

  group('các ngày cần xét giới hạn trước khi lưu', () {
    Map<String, List<String>> days(List<Schedule> all, List<ScheduleEdit> edits, {Set<int> marked = const {}}) => {
      for (final e in previewEdits(all, edits, markedToday: marked, today: _today).entries)
        e.key: [for (final s in e.value) '${s.productId}@${s.timeOfDay}x${s.servings}'],
    };

    test('ngày áp dụng, ngày mai và ngày sản phẩm tạm dừng uống lại', () {
      final current = _s(1, 1, 480);
      final paused = _s(4, 3, 480, from: _nextWeek);
      final result = days(
        [current, paused],
        [
          ReviseSchedule(current, timeOfDay: 480, servings: 2),
          const StartSchedule(productId: 2, timeOfDay: 480, servings: 1, validFrom: _today),
        ],
        marked: {1},
      );
      expect(result.keys, [_today, _tomorrow, _nextWeek]);
      expect(result[_today], unorderedEquals(['1@480x1.0', '2@480x1.0']), reason: 'hôm nay đã đánh dấu lượng cũ');
      expect(result[_tomorrow], unorderedEquals(['1@480x2.0', '2@480x1.0']));
      expect(result[_nextWeek], unorderedEquals(['1@480x2.0', '2@480x1.0', '3@480x1.0']));
    });

    test('chỉ bỏ lịch thì không xét hôm nay', () {
      final current = _s(1, 1, 480);
      expect(days([current], [StopSchedule(current)]).keys, [_tomorrow]);
    });
  });
}
