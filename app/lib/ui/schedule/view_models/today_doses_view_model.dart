/// ViewModel của màn Lần uống hôm nay (PR 6.6b): lịch và trạng thái từng lần của hôm nay thật, lần uống đã ghi, lưu ý
/// theo lịch; ghi, bỏ qua, hủy bỏ qua.
///
/// Lịch đọc từ `ScheduleRepository`, sản phẩm và thành phần từ `SupplementRepository`, lần uống đã ghi từ
/// `JournalDayRepository`, giờ trong ngày từ cache cài đặt.
library;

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
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import 'scheduled_dose_actions.dart';

export '../../../domain/schedule_phase.dart';
export 'scheduled_dose_actions.dart';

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
       clearSkip = Command1(schedules.clearOccurrence) {
    final today = _now();
    day = dayKey(today);
    _schedules = schedules.watchDay(day, notifyListeners);
    _catalog = supplements.watchCatalog(notifyListeners);
    _settings = settings.watch(notifyListeners);
    _journal = journalDay.watchDay(today, notifyListeners);
  }

  final DateTime Function() _now;
  final ScheduleSafetyUseCase _safety;
  final ReferencePack pack;

  /// Ghi lần uống và hoàn tác.
  final ScheduledDoseActions actions;

  /// Bỏ qua một lần theo lịch.
  final Command1<void, OccurrenceRef> skip;

  /// Hủy bỏ qua.
  final Command1<void, OccurrenceRef> clearSkip;

  /// Hôm nay thật (`YYYY-MM-DD`) lúc mở màn.
  late final String day;

  late final CacheHandle<ScheduleDay> _schedules;
  late final CacheHandle<SupplementCatalog> _catalog;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<DayJournalData> _journal;

  DateTime get now => _now();
  bool get loaded => _schedules.loaded;
  List<Schedule> get schedules => _schedules.value.schedules;

  /// Các giờ có lịch, tăng dần.
  List<int> get times => {for (final s in schedules) s.timeOfDay}.toList()..sort();

  List<Schedule> schedulesAt(int timeOfDay) => [
    for (final s in schedules)
      if (s.timeOfDay == timeOfDay) s,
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

  ScheduleWindowPhase phaseOf(Schedule s, DateTime now) =>
      classifySchedulePhase(schedule: s, scheduleDay: day, now: now, occurrence: occurrenceOf(s));

  /// Lưu ý (không gồm gợi ý) theo lịch hôm nay, theo giờ.
  Map<int, List<String>> get noticesByTime {
    final out = <int, List<String>>{};
    for (final n in _safety.notices(
      schedules: schedules,
      ingredients: _catalog.value.ingredients,
      dayTimes: _settings.value.dayTimes,
    )) {
      if (n.severity == 'notice') (out[n.timeOfDay] ??= []).add(n.messageVi);
    }
    return out;
  }

  @override
  void dispose() {
    _schedules.cancel();
    _catalog.cancel();
    _settings.cancel();
    _journal.cancel();
    actions.dispose();
    skip.dispose();
    clearSkip.dispose();
    super.dispose();
  }
}
