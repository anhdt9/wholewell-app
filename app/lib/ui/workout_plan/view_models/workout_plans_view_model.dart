/// ViewModel của màn Lịch tập (đặc tả planner, đợt 4; thiết kế planner, "Đợt 4. Lịch tập"): buổi hôm nay, buổi chưa
/// đánh dấu của 7 ngày trước, các lịch, tổng theo lịch của tuần; đánh dấu, bỏ qua, ghi khác dự kiến và Hoàn tác.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/workout_plan_repository.dart';
import '../../../domain/workout_plans.dart';

export '../../../domain/workout_plans.dart'
    show PlanSession, PlanSessionLog, PlanSessionStatus, isWorkoutSessionEarly, planLogTime, shiftDay;

class WorkoutPlansViewModel extends ChangeNotifier {
  WorkoutPlansViewModel({
    required WorkoutPlanRepository plans,
    required SettingsRepository settings,
    required this.pack,
  }) : _repo = plans,
       _now = clock.now() {
    _settings = settings.watch(_onUpdate);
    _data = plans.watch(today, _onUpdate);
    take = Command1(_take);
    logDifferent = Command1(_logDifferent);
    skip = Command1((s) => _repo.skip(s.ref));
    clearSkip = Command1((s) => _repo.clearSkip(s.ref));
    _armTick();
  }

  final WorkoutPlanRepository _repo;
  final ReferencePack pack;
  late final CacheHandle<SettingsData> _settings;
  late CacheHandle<WorkoutPlanData> _data;
  DateTime _now;
  Timer? _tick;
  bool _disposed = false;

  void _onUpdate() {
    _armTick();
    notifyListeners();
  }

  void _armTick() {
    _tick?.cancel();
    if (_disposed || !_data.loaded) return;
    DateTime? next = DateTime(_now.year, _now.month, _now.day + 1);
    for (final s in todaySessions) {
      if (s.status == PlanSessionStatus.pending && s.scheduledAt.isAfter(_now) && s.scheduledAt.isBefore(next!)) {
        next = s.scheduledAt;
      }
    }
    final wait = next!.difference(_now);
    _tick = Timer(wait.isNegative ? Duration.zero : wait, tick);
  }

  /// "Đã tập": ghi đúng dự kiến; kết quả là mã các buổi tập vừa ghi (để Hoàn tác), null khi buổi đó đã tập.
  late final Command1<List<int>?, PlanSession> take;

  /// Ghi khác dự kiến (bảng Ghi buổi tập).
  late final Command1<List<int>?, PlanSessionLog> logDifferent;
  late final Command1<void, PlanSession> skip;
  late final Command1<void, PlanSession> clearSkip;

  /// Hôm nay (`YYYY-MM-DD`).
  String get today => dayKey(_now);

  DateTime get now => _now;

  /// Đọc lại giờ máy; sang ngày mới thì nghe ngày mới.
  void tick() {
    final before = today;
    _now = clock.now();
    if (today != before) {
      _data.cancel();
      _data = _repo.watch(today, _onUpdate);
    }
    _armTick();
    notifyListeners();
  }

  bool get loaded => _data.loaded && _settings.loaded;
  bool get failed => _data.error != null;

  Future<void> retry() async {
    try {
      await _data.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    if (!_disposed) notifyListeners();
  }

  WorkoutPlanData get _d => _data.value;

  /// Buổi của hôm nay, theo giờ.
  List<PlanSession> get todaySessions => planSessionsOn(today, plans: _d.plans, skips: _d.skips, logged: _d.logged);

  /// Buổi chưa đánh dấu của 7 ngày trước, mới nhất trước.
  List<PlanSession> get unmarked =>
      unmarkedPlanSessions(today, plans: _d.plans, skips: _d.skips, logged: _d.logged, days: workoutPlanBackfillDays);

  /// Các lịch còn hiện (chưa hết hạn).
  List<WorkoutPlan> get plans => listedPlans(_d.plans, today);

  /// Tổng theo lịch của tuần này.
  ({ActivitySummary summary, int unknown}) get week => plannedWeek(pack, today, plans: _d.plans, custom: _d.custom);

  /// Có lịch bật nhắc mà Nhắc giờ của app đang tắt.
  bool get remindersOff => _settings.value.notificationConsent == null && plans.any((p) => p.remind);

  String activityName(String code) => planActivityName(pack, _d.custom, code);

  Future<Result<List<int>?>> _take(PlanSession s) =>
      _repo.logSession(s.ref, items: s.plan.items, startAt: planLogTime(s, clock.now()));

  Future<Result<List<int>?>> _logDifferent(PlanSessionLog log) =>
      _repo.logSession(log.session.ref, items: log.items, startAt: log.at);

  /// Hoàn tác "Đã tập" hay "Ghi khác dự kiến": xóa các buổi tập vừa ghi.
  Future<Result<void>> undoTake(List<int> workoutIds) => _repo.undoLog(workoutIds);

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    _settings.cancel();
    _data.cancel();
    take.dispose();
    logDifferent.dispose();
    skip.dispose();
    clearSkip.dispose();
    super.dispose();
  }
}
