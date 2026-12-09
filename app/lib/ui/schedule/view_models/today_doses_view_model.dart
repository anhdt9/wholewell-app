/// ViewModel của màn Lần uống hôm nay (PR 6.6b): lịch và trạng thái từng lần của hôm nay thật, lần uống đã ghi, lưu ý
/// theo lịch; ghi, bỏ qua, hủy bỏ qua.
///
/// Lịch đọc từ `ScheduleRepository`, sản phẩm và thành phần từ `SupplementRepository`, lần uống đã ghi từ
/// `JournalDayRepository`, giờ trong ngày từ cache cài đặt.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/schedule_phase.dart';
import '../../../domain/timetable.dart';
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import 'scheduled_dose_actions.dart';

export '../../../domain/schedule_phase.dart';
export 'scheduled_dose_actions.dart';

/// Trạng thái chung của một giờ uống, cho dấu trên dòng thời gian: [due] có lần đang đến giờ hoặc quá giờ chưa đánh
/// dấu; [upcoming] còn lần chưa tới giờ; [settled] đã đánh dấu hết nhưng có lần bỏ qua; [taken] đã uống hết.
enum DoseSlotStatus { due, upcoming, settled, taken }

class TodayDosesViewModel extends ChangeNotifier {
  TodayDosesViewModel({
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SettingsRepository settings,
    required JournalDayRepository journalDay,
    required SupplementDoseRepository doses,
    required this.pack,
    DateTime Function()? now,
  }) : _now = now ?? (() => clock.now()),
       _safety = ScheduleSafetyUseCase(pack),
       actions = ScheduledDoseActions(doses: doses, journalDay: journalDay),
       skip = Command1(schedules.skipOccurrence),
       clearSkip = Command1(schedules.clearOccurrence),
       _scheduleRepo = schedules,
       _journalDayRepo = journalDay {
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
    _sets = schedules.watchSets(notifyListeners);
    _bindDay(_now());
  }

  final ScheduleRepository _scheduleRepo;
  final JournalDayRepository _journalDayRepo;
  final ScheduleSafetyUseCase _safety;
  Timer? _tick;
  bool _disposed = false;

  void _bindDay(DateTime today) {
    day = dayKey(today);
    _schedules = _scheduleRepo.watchDay(day, _onData);
    _upcoming = _scheduleRepo.watchFrom(day, notifyListeners);
    _journal = _journalDayRepo.watchDay(today, notifyListeners);
    _armTick();
  }

  void _onData() {
    _armTick();
    notifyListeners();
  }

  /// Hẹn làm mới tới mốc đổi pha kế tiếp hoặc nửa đêm (rà soát 03/12, L1): nút và trạng thái tự đổi khi màn mở.
  void _armTick() {
    _tick?.cancel();
    if (_disposed) return;
    final now = _now();
    final wait = nextSchedulePhaseChange(times, now).difference(now);
    _tick = Timer(wait.isNegative ? Duration.zero : wait, refresh);
  }

  /// Làm mới theo giờ hiện tại (hẹn giờ, app trở lại): qua ngày thì chuyển sang lịch của ngày mới.
  void refresh() {
    if (_disposed) return;
    final today = _now();
    if (dayKey(today) != day) {
      _schedules.cancel();
      _upcoming.cancel();
      _journal.cancel();
      _bindDay(today);
    } else {
      _armTick();
    }
    notifyListeners();
  }

  final DateTime Function() _now;
  final ReferencePack pack;

  /// Ghi lần uống và hoàn tác.
  final ScheduledDoseActions actions;

  /// Bỏ qua một lần theo lịch.
  final Command1<void, OccurrenceRef> skip;

  /// Hủy bỏ qua.
  final Command1<void, OccurrenceRef> clearSkip;

  /// Hôm nay thật (`YYYY-MM-DD`); đổi khi qua nửa đêm ([refresh]).
  late String day;

  late CacheHandle<ScheduleDay> _schedules;

  /// Mọi lịch chưa kết thúc: để biết lịch đang tạm dừng khi hôm nay không có lần uống nào.
  late CacheHandle<List<Schedule>> _upcoming;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<ScheduleSetsData> _sets;
  late CacheHandle<DayJournalData> _journal;

  DateTime get now => _now();
  bool get loaded => _schedules.loaded;

