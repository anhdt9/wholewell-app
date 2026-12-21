/// Thời gian biểu uống hằng ngày (đặc tả planner, đợt 1): nhóm lịch theo giờ, nhận ra lịch đang tạm dừng, tính thay đổi
/// khi lưu một giờ, tạm dừng, cho uống lại. Thuần Dart, không đọc ghi gì.
///
/// Tạm dừng không có trường riêng: lịch cũ kết thúc, lịch mới bắt đầu sau quãng nghỉ. Lịch bắt đầu sau hôm nay là đang
/// tạm dừng khi ngày uống lại chưa rõ, hoặc chính lịch đó từng chạy rồi nghỉ ([Schedule.afterBreak]) và không nối tiếp
/// lịch nào (không lịch nào của sản phẩm kết thúc đúng ngày nó bắt đầu). Còn lại là lịch mới chưa tới ngày bắt đầu.
library;

import 'package:journal_db/models.dart';

import 'models/schedule_edit.dart';

export 'models/schedule_edit.dart';

/// Đang áp dụng, đã kết thúc nhưng còn đến hết hôm nay, chỉ có hôm nay (lịch một lần: bắt đầu hôm nay, hết hôm nay),
/// bắt đầu từ ngày mai, bắt đầu từ một ngày xa hơn, hoặc đang tạm dừng.
enum ScheduleRowState { current, untilToday, onlyToday, fromTomorrow, notStarted, paused }

typedef TimetableRow = ({Schedule schedule, ScheduleRowState state});

/// Một giờ uống trong ngày.
typedef TimeSlot = ({int timeOfDay, List<TimetableRow> rows});

/// Các lịch cùng giờ (`timeOfDay`, null với lịch không giờ cố định) và cùng các thứ (`weekdays`).
typedef KindSlot = ({int? timeOfDay, int weekdays, List<TimetableRow> rows});

/// Các lịch đang tạm dừng của một sản phẩm cùng ngày uống lại `resumeDay`.
typedef PausedGroup = ({int productId, String resumeDay, List<Schedule> schedules});

/// Dòng sửa được ở màn đặt lịch của sản phẩm: không tạm dừng, chưa kết thúc hoặc kết thúc xa ([today]: hôm nay).
bool canEditSchedule(TimetableRow r, String today) =>
    r.state != ScheduleRowState.paused &&
    (r.schedule.validTo == null || r.schedule.validTo!.compareTo(nextDay(today)) > 0);

/// Lịch chỉ có hôm nay: bắt đầu hôm nay và hết hiệu lực hết hôm nay (lịch một lần; lịch hằng ngày thêm hôm nay rồi bỏ
/// cùng ngày cũng vậy).
bool isOnlyToday(Schedule s, String today) => s.validFrom == today && s.validTo == nextDay(today);

/// Dòng còn đổi được ở màn một giờ: lịch có giờ (mỗi ngày hay theo thứ), chưa có ngày kết thúc và không tạm dừng. Lịch
/// không giờ hay có ngày kết thúc sửa ở màn đặt lịch của sản phẩm.
bool isEditableRow(TimetableRow r) =>
    r.schedule.validTo == null && r.state != ScheduleRowState.paused && !r.schedule.anytime;

class Timetable {
  Timetable._(this.rows, this.today);

  /// Mọi lịch còn hiệu lực hôm nay hoặc sau đó, theo giờ, sản phẩm, mã.
  final List<TimetableRow> rows;

  /// Hôm nay (`YYYY-MM-DD`).
  final String today;

  /// Các giờ hằng ngày có lịch (mỗi ngày, có giờ; không tạm dừng, không phải lịch chỉ hôm nay), tăng dần.
  late final List<TimeSlot> slots = _groupByTime((r) => _shown(r) && r.schedule.daily && !r.schedule.anytime);

  /// Các giờ có lịch theo thứ (có giờ), tăng dần, mỗi giờ tách theo các thứ.
  late final List<KindSlot> weekly = _groupKind(
    (r) => _shown(r) && !r.schedule.daily && !r.schedule.anytime,
    byTime: true,
  );

  /// Lịch không giờ cố định, tách theo các thứ.
  late final List<KindSlot> anytime = _groupKind((r) => _shown(r) && r.schedule.anytime, byTime: false);

