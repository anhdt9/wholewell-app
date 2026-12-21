// Thời gian biểu uống (docs/specs/planner.md, đợt 1): phần thuần Dart. Nhóm theo giờ, nhận ra lịch tạm dừng, thay đổi
// khi lưu một giờ, tạm dừng, cho uống lại, và các ngày cần xét giới hạn trước khi lưu.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/repeat_range.dart';
import 'package:wholewell/domain/timetable.dart';

/// Thứ bảy 05/12/2026.
const _today = '2026-12-05';
const _tomorrow = '2026-12-06';
const _nextWeek = '2026-12-12';
const _past = '2026-11-01';

/// [resumes]: lịch từng chạy rồi nghỉ (tạm dừng), như `schedulesFrom` của CSDL đánh dấu.
Schedule _s(
  int id,
  int product,
  int time, {
  double servings = 1,
  String from = _past,
  String? to,
  bool resumes = false,
}) => Schedule(id, product, time, servings, from, to, afterBreak: resumes);

List<String> _text(Iterable<ScheduleEdit> edits) => [for (final e in edits) '$e'];

void main() {
  group('nhóm theo giờ', () {
    test('đang áp dụng, đến hết hôm nay, từ ngày mai, tạm dừng; lịch đã hết không hiện', () {
      final t = buildTimetable([
        _s(1, 1, 420),
        _s(2, 2, 1320, to: _tomorrow),
        _s(3, 2, 1380, from: _tomorrow),
        _s(4, 3, 1380, from: _nextWeek, resumes: true),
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
        _s(8, 4, 1200, from: _tomorrow, resumes: true),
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
        _s(1, 1, 1380, from: '2026-12-20', resumes: true),
        _s(2, 2, 480, from: _nextWeek, resumes: true),
        _s(3, 2, 1200, from: _nextWeek, resumes: true),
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

  group('lịch mới chưa tới ngày bắt đầu (đặc tả schedule-start-later)', () {
    test('không phải tạm dừng: nằm trong giờ của nó, sửa được; có ngày kết thúc cũng vậy', () {
      final t = buildTimetable([
        _s(1, 1, 420, from: _nextWeek),
        _s(2, 2, 480, from: _nextWeek, to: '2026-12-20'),
        _s(3, 3, 540, from: _tomorrow),
      ], _today);
      expect(
        [for (final r in t.rows) r.state],
        [ScheduleRowState.notStarted, ScheduleRowState.notStarted, ScheduleRowState.fromTomorrow],
      );
      expect(t.paused, isEmpty);
      expect([for (final s in t.slots) s.timeOfDay], [420, 480, 540]);
      expect(t.rows.every((r) => canEditSchedule(r, _today)), isTrue);
      expect(t.runningProducts, {3}, reason: 'chưa chạy thì chưa tạm dừng được');
    });

    test('chưa rõ ngày uống lại luôn là tạm dừng; lịch nối tiếp lịch vừa đổi thì không, dù từng có quãng nghỉ', () {
      final t = buildTimetable([
        _s(1, 1, 420, from: indefiniteResumeDay),
        _s(2, 2, 480, servings: 2, to: _tomorrow),
        _s(3, 2, 480, from: _tomorrow, resumes: true),
        _s(4, 3, 600, from: _nextWeek, to: '2026-12-20', resumes: true),
      ], _today);
      expect(t.stateOf(1), ScheduleRowState.paused);
      expect(t.stateOf(3), ScheduleRowState.fromTomorrow);
      expect(t.stateOf(4), ScheduleRowState.paused, reason: 'lịch tạm dừng có ngày kết thúc');
    });

    test('tạm dừng sản phẩm không kéo lịch tương lai về sớm hơn; lịch bắt đầu trong quãng nghỉ thì lùi lại', () {
      final later = _s(1, 1, 420, from: '2026-12-20');
      final inside = _s(2, 1, 480, from: '2026-12-08');
      final running = _s(3, 1, 540);
      expect(_text(pauseEdits([later, inside, running], resumeDay: _nextWeek, today: _today)), [
        'stop:2',
        'start:1:480:1.0:$_nextWeek',
        'stop:3',
        'start:1:540:1.0:$_nextWeek',
      ]);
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

  group('lưu một giờ theo thứ (đặc tả slot-weekly)', () {
    /// Thứ 2, 4, 6 (bit 0, 2, 4).
    const mwf = 1 | 4 | 16;
    Schedule weekly(int id, int product, int time, {int mask = mwf, String? to}) =>
        Schedule(id, product, time, 1, _past, to, weekdays: mask);

    test('lịch mới mang các thứ; không đổi gì thì không ghi; đổi lượng giữ thứ; đổi thứ ghi thứ mới', () {
      final a = weekly(1, 1, 480);
      List<String> save({double servings = 1, int weekdays = mwf, int time = 480}) => _text(
        slotEdits(
          [(existing: a, productId: 1, servings: servings), (existing: null, productId: 2, servings: null)],
          timeOfDay: time,
          all: [a],
          today: _today,
          weekdays: weekdays,
        ),
      );
      expect(
        _text(
          slotEdits(
            [(existing: null, productId: 2, servings: 1.0)],
            timeOfDay: 480,
            all: [a],
            today: _today,
            weekdays: mwf,
          ),
        ),
        ['start:2:480:1.0:$_today:w$mwf'],
      );
      expect(save(), isEmpty);
      expect(save(servings: 2), ['revise:1:480:2.0'], reason: 'giữ thứ cũ');
      expect(save(weekdays: 2 | 8), ['revise:1:480:1.0:w10']);
      expect(save(weekdays: allWeekdays), ['revise:1:480:1.0:w127'], reason: 'chọn đủ 7 thứ thành mỗi ngày');
    });

    test(
      'editableAt: đúng giờ và đúng các thứ; không giờ cố định và lịch có ngày kết thúc không sửa ở màn một giờ',
      () {
        final t = buildTimetable([
          _s(1, 1, 480),
          weekly(2, 2, 480),
          weekly(3, 3, 480),
          weekly(4, 1, 480, mask: 2 | 8),
          weekly(5, 2, 540, to: '2027-01-01'),
          const Schedule(6, 3, 480, 1, _past, null, weekdays: mwf, anytime: true),
        ], _today);
        expect([for (final s in t.editableAt(480)) s.id], [1], reason: 'mặc định: mỗi ngày');
        expect([for (final s in t.editableAt(480, weekdays: mwf)) s.id], [2, 3]);
        expect([for (final s in t.editableAt(480, weekdays: 2 | 8)) s.id], [4]);
        expect(t.editableAt(540, weekdays: mwf), isEmpty);
      },
    );

    test('xem trước giới hạn: có lịch theo thứ thì xét đủ 7 ngày liên tiếp từ ngày mai', () {
      final other = weekly(1, 2, 480, mask: 2);
      final byDay = previewEdits(
        [other],
        [const StartSchedule(productId: 1, timeOfDay: 540, servings: 1, validFrom: _today, weekdays: 2 | 4)],
        markedToday: const {},
        today: _today,
      );
      // Thứ bảy 05/12 (hôm nay) rồi 06/12 đến 12/12.
      expect(byDay.keys, [_today, for (var d = 6; d <= 12; d++) '2026-12-${d.toString().padLeft(2, '0')}']);
      // Thứ ba 08/12: lịch của sản phẩm 2 (thứ 3) và lịch mới của sản phẩm 1 (thứ 3, thứ 4).
      expect([for (final s in byDay['2026-12-08']!) s.productId], unorderedEquals([1, 2]));
      // Thứ tư 09/12 chỉ có lịch mới; thứ năm không có lịch nào.
      expect([for (final s in byDay['2026-12-09']!) s.productId], [1]);
      expect(byDay['2026-12-10'], isEmpty);
    });

    test('đổi thứ khi sửa: lịch xem trước theo thứ mới từ ngày áp dụng', () {
      final a = weekly(1, 1, 480);
      final byDay = previewEdits(
        [a],
        [ReviseSchedule(a, timeOfDay: 480, servings: 1, weekdays: 2)],
        markedToday: const {},
        today: _today,
      );
      // Chỉ thứ ba (08/12) còn lịch; thứ hai 07/12 không còn.
      expect([for (final s in byDay['2026-12-08']!) s.id], isNot(contains(1)));
      expect(byDay['2026-12-08'], hasLength(1));
      expect(byDay['2026-12-07'], isEmpty);
    });
  });

  group('tạm dừng và uống lại', () {
    test('tạm dừng: lịch đang chạy kết thúc và hẹn lại; đổi ngày cho lịch đang tạm dừng; lịch đã đóng giữ nguyên', () {
      final edits = pauseEdits(
        [
          _s(1, 1, 480),
          _s(2, 1, 720, from: _nextWeek),
          _s(3, 1, 900, from: '2026-12-20', resumes: true),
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

    test('tạm dừng chưa biết ngày uống lại: lịch hẹn lại vào ngày chưa rõ, xếp cuối mục Đang tạm dừng', () {
      expect(isIndefiniteResume(indefiniteResumeDay), isTrue);
      expect(isIndefiniteResume(_nextWeek), isFalse);

      final edits = pauseEdits([_s(1, 1, 480)], resumeDay: indefiniteResumeDay, today: _today);
      expect(_text(edits), ['stop:1', 'start:1:480:1.0:$indefiniteResumeDay']);

      final table = buildTimetable([
        _s(2, 1, 480, from: indefiniteResumeDay),
        _s(3, 2, 480, from: _nextWeek, resumes: true),
        _s(4, 3, 480, from: _nextWeek, resumes: true),
      ], _today);
      expect([for (final g in table.paused) g.productId], [2, 3, 1]);
      expect(isIndefiniteResume(table.paused.last.resumeDay), isTrue);
    });

    test('uống lại từ hôm nay cho lịch đang tạm dừng chưa rõ ngày', () {
      final paused = [_s(2, 1, 480, from: indefiniteResumeDay)];
      expect(_text(resumeEdits(paused, paused, _today)), ['stop:2', 'start:1:480:1.0:$_today']);
    });

    test('đổi từ chưa rõ ngày sang ngày thật', () {
      final paused = [_s(2, 1, 480, from: indefiniteResumeDay)];
      expect(_text(pauseEdits(paused, resumeDay: _nextWeek, today: _today)), ['stop:2', 'start:1:480:1.0:$_nextWeek']);
    });
  });

  group('ngày đủ để thấy mọi tổ hợp lịch (rà soát luồng 21/12/2026, mục 1)', () {
    const sunday = 1 << 6;
    List<String> span(String from, int n) {
      final out = <String>[];
      var day = from;
      for (var i = 0; i < n; i++, day = nextDay(day)) {
        out.add(day);
      }
      return out;
    }

    test('toàn lịch mỗi ngày: chỉ ngày đầu và mỗi mốc bắt đầu, kết thúc, kể cả xa hơn 7 ngày', () {
      final days = scheduleChangeDays([
        _s(1, 1, 480),
        _s(2, 2, 480, from: '2026-12-22'),
        _s(3, 3, 480, to: '2026-12-30'),
      ], _today);
      expect(days, [_today, '2026-12-22', '2026-12-30']);
    });

    test('khoảng có lịch theo thứ: tối đa 7 ngày, không vượt mốc kế tiếp', () {
      final days = scheduleChangeDays([
        _s(1, 1, 480),
        const Schedule(2, 2, 480, 1, '2026-12-22', '2027-01-10', weekdays: sunday),
        _s(3, 3, 480, from: '2026-12-25'),
      ], _today);
      expect(days, [_today, ...span('2026-12-22', 3), ...span('2026-12-25', 7), '2027-01-10']);
    });

    test('chỉ giữ ngày thỏa include; ngày uống lại chưa rõ không phải mốc', () {
      const draft = Schedule(-1, 1, 480, 1, _today, null, weekdays: sunday);
      final days = scheduleChangeDays(
        [draft, _s(2, 2, 480, from: '2026-12-22'), _s(3, 3, 480, from: indefiniteResumeDay)],
        _today,
        include: draft.runsOn,
      );
      expect(days, ['2026-12-06', '2026-12-27']);
    });

    test('Thêm giờ: lịch theo thứ từ hôm nay và lịch khác bắt đầu sau 2 tuần cùng chạy vào chủ nhật 27/12', () {
      final byDay = previewEdits(
        [_s(1, 2, 480, from: '2026-12-22')],
        [const StartSchedule(productId: 1, timeOfDay: 540, servings: 1, validFrom: _today, weekdays: sunday)],
        markedToday: const {},
        today: _today,
      );
      expect([for (final s in byDay['2026-12-27']!) s.productId], unorderedEquals([1, 2]));
    });
  });

  group('khoảng ngày và thứ (rà soát luồng 21/12/2026, mục 5, 6)', () {
    test('ngày chạy đầu tiên trong khoảng, gồm cả ngày cuối', () {
      // 05/12 là thứ bảy.
      expect(firstRunDay(1 << 6, _today, null), _tomorrow);
      expect(firstRunDay(1 << 6, _today, _today), isNull);
      expect(firstRunDay(1 << 6, _today, _tomorrow), _tomorrow);
      expect(firstRunDay(allWeekdays, _today, _today), _today);
      expect(firstRunDay(0, _today, null), isNull);
    });

    test('ngày đầu tiên hai lịch cùng chạy', () {
      const daily = Schedule(1, 1, 480, 1, '2026-12-20', null);
      expect(firstSharedDay(daily, const Schedule(2, 1, 480, 1, _today, '2026-12-20')), isNull, reason: 'nối tiếp');
      expect(firstSharedDay(daily, const Schedule(2, 1, 480, 1, _today, '2026-12-21')), '2026-12-20');
      // 20/12 là chủ nhật; lịch chỉ thứ hai từ 20/12 đến hết 20/12: không có ngày chung.
      expect(firstSharedDay(daily, const Schedule(2, 1, 480, 1, '2026-12-20', '2026-12-21', weekdays: 1)), isNull);
      expect(firstSharedDay(daily, const Schedule(2, 1, 480, 1, _today, null, weekdays: 1)), '2026-12-21');
      expect(firstSharedDay(daily, const Schedule(2, 1, 480, 1, _today, null, weekdays: 0)), isNull);
    });
  });

  group('các ngày cần xét giới hạn trước khi lưu', () {
    Map<String, List<String>> days(List<Schedule> all, List<ScheduleEdit> edits, {Set<int> marked = const {}}) => {
      for (final e in previewEdits(all, edits, markedToday: marked, today: _today).entries)
        e.key: [for (final s in e.value) '${s.productId}@${s.timeOfDay}x${s.servings}'],
    };

    test('ngày uống lại chưa rõ không thành ngày cần xét giới hạn', () {
      final current = _s(1, 1, 480);
      final edits = pauseEdits([current], resumeDay: indefiniteResumeDay, today: _today);
      final result = previewEdits([current], edits, markedToday: const {}, today: _today);
      expect(result.keys, [_tomorrow]);
      expect(result[_tomorrow], isEmpty, reason: 'từ ngày mai không còn lần uống nào');
      expect(
        previewEdits(
          [_s(2, 1, 480, from: indefiniteResumeDay)],
          const [],
          markedToday: const {},
          today: _today,
        ).keys,
        [_tomorrow],
      );
    });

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