  List<CacheHandle<Object?>?> get _loadHandles => [_schedules];

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi (rà soát sâu 09/12/2026, P1-1).
  bool get loadFailed => anyFirstLoadFailed(_loadHandles);

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    await retryFailedLoads(_loadHandles);
    if (_disposed) return;
    notifyListeners();
  }

  List<Schedule> get schedules => _schedules.value.schedules;

  /// Chất vượt giới hạn an toàn trong ngày hôm nay (không tính thức ăn), vượt nhiều nhất trước: các lần bổ sung đã ghi
  /// hôm nay (của mọi thời gian biểu) cộng phần chưa uống của lịch đang chạy; rỗng khi chưa có hồ sơ hay không chất nào
  /// vượt.
  List<UlFlag> get ulFlags => _safety.todayUlFlags(
    profile: _settings.value.profile,
    pending: [
      for (final s in schedules)
        if (occurrenceOf(s) == null) s,
    ],
    taken: _journal.value.doses,
    products: _catalog.value.products,
    ingredients: _catalog.value.ingredients,
  );

  /// Chế độ thận trọng (thêm dòng nhắc chung ở bảng chi tiết).
  bool get caution => _settings.value.caution;

  /// Đã đọc Kho và chưa có sản phẩm nào: màn trống mời thêm sản phẩm.
  bool get hasNoProducts => _catalog.loaded && _catalog.value.products.isEmpty;

  /// Ngày uống lại sớm nhất khi mọi lịch đều đang tạm dừng; null khi còn giờ đang chạy hay không có lịch tạm dừng.
  String? get allPausedUntil {
    final timetable = buildTimetable(_upcoming.value, day);
    return timetable.slots.isEmpty &&
            timetable.weekly.isEmpty &&
            timetable.anytime.isEmpty &&
            timetable.paused.isNotEmpty
        ? timetable.paused.first.resumeDay
        : null;
  }

  /// Có thời gian biểu nhưng không cái nào đang chạy (tại một thời điểm chỉ một cái chạy): hôm nay không có lịch uống.
  bool get noneRunning => _sets.value.sets.isNotEmpty && !_sets.value.sets.any((s) => s.enabled);

  /// Hôm nay không có lần uống nào nhưng còn lịch đang chạy (không trúng thứ hôm nay).
  bool get noneToday {
    if (schedules.isNotEmpty) return false;
    final timetable = buildTimetable(_upcoming.value, day);
    return timetable.rows.any((r) => r.state != ScheduleRowState.paused);
  }

  /// Các giờ có lịch (không kể lịch không giờ cố định), tăng dần.
  List<int> get times => {
    for (final s in schedules)
      if (!s.anytime) s.timeOfDay,
  }.toList()..sort();

  List<Schedule> schedulesAt(int timeOfDay) => [
    for (final s in schedules)
      if (!s.anytime && s.timeOfDay == timeOfDay) s,
  ];

  /// Lịch không giờ cố định của hôm nay: nhóm "Trong ngày", đánh dấu lúc nào cũng được.
  List<Schedule> get anytimeSchedules => [
    for (final s in schedules)
      if (s.anytime) s,
  ];

  Occurrence? occurrenceOf(Schedule s) {
    for (final o in _schedules.value.occurrences) {
      if (o.scheduleId == s.id) return o;
    }
    return null;
  }

  /// Lần uống đã ghi cho lần theo lịch [s].
  DoseEntry? doseOf(Schedule s) {
    final id = occurrenceOf(s)?.doseEntryId;
    if (id == null) return null;
    for (final d in _journal.value.doses) {
      if (d.id == id) return d;
    }
    return null;
  }

  Product? productOf(int productId) {
    for (final p in _catalog.value.products) {
      if (p.product.id == productId) return p.product;
    }
    return null;
  }

  /// Pha của lần theo lịch [s]: đã uống, bỏ qua, hoặc theo giờ như thẻ ở Hôm nay (còn sớm tới đúng giờ uống, rồi trong
  /// khung 2 giờ, rồi quá giờ).
  ScheduleWindowPhase phaseOf(Schedule s, DateTime now) {
    final occurrence = occurrenceOf(s);
    if (occurrence != null) {
      return classifySchedulePhase(schedule: s, scheduleDay: day, now: now, occurrence: occurrence);
    }
    return classifyNextDosePhase(schedule: s, scheduleDay: day, now: now);
  }

  DoseSlotStatus slotStatusAt(int timeOfDay, DateTime now) {
    final phases = {for (final s in schedulesAt(timeOfDay)) phaseOf(s, now)};
    if (phases.contains(ScheduleWindowPhase.inWindow) || phases.contains(ScheduleWindowPhase.overdue)) {
      return DoseSlotStatus.due;
    }
    if (phases.contains(ScheduleWindowPhase.early)) return DoseSlotStatus.upcoming;
    return phases.contains(ScheduleWindowPhase.skipped) ? DoseSlotStatus.settled : DoseSlotStatus.taken;
  }

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    _schedules.cancel();
    _upcoming.cancel();
    _catalog.cancel();
    _settings.cancel();
    _sets.cancel();
    _journal.cancel();
    actions.dispose();
    skip.dispose();
    clearSkip.dispose();
    super.dispose();
  }
}