  List<KindSlot> _groupKind(bool Function(TimetableRow) test, {required bool byTime}) {
    final keys = <(int?, int)>{};
    for (final r in rows) {
      if (test(r)) keys.add((byTime ? r.schedule.timeOfDay : null, r.schedule.weekdays));
    }
    final sorted = keys.toList()
      ..sort((a, b) {
        final t = (a.$1 ?? -1).compareTo(b.$1 ?? -1);
        return t != 0 ? t : a.$2.compareTo(b.$2);
      });
    return [
      for (final (time, mask) in sorted)
        (
          timeOfDay: time,
          weekdays: mask,
          rows: [
            for (final r in rows)
              if (test(r) && r.schedule.weekdays == mask && (!byTime || r.schedule.timeOfDay == time)) r,
          ],
        ),
    ];
  }

  List<TimeSlot> _groupByTime(bool Function(TimetableRow) test) => [
    for (final time in {
      for (final r in rows)
        if (test(r)) r.schedule.timeOfDay,
    })
      (
        timeOfDay: time,
        rows: [
          for (final r in rows)
            if (test(r) && r.schedule.timeOfDay == time) r,
        ],
      ),
  ];

  /// Dòng nằm ở các nhóm theo giờ (không tạm dừng, không phải lịch chỉ hôm nay).
  static bool _shown(TimetableRow r) => r.state != ScheduleRowState.paused && r.state != ScheduleRowState.onlyToday;

  /// Lịch chỉ có hôm nay (lịch một lần), theo giờ.
  late final List<TimetableRow> onlyToday = [
    for (final r in rows)
      if (r.state == ScheduleRowState.onlyToday) r,
  ];

  /// Lịch đang tạm dừng theo sản phẩm và ngày uống lại; uống lại sớm đứng trước.
  late final List<PausedGroup> paused = _paused();

  /// Sản phẩm có lịch đang chạy hay sắp đổi từ ngày mai: tạm dừng được (lịch có ngày kết thúc còn xa cũng tính).
  late final Set<int> runningProducts = {
    for (final r in rows)
      if (r.state == ScheduleRowState.current || r.state == ScheduleRowState.fromTomorrow) r.schedule.productId,
  };

  List<PausedGroup> _paused() {
    final groups = <(int, String), List<Schedule>>{};
    for (final r in rows) {
      if (r.state != ScheduleRowState.paused) continue;
      (groups[(r.schedule.productId, r.schedule.validFrom)] ??= []).add(r.schedule);
    }
    final out = [for (final e in groups.entries) (productId: e.key.$1, resumeDay: e.key.$2, schedules: e.value)];
    out.sort((a, b) {
      final day = a.resumeDay.compareTo(b.resumeDay);
      if (day != 0) return day;
      final time = a.schedules.first.timeOfDay.compareTo(b.schedules.first.timeOfDay);
      return time != 0 ? time : a.productId.compareTo(b.productId);
    });
    return out;
  }

  ScheduleRowState? stateOf(int scheduleId) {
    for (final r in rows) {
      if (r.schedule.id == scheduleId) return r.state;
    }
    return null;
  }

  /// Lịch còn đổi được ở giờ [timeOfDay] vào đúng các thứ [weekdays] (mặc định mỗi ngày).
  List<Schedule> editableAt(int timeOfDay, {int weekdays = allWeekdays}) => [
    for (final r in rows)
      if (r.schedule.timeOfDay == timeOfDay && r.schedule.weekdays == weekdays && isEditableRow(r)) r.schedule,
  ];

  /// Lịch của [productIds] còn chạy tới ngày mai trở đi (chưa kết thúc hoặc kết thúc xa), gồm cả lịch đang tạm dừng.
  List<Schedule> openSchedules(Set<int> productIds) => [
    for (final r in rows)
      if (productIds.contains(r.schedule.productId) &&
          (r.schedule.validTo == null || r.schedule.validTo!.compareTo(nextDay(today)) > 0))
        r.schedule,
  ];
}

/// Thời gian biểu tính tới [today] từ các lịch chưa kết thúc.
Timetable buildTimetable(Iterable<Schedule> schedules, String today) {
  final live = [
    for (final s in schedules)
      if (scheduleNotEnded(s, today)) s,
  ]..sort(_byTimeProductId);
  bool startsLater(Schedule s) => s.validFrom.compareTo(today) > 0;
  // Ghép mỗi lịch bắt đầu sau hôm nay với một lịch kết thúc đúng ngày đó: cùng giờ trước, rồi giờ khác (đổi giờ).
  final ending = [
    for (final s in live)
      if (s.validTo != null) s,
  ];
  final following = <int>{};
  for (final sameTime in const [true, false]) {
    for (final next in live) {
      if (!startsLater(next) || following.contains(next.id)) continue;
      final i = ending.indexWhere(
        (e) =>
            e.productId == next.productId &&
            e.validTo == next.validFrom &&
            (!sameTime || e.timeOfDay == next.timeOfDay),
      );
      if (i < 0) continue;
      ending.removeAt(i);
      following.add(next.id);
    }
  }
  ScheduleRowState stateOf(Schedule s) {
    if (startsLater(s)) {
      final resumes = s.afterBreak && !following.contains(s.id);
      if (resumes || isIndefiniteResume(s.validFrom)) return ScheduleRowState.paused;
      return s.validFrom == nextDay(today) ? ScheduleRowState.fromTomorrow : ScheduleRowState.notStarted;
    }
    if (s.validTo == null || s.validTo!.compareTo(nextDay(today)) > 0) return ScheduleRowState.current;
    return isOnlyToday(s, today) ? ScheduleRowState.onlyToday : ScheduleRowState.untilToday;
  }

  return Timetable._([for (final s in live) (schedule: s, state: stateOf(s))], today);
}

/// Một thời gian biểu trên màn Thời gian biểu uống (đặc tả timetables): bản dựng giờ của nó (rỗng khi đang tắt), số giờ
/// khác nhau và số sản phẩm.
class ScheduleSetSection {
  const ScheduleSetSection({
    required this.set,
    required this.timetable,
    required this.hourCount,
    required this.productCount,
  });

  final ScheduleSet set;
  final Timetable timetable;
  final int hourCount;
  final int productCount;

  bool get enabled => set.enabled;
}

/// Các thời gian biểu, cái đang chạy lên đầu rồi theo mã; mỗi cái dựng từ lịch của nó trong [upcoming]; thời gian biểu
/// đang tắt đếm giờ và sản phẩm từ lịch bị tắt trong [suspended]. Lịch không giờ cố định tính một "giờ" chung.
List<ScheduleSetSection> buildScheduleSetSections({
  required Iterable<ScheduleSet> sets,
  required Iterable<Schedule> upcoming,
  required Iterable<Schedule> suspended,
  required String today,
}) {
  ({int hours, int products}) count(Iterable<Schedule> schedules) => (
    hours:
        {
          for (final s in schedules)
            if (!s.anytime) s.timeOfDay,
        }.length +
        (schedules.any((s) => s.anytime) ? 1 : 0),
    products: {for (final s in schedules) s.productId}.length,
  );
  final ordered = [
    for (final set in sets)
      if (set.enabled) set,
    for (final set in sets)
      if (!set.enabled) set,
  ];
  return [
    for (final set in ordered)
      if (set.enabled)
        () {
          final timetable = buildTimetable([
            for (final s in upcoming)
              if (s.setId == set.id) s,
          ], today);
          final c = count([
            for (final r in timetable.rows)
              if (r.state != ScheduleRowState.paused) r.schedule,
          ]);
          return ScheduleSetSection(
            set: set,
            timetable: timetable,
            hourCount: c.hours,
            productCount: {for (final r in timetable.rows) r.schedule.productId}.length,
          );
        }()
      else
        () {
          final c = count([
            for (final s in suspended)
              if (s.setId == set.id) s,
          ]);
          return ScheduleSetSection(
            set: set,
            timetable: buildTimetable(const [], today),
            hourCount: c.hours,
            productCount: c.products,
          );
        }(),
  ];
}

int _byTimeProductId(Schedule a, Schedule b) {
  var c = a.timeOfDay.compareTo(b.timeOfDay);
  if (c != 0) return c;
  c = a.productId.compareTo(b.productId);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// Lịch có hiệu lực trong [day] (khoảng `[validFrom, validTo)`) và trúng thứ của [day].
List<Schedule> activeOn(Iterable<Schedule> schedules, String day) => [
  for (final s in schedules)
    if (s.runsOn(day)) s,
];

/// Ngày bắt đầu của lịch mới ở giờ [timeOfDay]: hôm nay; sản phẩm còn lịch đã kết thúc nhưng đến hết hôm nay ở đúng giờ
/// đó (lần hôm nay đã đánh dấu) thì ngày mai, để hôm nay không có hai lần.
String newScheduleStart(Iterable<Schedule> all, int productId, int timeOfDay, String today) {
  final taken = activeOn(
    all,
    today,
  ).any((s) => s.productId == productId && s.timeOfDay == timeOfDay && s.validTo == nextDay(today));
  return taken ? nextDay(today) : today;
}

/// Một dòng sản phẩm của màn một giờ: lịch đang sửa (null khi thêm mới) và số khẩu phần (null khi không tích).
typedef SlotEntry = ({Schedule? existing, int productId, double? servings});

/// Thay đổi khi lưu một giờ với [entries] vào các thứ [weekdays] (mặc định mỗi ngày); lịch không đổi thì không có thay đổi
/// nào.
List<ScheduleEdit> slotEdits(
  List<SlotEntry> entries, {
  required int timeOfDay,
  required Iterable<Schedule> all,
  required String today,
  int weekdays = allWeekdays,
  int? setId,
}) => [
  for (final (:existing, :productId, :servings) in entries)
    if (existing == null) ...[
      if (servings != null)
        StartSchedule(
          productId: productId,
          timeOfDay: timeOfDay,
          servings: servings,
          validFrom: newScheduleStart(all, productId, timeOfDay, today),
          weekdays: weekdays,
          setId: setId,
        ),
    ] else if (servings == null)
      StopSchedule(existing)
    else if (existing.timeOfDay != timeOfDay || existing.servings != servings || existing.weekdays != weekdays)
      ReviseSchedule(
        existing,
        timeOfDay: timeOfDay,
        servings: servings,
        weekdays: existing.weekdays == weekdays ? null : weekdays,
      ),
];

/// Thay đổi để [schedules] nghỉ tới [resumeDay] (sau [today]). Lịch đã có ngày kết thúc giữ nguyên; lịch đang tạm dừng
/// đổi sang ngày uống lại mới; lịch mới bắt đầu sau [resumeDay] giữ nguyên, không bị kéo về sớm hơn.
List<ScheduleEdit> pauseEdits(Iterable<Schedule> schedules, {required String resumeDay, required String today}) => [
  for (final s in schedules)
    if ((s.validTo == null || s.validTo!.compareTo(resumeDay) > 0) &&
        !(s.validFrom == resumeDay && s.validFrom.compareTo(today) > 0) &&
        !(s.validFrom.compareTo(resumeDay) > 0 && !s.afterBreak && !isIndefiniteResume(s.validFrom))) ...[
      StopSchedule(s),
      StartSchedule.like(s, validFrom: resumeDay),
    ],
];

/// Thay đổi để các lịch đang tạm dừng [paused] uống lại ngay ([all]: mọi lịch chưa kết thúc).
List<ScheduleEdit> resumeEdits(List<Schedule> paused, Iterable<Schedule> all, String today) => [
  for (final s in paused) ...[
    StopSchedule(s),
    StartSchedule.like(s, validFrom: newScheduleStart(all, s.productId, s.timeOfDay, today)),
  ],
];

/// Các ngày từ [from] đủ để thấy mọi tổ hợp lịch cùng chạy của [schedules]: mỗi mốc tập lịch đang chạy đổi (lịch bắt
/// đầu hay kết thúc sau [from]) mở một khoảng ổn định; khoảng nào có lịch theo thứ thì xét tối đa 7 ngày đầu (đủ mỗi
/// thứ), toàn lịch mỗi ngày thì chỉ ngày đầu. Ngày uống lại chưa rõ không phải mốc thật. [include]: chỉ giữ ngày thỏa
/// (vd. ngày lịch đang nhập chạy). Trả về theo thứ tự ngày (rà soát luồng 21/12/2026, mục 1).
List<String> scheduleChangeDays(Iterable<Schedule> schedules, String from, {bool Function(String day)? include}) {
  final real = [
    for (final s in schedules)
      if (!isIndefiniteResume(s.validFrom)) s,
  ];
  final marks = <String>{
    from,
    for (final s in real) ...[
      if (s.validFrom.compareTo(from) > 0) s.validFrom,
      if (s.validTo case final to? when to.compareTo(from) > 0) to,
    ],
  }.toList()..sort();
  final days = <String>[];
  for (var i = 0; i < marks.length; i++) {
    final start = marks[i];
    final end = i + 1 < marks.length ? marks[i + 1] : null;
    final weekly = real.any((s) => !s.daily && s.runsOnRange(start, end));
    var day = start;
    for (var n = 0; n < (weekly ? 7 : 1) && (end == null || day.compareTo(end) < 0); n++) {
      if (include?.call(day) ?? true) days.add(day);
      day = nextDay(day);
    }
  }
  return days;
}

extension on Schedule {
  /// Lịch còn hiệu lực trong khoảng `[start, end)` (`end` null: không giới hạn).
  bool runsOnRange(String start, String? end) =>
      (end == null || validFrom.compareTo(end) < 0) && (validTo == null || validTo!.compareTo(start) > 0);
}

/// Lịch của từng ngày cần xét giới hạn an toàn sau khi ghi [edits], theo quy tắc của CSDL ([markedToday]: lịch đã đánh
/// dấu hôm nay). Gồm ngày bắt đầu của từng lịch mới hay lịch đổi, ngày mai, và mỗi ngày có lịch bắt đầu sau hôm nay
/// (đổi từ ngày mai, tạm dừng uống lại).
Map<String, List<Schedule>> previewEdits(
  Iterable<Schedule> schedules,
  List<ScheduleEdit> edits, {
  required Set<int> markedToday,
  required String today,
}) {
  final result = [...schedules];
  final days = {nextDay(today)};
  var draftId = -1;
  String effective(Schedule s) {
    final from = markedToday.contains(s.id) ? nextDay(today) : today;
    return from.compareTo(s.validFrom) < 0 ? s.validFrom : from;
  }

  void close(Schedule s, String to) {
    final i = result.indexWhere((x) => x.id == s.id);
    if (i >= 0) result[i] = s.withValidTo(to);
  }

  void open(
    int productId,
    int timeOfDay,
    double servings,
    String from, {
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
  }) {
    result.add(
      Schedule(
        draftId--,
        productId,
        timeOfDay,
        servings,
        from,
        validTo,
        weekdays: weekdays,
        anytime: anytime,
        remind: remind,
      ),
    );
    // Ngày uống lại chưa rõ không phải ngày thật để xét giới hạn.
    if (!isIndefiniteResume(from)) days.add(from);
  }

  for (final edit in edits) {
    switch (edit) {
      case StopSchedule(:final schedule):
        close(schedule, effective(schedule));
      case ReviseSchedule(:final schedule, :final timeOfDay, :final servings, :final weekdays):
        final from = effective(schedule);
        close(schedule, from);
        open(
          schedule.productId,
          timeOfDay,
          servings,
          from,
          validTo: schedule.validTo,
          weekdays: weekdays ?? schedule.weekdays,
          anytime: schedule.anytime,
          remind: schedule.remind,
        );
      case StartSchedule(
        :final productId,
        :final timeOfDay,
        :final servings,
        :final validFrom,
        :final validTo,
        :final weekdays,
        :final anytime,
        :final remind,
      ):
        open(
          productId,
          timeOfDay,
          servings,
          validFrom,
          validTo: validTo,
          weekdays: weekdays,
          anytime: anytime,
          remind: remind,
        );
    }
  }
  // Từ ngày mai (mọi thay đổi đã áp dụng): mỗi mốc lịch bắt đầu, kết thúc, kể cả lịch bắt đầu xa hơn 7 ngày; khoảng
  // có lịch theo thứ thì đủ 7 thứ.
  days.addAll(
    scheduleChangeDays([
      for (final s in result)
        if (scheduleNotEnded(s, today)) s,
    ], nextDay(today)),
  );
  return {for (final day in days.toList()..sort()) day: activeOn(result, day)};
}
