/// ViewModel của tab Hôm nay và nút đổi ngày của màn chính (PR 6.8d).
///
/// Nghe nhật ký và lịch của ngày đang xem, danh mục bổ sung, cài đặt, trạng thái Drive. Báo cáo ngày tính lại khi
/// cache đổi. Nước có kênh báo riêng (`waterChanges`, PR 7): ghi nước chỉ dựng lại thẻ Nước, không tính lại báo cáo.
/// Phần theo lịch (cờ vượt giới hạn theo lịch, câu nhắc lịch, lần uống kế tiếp, "Bạn có biết") chỉ có khi đang xem
/// hôm nay.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/food_repository.dart';
import '../../../domain/activity_weeks.dart';
import '../../../domain/backup_status.dart';
import '../../../domain/models/food_data_coverage.dart';
import '../../../domain/models/pending_delete_outcome.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_dose_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../data/repositories/water_schedule_repository.dart';
import '../../../data/repositories/workout_plan_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../domain/added_sugar.dart' show addedSugarId;
import '../../../domain/home_recipe_food.dart' show isLibraryBasedFoodRef;
import '../../../domain/nutrient_groups.dart';
import '../../../domain/schedule_phase.dart';
import '../../../domain/use_cases/daily_report_use_case.dart';
import '../../../domain/ul_seen.dart';
import '../../../domain/use_cases/late_reminder_use_case.dart';
import '../../../domain/use_cases/nutrient_history_use_case.dart' show foodDaysOf;
import '../../../domain/use_cases/schedule_safety_use_case.dart';
import '../../../domain/water_quick_add.dart';
import '../../../domain/water_schedule.dart';
import '../../../domain/workout_plans.dart';
import '../../schedule/view_models/scheduled_dose_actions.dart';
import '../../core/midnight_timer.dart';

export '../../../domain/activity_weeks.dart' show ActivityWeekView;
export '../../../domain/schedule_phase.dart';
export '../../../domain/use_cases/daily_report_use_case.dart' show UlOtherKind, UlSourceSplit;
export '../../schedule/view_models/scheduled_dose_actions.dart';
export '../../../domain/water_quick_add.dart' show WaterQuickAdd, validWaterMl, waterQuickMl;
export '../../../domain/nutrient_groups.dart'
    show
        FoodNutrientSource,
        defaultNutrientGroups,
        MultiNutrientGroupView,
        NutrientEntry,
        NutrientGroupsView,
        NutrientListFilter,
        FreeNameLine,
        LimitOnlyLine,
        NoTargetLine,
        noTargetGroupId,
        NutrientSource,
        SingleNutrientGroupView,
        SupplementNutrientSource;
export '../../../domain/form_highlight.dart' show FormLine, FormName;
export '../../../domain/number_format.dart' show fmtGrouped;
export '../../../domain/workout_plans.dart' show PlanSession, PlanSessionLog, planLogTime;

class TodayViewModel extends ChangeNotifier {
  TodayViewModel({
    required ViewedDayRepository viewedDay,
    required JournalDayRepository journalDay,
    required SettingsRepository settings,
    required ScheduleRepository schedules,
    required SupplementRepository supplements,
    required SupplementDoseRepository doses,
    required BackupRepository backup,
    required NotificationService notifications,
    required this.pack,
    FoodDataCoverage foodDataCoverage = FoodDataCoverage.none,
    WaterScheduleRepository? waterSchedule,
    WorkoutPlanRepository? workoutPlans,
    FoodRepository? food,
  }) : _viewedDay = viewedDay,
       _food = food,
       _waterScheduleRepo = waterSchedule,
       _planRepo = workoutPlans,
       _coverage = foodDataCoverage,
       _journalDay = journalDay,
       _scheduleRepo = schedules,
       _settingsRepo = settings,
       _backup = backup,
       _reports = DailyReportUseCase(pack),
       _safety = ScheduleSafetyUseCase(pack),
       _lateReminder = LateReminderUseCase(notifications: notifications, settings: settings),
       actions = ScheduledDoseActions(doses: doses, journalDay: journalDay) {
    _settings = settings.watch(_onSettings);
    _catalog = supplements.watchCatalog(notifyListeners);
    _backup.addListener(notifyListeners);
    _viewedDay.addListener(_onDayChanged);
    _watchDay();
    _syncActivity();
    unawaited(_loadJournalDays());
    // Qua 0 giờ: ngày đang xem giữ nguyên (chỉ quay lại app mới về hôm nay) nhưng nhãn ngày, các thẻ chỉ dành cho hôm
    // nay và lịch tập theo ngày mới.
    _midnight = MidnightTimer(() {
      _watchPlans();
      notifyListeners();
    });
    resolvePendingDriveDelete = Command1(
      (interactive) => _backup.resolvePendingDriveDelete(interactiveSignIn: interactive),
    );
    confirmPendingDriveDelete = Command1((confirm) => _backup.confirmPendingDriveDelete(confirm: confirm));
    takePlan = Command1((s) => _planRepo!.logSession(s.ref, items: s.plan.items, startAt: planLogTime(s, clock.now())));
    logPlanDifferent = Command1((l) => _planRepo!.logSession(l.session.ref, items: l.items, startAt: l.at));
    skipPlan = Command1((s) => _planRepo!.skip(s.ref));
  }

  final ReferencePack pack;
  final FoodDataCoverage _coverage;

  /// Dòng vi chất hiện "Chưa có số liệu từ món ăn" thay cho "0 / … · 0%": thư viện món hầu như không có số liệu chất
  /// này và tổng trong ngày bằng 0 (đặc tả later-batch-1, mục 4). Lọc "Dưới mức khuyến nghị" bỏ qua dòng này.
  bool showsNoFoodData(NutrientStatus status) => status.totalAmount <= 0 && _coverage.lacksFoodData(status.nutrientId);

  final ViewedDayRepository _viewedDay;
  final JournalDayRepository _journalDay;
  final ScheduleRepository _scheduleRepo;
  final SettingsRepository _settingsRepo;
  final BackupRepository _backup;
  final DailyReportUseCase _reports;
  final ScheduleSafetyUseCase _safety;
  final LateReminderUseCase _lateReminder;

  /// Ghi lần uống theo lịch từ thẻ lần uống kế tiếp, và hoàn tác.
  final ScheduledDoseActions actions;

  /// Thẻ chờ xóa Drive: `true` đăng nhập lại để xóa, `false` bỏ cờ. Kết quả `true` khi xong.
  late final Command1<PendingDeleteOutcome, bool> resolvePendingDriveDelete;

  /// Trả lời hộp xác nhận xóa bản trên Drive (sau `needsConfirm`).
  late final Command1<PendingDeleteOutcome, bool> confirmPendingDriveDelete;

  late final MidnightTimer _midnight;
  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<SupplementCatalog> _catalog;
  CacheHandle<DayJournalData>? _journal;
  CacheHandle<List<WaterRecord>>? _water;
  CacheHandle<ScheduleDay>? _schedules;
  final _waterChanges = _Notifier();
  (bool, bool) _waterStatus = (false, false);

  /// Thời gian biểu uống nước của hôm nay thật (thẻ Nước chỉ hỏi ở hôm nay; đặc tả water-schedule).
  final WaterScheduleRepository? _waterScheduleRepo;
  CacheHandle<WaterScheduleDay>? _waterPlan;
  String? _waterPlanDay;

  /// Lịch tập của hôm nay thật (thẻ "Buổi tập theo lịch"; thiết kế planner, đợt 4).
  final WorkoutPlanRepository? _planRepo;
  CacheHandle<WorkoutPlanData>? _plans;
  String? _plansDay;

  /// "Đã tập" trên thẻ: ghi đúng dự kiến; kết quả là mã các buổi tập để Hoàn tác (null khi đã tập).
  late final Command1<List<int>?, PlanSession> takePlan;

  /// "Ghi khác dự kiến…" trên thẻ.
  late final Command1<List<int>?, PlanSessionLog> logPlanDifferent;
  late final Command1<void, PlanSession> skipPlan;

  /// Thẻ "Buổi tập theo lịch" đang bật (Tôi → Hiển thị); không có khóa là bật.
  bool get showPlanCard => _s.uiState[UiStateKeys.todayPlanCard] != '0';

  /// Nghe lịch tập của hôm nay thật; đã sang ngày mới thì nghe ngày mới.
  void _watchPlans() {
    final repo = _planRepo;
    final today = dayKey(clock.now());
    if (repo == null || _plansDay == today) return;
    _plans?.cancel();
    _plansDay = today;
    _plans = repo.watch(today, notifyListeners);
  }

  /// Buổi chưa đánh dấu sớm nhất của hôm nay và số buổi chưa đánh dấu khác; null khi không còn buổi nào (không có thẻ).
  ({PlanSession session, int others})? get planCard {
    final h = _plans;
    if (h == null || !h.loaded || h.error != null) return null;
    final d = h.value;
    final pending = [
      for (final s in planSessionsOn(dayKey(clock.now()), plans: d.plans, skips: d.skips, logged: d.logged))
        if (s.status == PlanSessionStatus.pending) s,
    ];
    if (pending.isEmpty) return null;
    return (session: pending.first, others: pending.length - 1);
  }

  /// Tên hoạt động của lịch tập.
  String planActivityLabel(String code) => planActivityName(pack, _plans?.value.custom ?? const [], code);

  /// Hoàn tác "Đã tập" trên thẻ: xóa các buổi tập vừa ghi.
  Future<Result<void>> undoPlan(List<int> workoutIds) =>
      _planRepo?.undoLog(workoutIds) ?? Future.value(const Result.ok(null));

  /// Báo khi nước của ngày đang xem đổi (thẻ Nước nghe riêng).
  Listenable get waterChanges => _waterChanges;

  DailyReport? _report;
  bool _reportFresh = false;

  void _watchDay() {
    _journal?.cancel();
    _water?.cancel();
    _schedules?.cancel();
    final day = _viewedDay.day;
    _journal = _journalDay.watchDay(day, _changed);
    _water = _journalDay.watchWater(day, _onWater);
    _schedules = _scheduleRepo.watchDay(dayKey(day), notifyListeners);
    _watchWaterPlan();
    _watchPlans();
    _reportFresh = false;
    _waterStatus = _waterStatusNow();
    unawaited(_countFolicAcidUnseparated());
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Món chưa tách phần axit folic thêm vào (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 3)

  final FoodRepository? _food;
  Set<String> _folateRefs = const {};
  int? _folicAcidUnseparated = 0;

  /// Số món trong ngày mà thư viện không tách phần axit folic thêm vào, nên chưa tính được vào giới hạn; mỗi món đếm một
  /// lần. null khi chưa đọc được thư viện món mà trong ngày có món của thư viện.
  int? get folicAcidUnseparatedFoods => _folicAcidUnseparated;

  /// Đếm lại khi các món trong ngày đổi. Lần đếm cũ về sau khi món đã đổi thì bỏ.
  Future<void> _countFolicAcidUnseparated() async {
    final refs = {
      for (final f in _data.foods)
        if (f.foodRef case final ref? when isLibraryBasedFoodRef(ref)) ref,
    };
    if (setEquals(refs, _folateRefs)) return;
    _folateRefs = refs;
    _folicAcidUnseparated = refs.isEmpty ? 0 : null;
    if (refs.isEmpty) return;
    final result = await _food?.countFolicAcidUnseparated(refs);
    if (_disposed || !identical(refs, _folateRefs)) return;
    if (result case Ok(:final value)) {
      _folicAcidUnseparated = value;
      notifyListeners();
    }
  }

  void _onDayChanged() {
    _watchDay();
    _syncActivity();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Thẻ Vận động tuần này (đặc tả activity-weekly)

  CacheHandle<List<WorkoutRecord>>? _activity;
  DateTime? _activityMonday;
  ActivityWeekView? _activityWeek;

  /// Thẻ Vận động tuần này đang bật (Tôi → Hiển thị); không có khóa là tắt.
  bool get showActivityCard => _s.uiState[UiStateKeys.todayActivityCard] == '1';

  /// Nghe buổi tập của tuần chứa ngày đang xem khi thẻ bật; tắt thì thôi nghe, không đọc buổi tập cho thẻ.
  void _syncActivity() {
    if (!showActivityCard) {
      _activity?.cancel();
      _activity = null;
      _activityMonday = null;
      _activityWeek = null;
      return;
    }
    final monday = mondayOf(_viewedDay.day);
    if (_activity != null && _activityMonday == monday) return;
    _activity?.cancel();
    _activityMonday = monday;
    _activityWeek = null;
    _activity = _journalDay.watchActivityWeeks(monday, 1, () {
      _activityWeek = null;
      notifyListeners();
    });
  }

  /// Thẻ bật nhưng lần đọc đầu chưa xong: thẻ chỉ có tiêu đề.
  bool get activityLoading => _activity != null && !_activity!.loaded;

  /// Tuần chứa ngày đang xem; null khi thẻ tắt, chưa đọc xong hay đọc lỗi (thẻ ẩn).
  ActivityWeekView? get activityWeek {
    final h = _activity;
    if (h == null || !h.loaded || h.error != null) return null;
    return _activityWeek ??= activityWeeks(pack, h.value, _activityMonday!, 1).single;
  }

  /// Tuần của thẻ là tuần này (theo giờ máy).
  bool get activityIsThisWeek => _activityMonday == mondayOf(clock.now());

  /// Nghe thời gian biểu uống nước của hôm nay thật; đã sang ngày mới thì nghe ngày mới.
  void _watchWaterPlan() {
    final repo = _waterScheduleRepo;
    final today = dayKey(clock.now());
    if (repo == null || _waterPlanDay == today) return;
    _waterPlan?.cancel();
    _waterPlanDay = today;
    _waterPlan = repo.watchDay(today, _waterChanges.notify);
  }

  /// Thẻ Nước tới mốc đổi pha (đúng giờ, 2 giờ sau, nửa đêm): đọc lại ngày và dựng lại thẻ.
  void tickWater() {
    _watchWaterPlan();
    _watchPlans();
    _waterChanges.notify();
  }

  /// Thời gian biểu uống nước cho thẻ Nước lúc [now] (đặc tả water-schedule): giờ chưa uống kế tiếp, số giờ đã uống
  /// trên số giờ của hôm nay, giờ đang tới cần hỏi. null khi chưa tạo, đang tắt hay hôm nay không có giờ nào.
  WaterCardPlan? waterPlan(DateTime now) {
    final handle = _waterPlan;
    final schedule = handle?.value.schedule;
    if (handle == null || schedule == null || !schedule.enabled) return null;
    final states = waterSlotStates(schedule, handle.value.occurrences, dayKey(now), now);
    if (states.isEmpty) return null;
    return (
      next: waterSlotNext(states)?.slot.timeOfDay,
      taken: states.where((s) => s.phase == ScheduleWindowPhase.taken).length,
      total: states.length,
      due: waterSlotDue(states)?.slot,
    );
  }

  /// Mốc gần nhất mà thẻ Nước đổi (giờ của hôm nay, 2 giờ sau, nửa đêm).
  DateTime nextWaterPhaseChange(DateTime now) => nextSchedulePhaseChange([
    for (final s in _waterPlan?.value.schedule?.slotsOn(dayKey(now)) ?? const <WaterSlot>[]) s.timeOfDay,
  ], now);

  /// Nước đổi: chỉ báo thẻ Nước; báo cả màn khi trạng thái màn phụ thuộc đổi (đọc xong, đọc lỗi).
  void _onWater() {
    _waterChanges.notify();
    final status = _waterStatusNow();
    if (status != _waterStatus) {
      _waterStatus = status;
      notifyListeners();
    }
  }

  /// (đã đọc xong, đọc lỗi): [loaded] và [readFailed] dựa vào hai giá trị này. Có hay hết nước chỉ thẻ Nước cần biết
  /// (màn không còn thẻ "Chưa có mục nào hôm nay", chủ dự án bỏ 09/12/2026). Nước có thể đọc xong sau cùng khi đổi
  /// ngày, nên "đọc xong" cũng phải báo cả màn (rà soát UX 04/12/2026).
  (bool, bool) _waterStatusNow() => (_water?.loaded ?? false, _water?.error != null);

  void _changed() {
    _reportFresh = false;
    unawaited(_loadJournalDays());
    unawaited(_countFolicAcidUnseparated());
    notifyListeners();
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Nhắc sao lưu (đặc tả audit-decisions-2026-12, T1)

  int _journalDays = 0;
  bool _disposed = false;

  /// Đếm ngày có nhật ký tới khi đủ mốc nhắc (đủ rồi thì thôi đọc).
  Future<void> _loadJournalDays() async {
    if (_journalDays >= backupRemindMinDays) return;
    final int n;
    try {
      n = await _journalDay.entryDayCount(atMost: backupRemindMinDays);
    } on Object catch (e, st) {
      // Chạy `unawaited`: không bắt thì thành lỗi không ai xử lý. Đọc hỏng thì giữ số cũ, lần đổi sau đọc lại.
      ErrorReporter.report(e, st, source: 'today.journalDays');
      return;
    }
    if (_disposed || n == _journalDays) return;
    _journalDays = n;
    notifyListeners();
  }

  /// Lần sao lưu gần nhất (tệp hay Drive) và có cần nhắc.
  BackupStatus get backupStatus => backupStatusFromUiState(_s.uiState, journalDays: _journalDays, now: clock.now());

  /// Thẻ nhắc sao lưu ở cuối Hôm nay: chỉ khi xem hôm nay.
  bool get showBackupReminder => viewingToday && _settings.loaded && backupStatus.shouldRemind;

  /// "Để sau": ẩn thẻ 14 ngày.
  Future<void> snoozeBackupReminder() => _settingsRepo.snoozeBackupReminder(clock.now().add(backupRemindAfter));

  // ---------------------------------------------------------------------------------------------------------------
  // Nhắc giờ có thể trễ (đặc tả exact-reminder-notice)

  /// Chưa đọc xong quyền thì coi là không trễ, để không nháy thẻ.
  bool _deviceMayDelay = false;

  /// Thẻ "Nhắc giờ có thể trễ": đủ điều kiện (chỉ khi xem hôm nay, vì [todaySchedules] rỗng ở ngày khác) và chưa bấm
  /// "Để sau".
  bool get showLateReminderNotice =>
      _settings.loaded &&
      !_s.uiState.containsKey(UiStateKeys.lateReminderNoticeHidden) &&
      LateReminderUseCase.mayBeLate(
        enabled: _s.notificationConsent != null,
        hasScheduleToday: todaySchedules.isNotEmpty,
        deviceMayDelay: _deviceMayDelay,
      );

  /// Đọc lại quyền của máy (mở màn, quay lại app).
  Future<void> refreshReminderAccess() async {
    final mayDelay = await _lateReminder.readDeviceMayDelay();
    if (_disposed || mayDelay == _deviceMayDelay) return;
    _deviceMayDelay = mayDelay;
    notifyListeners();
  }

  /// "Cho phép nhắc đúng giờ": mở cài đặt của máy; quay lại app thì màn đọc lại quyền.
  Future<void> openExactAlarmSettings() => _lateReminder.openExactAlarmSettings();

  /// "Để sau": ẩn hẳn thẻ. false khi không ghi được.
  Future<bool> hideLateReminderNotice() async =>
      await _settingsRepo.setLateReminderNoticeHidden(hidden: true) is Ok<void>;

  /// Cài đặt đổi: báo cáo chỉ tính lại khi hồ sơ đổi; trạng thái giao diện, lịch hay danh mục bổ sung đổi thì không
  /// (vd. mở Chi tiết chất ghi "đã xem cờ vượt") (rà soát 03/12, H4).
  void _onSettings() {
    if (_profileKey(_s.profile) != _reportProfileKey) _reportFresh = false;
    _syncActivity();
    notifyListeners();
  }

  Object? _reportProfileKey;

  static Object? _profileKey(Profile? p) => p == null
      ? null
      : (
          p.ageYears,
          p.sex,
          p.heightCm,
          p.weightKg,
          p.stage,
          p.gestationWeek,
          p.prePregnancyBmi,
          p.monthsPostpartum,
          p.activityLevel,
        );

  /// Lần đọc nhật ký, cài đặt hoặc lịch gần nhất lỗi (số cũ giữ nguyên trên màn).
  bool get readFailed =>
      _journal?.error != null || _water?.error != null || _settings.error != null || _schedules?.error != null;

  /// Lần đọc đầu của thứ màn cần để dựng ([loaded]) lỗi: màn hiện lỗi kèm "Thử lại" thay vì để trống.
  bool get loadFailed => anyFirstLoadFailed([_journal, _water, _settings]);

  /// Đọc lại nhật ký, cài đặt và lịch sau lỗi đọc ("Thử lại").
  Future<void> retryRead() async {
    for (final h in <CacheHandle<Object?>?>[_journal, _water, _settings, _schedules]) {
      try {
        await h?.refresh();
      } on Exception {
        // Lỗi giữ trong [readFailed].
      }
    }
  }

  DayJournalData get _data => _journal?.value ?? DayJournalData.empty;

  /// Buổi tập của ngày đang xem là hoạt động tự thêm để trống calo: không cộng vào tiêu hao (đặc tả custom-activity).
  int get workoutsMissingKcal =>
      _data.workouts.where((w) => w.workout.custom != null && w.workout.custom!.kcalPerHour == null).length;

  /// Ngày đang xem có buổi tập đã có số calo.
  bool get hasWorkoutWithKcal => _data.workouts.length > workoutsMissingKcal;
  SettingsData get _s => _settings.value;
  List<Schedule> get _daySchedules => _schedules?.value.schedules ?? const [];

  // ---------------------------------------------------------------------------------------------------------------
  // Ngày đang xem

  DateTime get day => _viewedDay.day;
  bool get viewingToday => dayKey(_viewedDay.day) == dayKey(clock.now());

  /// Ngày đang xem là hôm qua (nhãn "Hôm qua" của nút chọn chế độ ở mục vi chất).
  bool get viewingYesterday {
    final now = clock.now();
    return dayKey(_viewedDay.day) == dayKey(DateTime(now.year, now.month, now.day - 1));
  }

  /// Đổi ngày đang xem (không quá hôm nay).
  void setDay(DateTime d) => _viewedDay.setDay(d);

  void resetToToday() => _viewedDay.setDay(clock.now());

  // ---------------------------------------------------------------------------------------------------------------
  // Báo cáo và cài đặt

  /// Đã đọc xong cài đặt, nhật ký và nước của ngày đang xem. Màn chờ cờ này để không hiện ngày trống trước khi có số
  /// (rà soát 03/12, L4).
  bool get loaded => _settings.loaded && (_journal?.loaded ?? false) && (_water?.loaded ?? false);

  /// Báo cáo của ngày đang xem; null khi chưa có hồ sơ.
  DailyReport? get report {
    if (!_reportFresh) {
      _reportFresh = true;
      final p = _s.profile;
      _reportProfileKey = _profileKey(p);
      _report = p == null ? null : _reports.daily(p, _data);
    }
    return _report;
  }

  bool get caution => _s.caution;

  /// Mức tham chiếu tổng nước (L/ngày, gồm cả nước trong thức ăn) theo nhóm của hồ sơ; null khi chưa có hồ sơ
  /// hoặc nhóm không có số. Chỉ để tham khảo, không so với nước đã uống (đặc tả water-reference).
  double? get waterReferenceLiters {
    final p = _s.profile;
    if (p == null) return null;
    return pack.nutrients['water']?.target[driGroupFor(pack, p)];
  }

  bool get hideCalories => _s.hideCalories ?? false;

  /// Thẻ Nước uống, thẻ Năng lượng có hiện ở Hôm nay không (Tôi → Hiển thị; đặc tả today-compact, phần 4). Mặc định
  /// hiện; tắt thì ẩn ở mọi ngày. Khung cảnh báo, dòng thận trọng không tắt được.
  bool get showWaterCard => _s.uiState[UiStateKeys.todayWaterCard] != '0';

  /// Nút tròn của màn chính ở bên trái (Tôi → Hiển thị); mặc định bên phải.
  bool get fabLeft => _s.uiState[UiStateKeys.fabSide] == 'left';
  bool get showEnergyCard => _s.uiState[UiStateKeys.todayEnergyCard] != '0';

  /// Bảng đạm, béo, carb của thẻ Năng lượng đang mở khi cả ba nhóm trong khoảng (đặc tả today-compact, phần 3). Chỉ
  /// nhớ trong lần mở app: đổi ngày, ghi thêm, sang tab khác vẫn giữ; không lưu CSDL.
  bool get macroTableExpanded => _macroTableExpanded;
  bool _macroTableExpanded = false;

  void toggleMacroTable() {
    _macroTableExpanded = !_macroTableExpanded;
    notifyListeners();
  }

  /// Tuổi mới sau khi app tự tăng tuổi (hiện dòng nhắc); null khi không nhắc.
  int? get ageBumpedNotice => _s.ageBumpedNotice;

  bool get pendingDriveDelete => _backup.pendingDriveDelete;
  bool get pendingDriveDeleteNeedsReauth => _backup.pendingDriveDeleteNeedsReauth;
  bool get pendingDriveDeleteWrongAccount => _backup.pendingDriveDeleteWrongAccount;

  // ---------------------------------------------------------------------------------------------------------------
  // Mục trong ngày

  /// Có món trong ngày. Không tính lần uống bổ sung: thành phần bổ sung không có đạm, béo, carb.
  bool get hasFood => _data.foods.isNotEmpty;
  List<WaterRecord> get _waters => _water?.value ?? const [];
  bool get hasWater => _waters.isNotEmpty;
  double get waterTotalMl => _waters.fold<double>(0, (s, w) => s + w.ml);

  /// Lần chạm ghi nước nhanh trước đó; lần sau chờ nó xong để đọc thấy lần trước (gộp đúng khi chạm liên tiếp nhanh).
  Future<void> _waterQueue = Future<void>.value();

  /// Ghi nhanh [ml] nước lúc bấm (đặc tả water-quick-add): gộp vào lần ghi mới nhất của hôm nay nếu cách không quá 5
  /// phút. Chỉ ghi cho hôm nay (màn chỉ có nút khi đang xem hôm nay). Các lần chạm chạy lần lượt, không lần nào mất.
  Future<Result<WaterQuickAdd>> quickAddWater([double ml = waterQuickMl]) {
    final run = _waterQueue.then((_) => _journalDay.quickAddWater(ml, clock.now()));
    _waterQueue = run.then((_) {});
    return run;
  }

  /// "Đã uống" trên thẻ Nước: ghi lượng của giờ đang tới lúc bấm (lần nước và dấu); kết quả là lần nước để Hoàn tác,
  /// null khi giờ đó đã đánh dấu. Chạy sau các lần ghi nhanh đang chờ.
  Future<Result<WaterRecord?>> takeWaterSlot(WaterSlot slot) {
    final repo = _waterScheduleRepo;
    if (repo == null) return Future.value(const Result.ok(null));
    final now = clock.now();
    final run = _waterQueue
        .then((_) => repo.logSlot(slot.id, day: dayKey(now), at: now))
        .then<Result<WaterRecord?>>(
          (r) => switch (r) {
            Ok(:final value) => Result.ok(value == null ? null : WaterRecord(value, now, slot.ml, scheduled: true)),
            Err(:final error) => Result.error(error),
          },
        );
    _waterQueue = run.then((_) {});
    return run;
  }

  /// Hoàn tác "Đã uống" của thẻ Nước: xóa lần nước đó, giờ trở lại chưa đánh dấu.
  Future<Result<void>> undoWaterSlot(WaterRecord record) {
    final run = _waterQueue.then((_) => _journalDay.deleteWater(record.id));
    _waterQueue = run.then((_) {});
    return run;
  }

  /// Hoàn tác một lần ghi nhanh: xóa lần mới ghi, hoặc trả lần đã gộp về lượng và giờ cũ. Dùng được cả khi màn đã đổi.
  Future<Result<void>> undoQuickWater(WaterQuickAdd done) {
    final run = _waterQueue.then(
      (_) => switch (done) {
        WaterAdded(:final id) => _journalDay.deleteWater(id),
        WaterMerged(:final id, :final previousMl, :final previousAt) => _journalDay.updateWater(
          id,
          at: previousAt,
          ml: previousMl,
        ),
      },
    );
    _waterQueue = run.then((_) {});
    return run;
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Lịch uống (chỉ khi đang xem hôm nay)

  /// Lịch của ngày đang xem (rỗng khi không phải hôm nay).
  List<Schedule> get todaySchedules => viewingToday ? _daySchedules : const [];

  bool? _pendingIsToday;
  List<Schedule>? _pendingSchedulesSrc;
  List<Occurrence>? _pendingOccurrencesSrc;
  List<Schedule> _pendingSchedules = const [];
  List<Schedule> _pendingAnytime = const [];

  void _syncPending() {
    final isToday = viewingToday;
    final list = isToday ? _daySchedules : const <Schedule>[];
    final occ = isToday ? _schedules?.value.occurrences : null;
    if (_pendingIsToday == isToday && identical(list, _pendingSchedulesSrc) && identical(occ, _pendingOccurrencesSrc)) {
      return;
    }
    _pendingIsToday = isToday;
    _pendingSchedulesSrc = list;
    _pendingOccurrencesSrc = occ;
    if (!isToday || list.isEmpty) {
      _pendingSchedules = const [];
      _pendingAnytime = const [];
      return;
    }
    final marked = {for (final o in occ ?? const <Occurrence>[]) o.scheduleId};
    final timed = <Schedule>[];
    final anytime = <Schedule>[];
    for (final s in list) {
      if (marked.contains(s.id)) continue;
      (s.anytime ? anytime : timed).add(s);
    }
    _pendingSchedules = List<Schedule>.unmodifiable(timed);
    _pendingAnytime = List<Schedule>.unmodifiable(anytime);
  }

  /// Lịch hôm nay có giờ cố định chưa đánh dấu (đã uống hoặc bỏ qua), theo giờ.
  List<Schedule> get pendingSchedules {
    _syncPending();
    return _pendingSchedules;
  }

  /// Lịch không giờ cố định hôm nay chưa đánh dấu (đặc tả planner, đợt 3).
  List<Schedule> get pendingAnytime {
    _syncPending();
    return _pendingAnytime;
  }

  /// Khi chưa tới giờ, thẻ của lần uống lúc [timeOfDay] ngày [day] đang ẩn: đã tắt "Lần uống sắp tới" ở Tôi → Hiển
  /// thị, hoặc đã bấm ✕ cho lần đó. Tới giờ uống thẻ luôn hiện (đặc tả next-dose-card).
  bool hidesUpcomingDose(String day, int timeOfDay) =>
      _s.uiState[UiStateKeys.upcomingDoseCard] == '0' ||
      _s.uiState[UiStateKeys.hiddenDoseSlot] == _doseSlot(day, timeOfDay);

  /// ✕ trên thẻ lần uống. false khi không ghi được.
  Future<bool> hideUpcomingDose(String day, int timeOfDay) async =>
      await _settingsRepo.setHiddenDoseSlot(_doseSlot(day, timeOfDay)) is Ok<void>;

  /// "Hoàn tác" sau khi ẩn. Ghi lỗi thì bỏ qua (thẻ vẫn tự hiện khi tới giờ).
  Future<void> undoHideUpcomingDose() => _settingsRepo.setHiddenDoseSlot(null);

  static String _doseSlot(String day, int timeOfDay) => '$day|$timeOfDay';

  /// Khung giờ của thẻ "Lần uống tới" lúc [now]: các lịch chưa đánh dấu cùng giờ sớm nhất hôm nay và pha của khung đó.
  /// null khi không còn lịch có giờ chưa đánh dấu (đặc tả next-dose-card; đặc tả today-screen-refactor).
  NextDoseSlot? nextDoseSlot(DateTime now) {
    final pending = pendingSchedules;
    if (pending.isEmpty) return null;
    final time = pending.first.timeOfDay;
    final items = [
      for (final s in pending)
        if (s.timeOfDay == time) s,
    ];
    final day = dayKey(this.day);
    return (
      items: items,
      day: day,
      timeOfDay: time,
      phase: classifyNextDosePhase(schedule: items.first, scheduleDay: day, now: now),
    );
  }

  /// Thẻ của [slot] ẩn lúc [now]: chưa tới giờ mà chưa vào 1 giờ trước giờ uống (lúc mời "Uống sớm?"), hoặc đã ẩn
  /// (✕, Tôi → Hiển thị). Tới giờ uống thì thẻ luôn hiện (chủ dự án yêu cầu 07/12/2026).
  bool nextDoseHidden(NextDoseSlot slot, DateTime now) =>
      slot.phase == ScheduleWindowPhase.early &&
      (!offersTakeEarly(schedule: slot.items.first, scheduleDay: slot.day, now: now) ||
          hidesUpcomingDose(slot.day, slot.timeOfDay));

  /// Chạm "Đã uống" hay "Uống sớm?" của [slot] lúc [now] (giờ lúc chạm, không phải lúc dựng thẻ; rà soát 03/12, L1):
  /// true thì ghi ngay cả khung. Trong khung giờ, hoặc trong 1 giờ trước giờ uống ("Uống sớm?", chủ dự án chọn
  /// 08/12/2026). Đã qua ngày hay ra khỏi khung thì false: thẻ chỉ làm mới.
  bool canLogSlot(NextDoseSlot slot, DateTime now) {
    if (dayKey(now) != slot.day) return false;
    final first = slot.items.first;
    return switch (classifyNextDosePhase(schedule: first, scheduleDay: slot.day, now: now)) {
      ScheduleWindowPhase.inWindow => true,
      ScheduleWindowPhase.early => offersTakeEarly(schedule: first, scheduleDay: slot.day, now: now),
      _ => false,
    };
  }

  /// Lần quá giờ của [slot] còn đánh dấu được ngay trên thẻ lúc [now]: cùng ngày, vẫn quá giờ (đặc tả
  /// ux-thao-tac-2026-12-18, mục 7). Lần của ngày trước thì vẫn mở Lần uống hôm nay.
  bool canMarkOverdueSlot(NextDoseSlot slot, DateTime now) =>
      dayKey(now) == slot.day &&
      classifyNextDosePhase(schedule: slot.items.first, scheduleDay: slot.day, now: now) == ScheduleWindowPhase.overdue;

  /// Các lần theo lịch còn chờ ở giờ [timeOfDay] của ngày đang xem, đọc lại lúc cần (nhóm có thể đã đổi trong lúc người
  /// dùng chọn giờ: một lần vừa được ghi từ thông báo; rà soát code và luồng 18/12/2026, mục 7).
  List<Schedule> pendingAt(int timeOfDay) => [
    for (final s in pendingSchedules)
      if (s.timeOfDay == timeOfDay) s,
  ];

  List<ProductSummary>? _productsFor;
  Map<int, Product> _productById = const {};

  /// Tra theo mã; bảng tra dựng lại khi danh sách sản phẩm đổi (rà soát P2-1).
  Product? productOf(int productId) {
    final products = _catalog.value.products;
    if (!identical(products, _productsFor)) {
      _productsFor = products;
      _productById = {for (final p in products) p.product.id: p.product};
    }
    return _productById[productId];
  }

  /// Cờ vượt giới hạn an toàn trong ngày đang xem (tổng của ngày), mỗi chất một cờ, % vượt giảm dần. Cờ trung bình
  /// 7 ngày và cờ theo lịch không hiện ở Hôm nay (đặc tả today-warnings-and-energy, mục 1).
  List<UlFlag> get ulFlags {
    final r = report;
    if (!identical(r, _ulFlagsFor) || _ulFlags == null) {
      _ulFlagsFor = r;
      _ulFlags = List<UlFlag>.unmodifiable(
        <UlFlag>[
          for (final f in r?.ulFlags ?? const <UlFlag>[])
            if (f.kind == UlFlagKind.daily) f,
        ]..sort((a, b) => b.percentOver.compareTo(a.percentOver)),
      );
    }
    return _ulFlags!;
  }

  // Tính một lần cho mỗi báo cáo ngày (getter được đọc nhiều lần trong một khung hình; rà soát P2-1).
  DailyReport? _ulFlagsFor;
  List<UlFlag>? _ulFlags;

  // ---------------------------------------------------------------------------------------------------------------
  // Vi chất theo nhóm, đường và muối (đặc tả nutrient-groups)

  /// Nhóm vi chất hiện ở Hôm nay: bảy nhóm mặc định, rồi mỗi chất có mức khuyến nghị của sản phẩm chưa lưu trữ một
  /// nhóm (đặc tả nutrient-groups-from-products). Tính lại khi kho hoặc báo cáo ngày (mức khuyến nghị theo hồ sơ) đổi.
  List<NutrientGroupDef> get nutrientGroupDefs {
    final ingredients = _catalog.value.ingredients;
    final r = report;
    if (_defs == null || !identical(ingredients, _defsIngredients) || !identical(r, _defsFor)) {
      _defsIngredients = ingredients;
      _defsFor = r;
      _defs = nutrientGroups(
        extra: productNutrientGroups(
          pack,
          productNutrientIds: {
            for (final list in ingredients.values)
              for (final i in list) ?i.nutrientId,
          },
          withTarget: {
            for (final s in r?.nutrients ?? const <NutrientStatus>[])
              if (s.target != null) s.nutrientId,
          },
        ),
      );
    }
    return _defs!;
  }

  Map<int, List<ProductIngredient>>? _defsIngredients;
  DailyReport? _defsFor;
  List<NutrientGroupDef>? _defs;

  DailyReport? _groupsFor;
  NutrientListFilter? _groupsFilter;
  bool? _groupsSevenDays;
  List<ProductSummary>? _groupsProducts;
  Map<int, List<ProductIngredient>>? _groupsIngredients;
  NutrientGroupsView _groupsView = NutrientGroupsView.empty;

  /// Vi chất của ngày đang xem theo nhóm, với bộ lọc [filter]; [sevenDays] thì theo trung bình 7 ngày ([period]), dấu vượt
  /// theo cờ trung bình (đặc tả nutrients-7-day-view). Tính lại khi báo cáo ngày, bộ lọc, chế độ hoặc danh mục bổ sung
  /// (tên sản phẩm, thành phần của kho) đổi.
  NutrientGroupsView nutrientGroupsView(NutrientListFilter filter, {bool sevenDays = false}) {
    final r = report;
    if (r == null) return NutrientGroupsView.empty;
    final catalog = _catalog.value;
    final products = catalog.products;
    final ingredients = catalog.ingredients;
    if (!identical(r, _groupsFor) ||
        filter != _groupsFilter ||
        sevenDays != _groupsSevenDays ||
        !identical(products, _groupsProducts) ||
        !identical(ingredients, _groupsIngredients)) {
      _groupsFor = r;
      _groupsFilter = filter;
      _groupsSevenDays = sevenDays;
      _groupsProducts = products;
      _groupsIngredients = ingredients;
      final data = _data;
      final avg = sevenDays ? period : null;
      _groupsView = buildNutrientGroups(
        pack: pack,
        statuses: avg?.nutrients ?? r.nutrients,
        overLimitIds: {for (final f in avg?.ulFlags ?? ulFlags) f.nutrientId},
        noFoodData: showsNoFoodData,
        groups: nutrientGroupDefs,
        filter: filter,
        foods: data.foods,
        doses: data.doses,
        productName: (id) => productOf(id)?.name,
        productIngredients: [for (final list in ingredients.values) ...list],
        sevenDays: avg != null,
        doses7: data.doses7,
        loggedDays: avg?.loggedDaysCount ?? 1,
      );
    }
    return _groupsView;
  }

  DailyReport? _periodFor;
  PeriodReport? _period;

  /// Trung bình mỗi ngày của các ngày có ghi trong 7 ngày kết thúc ở ngày đang xem (đặc tả nutrients-7-day-view); null
  /// khi chưa có hồ sơ. Tính lười, chỉ khi người dùng chọn "7 ngày", và tính lại cùng lúc với [report] (nhật ký 7 ngày
  /// đã đọc sẵn, đổi chế độ không đọc thêm CSDL).
  PeriodReport? get period {
    final r = report;
    final p = _s.profile;
    if (r == null || p == null) return null;
    if (!identical(r, _periodFor)) {
      _periodFor = r;
      _period = _reports.period7(p, _data);
    }
    return _period;
  }

  /// Số ngày có món ăn trong các ngày có ghi của [period] (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 6).
  int get periodFoodDays => foodDaysOf(_data.window7Days.map((d) => d.items));

  /// Chất vượt giới hạn người dùng đã đọc hôm nay (mở Chi tiết chất, hoặc bảng phản hồi sau khi ghi; đặc tả
  /// alerts-improve-1, mục D). Rỗng khi không xem hôm nay.
  Set<String> get _seenUl =>
      viewingToday ? seenUlIdsFor(_s.uiState[UiStateKeys.seenUlNutrients], dayKey(clock.now())) : const {};

  bool? _unseenIsToday;
  String? _unseenToday;
  List<UlFlag>? _unseenSrcFlags;
  String? _unseenSeenKey;
  List<UlFlag> _unseenUlFlags = const [];

  /// Cờ vượt giới hạn trong ngày mà người dùng chưa đọc.
  List<UlFlag> get unseenUlFlags {
    final isToday = viewingToday;
    final flags = ulFlags;
    final today = isToday ? dayKey(clock.now()) : null;
    final rawSeen = isToday ? _s.uiState[UiStateKeys.seenUlNutrients] : null;
    if (_unseenIsToday == isToday &&
        _unseenToday == today &&
        identical(flags, _unseenSrcFlags) &&
        _unseenSeenKey == rawSeen) {
      return _unseenUlFlags;
    }
    _unseenIsToday = isToday;
    _unseenToday = today;
    _unseenSrcFlags = flags;
    _unseenSeenKey = rawSeen;
    final seen = isToday ? seenUlIdsFor(rawSeen, today!) : const <String>{};
    return _unseenUlFlags = List<UlFlag>.unmodifiable([
      for (final f in flags)
        if (!seen.contains(f.nutrientId)) f,
    ]);
  }

  DailyReport? _latestFor;
  String? _latestSeenKey;
  UlFlag? _latestFlag;

  /// Cờ của chất vừa bị đánh dấu vượt giới hạn gần nhất trong số chất chưa đọc (thẻ vượt giới hạn chỉ hiện chất này;
  /// đặc tả ui-fixes-batch-1, mục 6 và alerts-improve-1, mục D); null khi đã đọc hết. Tính lại khi báo cáo ngày hoặc
  /// danh sách đã đọc đổi.
  UlFlag? get latestUlFlag {
    final r = report;
    final p = _s.profile;
    if (r == null || p == null) return null;
    final seenKey = (_seenUl.toList()..sort()).join(',');
    if (!identical(r, _latestFor) || seenKey != _latestSeenKey) {
      _latestFor = r;
      _latestSeenKey = seenKey;
      final unseen = unseenUlFlags;
      _latestFlag = unseen.isEmpty ? null : _reports.latestUlFlag(p, _data, unseen);
    }
    return _latestFlag;
  }

  /// Ghi đã đọc chất vượt [nutrientId] (mở Chi tiết chất từ thẻ hoặc bảng chuông). Ghi lỗi thì bỏ qua.
  Future<void> markUlSeen(String nutrientId) async {
    if (!viewingToday || _seenUl.contains(nutrientId)) return;
    await _settingsRepo.markUlSeen(clock.now(), [nutrientId]);
  }

  /// Nút "Đánh dấu đã đọc" của bảng chuông (đặc tả alerts-mark-all-read): ghi đã đọc mọi chất vượt chưa đọc và bộ lưu
  /// ý lịch hiện tại, chỉ các mục có lúc bấm. Ghi lỗi thì bỏ qua (huy hiệu còn, bấm lại được).
  Future<void> markAllAlertsRead() async {
    if (!viewingToday) return;
    final ids = [for (final f in unseenUlFlags) f.nutrientId, if (sugarAlertUnseen) addedSugarId];
    final notices = unacknowledgedNotices.isEmpty ? const <ScheduleNotice>[] : scheduleNotices;
    if (ids.isEmpty && notices.isEmpty) return;
    // Một giao dịch: không ghi được nửa chừng, cài đặt chỉ nạp lại một lần (rà soát P2-2).
    await _settingsRepo.markAlertsRead(
      clock.now(),
      ids,
      noticeSignature: notices.isEmpty ? null : ScheduleSafetyUseCase.signature(notices),
    );
  }

  List<ScheduleNotice> get _allNotices {
    final schedules = _daySchedules;
    final ingredients = _catalog.value.ingredients;
    final dayTimes = _s.dayTimes;
    if (_notices == null ||
        !identical(schedules, _noticesSchedules) ||
        !identical(ingredients, _noticesIngredients) ||
        !identical(dayTimes, _noticesDayTimes)) {
      _noticesSchedules = schedules;
      _noticesIngredients = ingredients;
      _noticesDayTimes = dayTimes;
      _notices = _safety.notices(day: dayKey(day), schedules: schedules, ingredients: ingredients, dayTimes: dayTimes);
    }
    return _notices!;
  }

  // Lưu ý lịch tính lại chỉ khi lịch, thành phần hoặc giờ trong ngày đổi (rà soát P2-1).
  List<Schedule>? _noticesSchedules;
  Map<int, List<ProductIngredient>>? _noticesIngredients;
  DayTimesSettings? _noticesDayTimes;
  List<ScheduleNotice>? _notices;

  bool? _filteredNoticesIsToday;
  List<ScheduleNotice>? _filteredNoticesSrc;
  List<ScheduleNotice> _scheduleNotices = const [];
  List<GroupedScheduleNotice>? _groupedNoticesSrcCache;
  List<ScheduleNotice>? _unackNoticesSrc;
  String? _unackDismissedSig;
  List<GroupedScheduleNotice> _unackNotices = const [];

  /// Câu nhắc lịch (mức "notice") khi xem hôm nay.
  List<ScheduleNotice> get scheduleNotices {
    final isToday = viewingToday;
    final all = isToday ? _allNotices : const <ScheduleNotice>[];
    if (_filteredNoticesIsToday == isToday && identical(all, _filteredNoticesSrc)) {
      return _scheduleNotices;
    }
    _filteredNoticesIsToday = isToday;
    _filteredNoticesSrc = all;
    _groupedNoticesSrcCache = null;
    return _scheduleNotices = isToday
        ? List<ScheduleNotice>.unmodifiable([
            for (final n in all)
              if (n.severity == 'notice') n,
          ])
        : const [];
  }

  /// Câu nhắc lịch đã gộp theo quy tắc (mỗi quy tắc một mục, kèm giờ các lịch liên quan).
  List<GroupedScheduleNotice> get groupedScheduleNotices {
    final n = scheduleNotices;
    if (_groupedNoticesSrcCache != null) return _groupedNoticesSrcCache!;
    return _groupedNoticesSrcCache = List<GroupedScheduleNotice>.unmodifiable(ScheduleSafetyUseCase.group(n));
  }

  /// Lưu ý lịch hôm nay chưa bấm "Đã hiểu" (đã gộp); rỗng khi đã hiểu hoặc không có.
  List<GroupedScheduleNotice> get unacknowledgedNotices {
    final n = scheduleNotices;
    final sig = _s.uiState[UiStateKeys.dismissedScheduleNoticeSig];
    if (identical(n, _unackNoticesSrc) && sig == _unackDismissedSig) {
      return _unackNotices;
    }
    _unackNoticesSrc = n;
    _unackDismissedSig = sig;
    if (n.isEmpty || noticesCollapsed(n)) return _unackNotices = const [];
    return _unackNotices = groupedScheduleNotices;
  }

  /// Đã đọc xong cài đặt, nhật ký, lịch và kho: chuông không chớp lúc mở app.
  bool get alertsLoaded => loaded && (_schedules?.loaded ?? false) && _catalog.loaded;

  /// Số trên huy hiệu chuông: chất vượt chưa đọc + lưu ý chưa "Đã hiểu" (đặc tả alerts-improve-1, mục D); 0 thì
  /// chuông không có huy hiệu.
  int get alertsBadgeCount =>
      viewingToday ? unseenUlFlags.length + unacknowledgedNotices.length + (sugarAlertUnseen ? 1 : 0) : 0;

  /// Có bữa quá giới hạn đường bổ sung trong ngày đang xem (thẻ cảnh báo đường, mục trong chuông).
  bool get sugarOverLimit => report?.sugar.mealsOverLimit.isNotEmpty ?? false;

  /// Cảnh báo đường hôm nay chưa đọc (chưa bấm ✕ hay "Đánh dấu đã đọc"); ngày khác luôn false.
  bool get sugarAlertUnseen => viewingToday && sugarOverLimit && !_seenUl.contains(addedSugarId);

  List<UlFlag>? _warningSrcUnseen;
  UlFlag? _warningSrcLatest;
  List<UlFlag> _warningUlFlags = const [];

  /// Chất vượt chưa đọc cho khung "Cảnh báo hôm nay": chất vừa vượt gần nhất trước, rồi theo % vượt.
  List<UlFlag> get warningUlFlags {
    final latest = latestUlFlag;
    final unseen = unseenUlFlags;
    if (identical(unseen, _warningSrcUnseen) && identical(latest, _warningSrcLatest)) {
      return _warningUlFlags;
    }
    _warningSrcUnseen = unseen;
    _warningSrcLatest = latest;
    if (latest == null) return _warningUlFlags = unseen;
    return _warningUlFlags = List<UlFlag>.unmodifiable([
      latest,
      for (final f in unseen)
        if (f.nutrientId != latest.nutrientId) f,
    ]);
  }

  /// Khung cảnh báo có mục chưa đọc (chỉ hôm nay).
  bool get hasTodayWarnings => viewingToday && (warningUlFlags.isNotEmpty || sugarAlertUnseen);

  /// ✕ của khung cảnh báo: ghi đã đọc mọi chất vượt và cảnh báo đường đang có hôm nay (xem lại ở chuông). Lưu ý lịch
  /// không đổi (có "Đã hiểu" riêng). Ghi lỗi thì bỏ qua.
  Future<void> hideTodayWarnings() async {
    if (!viewingToday) return;
    final ids = [for (final f in unseenUlFlags) f.nutrientId, if (sugarAlertUnseen) addedSugarId];
    if (ids.isEmpty) return;
    await _settingsRepo.markUlSeen(clock.now(), ids);
  }

  bool get showAlertsBell =>
      viewingToday && alertsLoaded && (ulFlags.isNotEmpty || scheduleNotices.isNotEmpty || sugarOverLimit);

  /// Bộ câu nhắc lịch hiện tại đã được thu gọn.
  bool noticesCollapsed(List<ScheduleNotice> notices) =>
      ScheduleSafetyUseCase.signature(notices) == _s.uiState[UiStateKeys.dismissedScheduleNoticeSig];

  DayJournalData? _splitFor;
  final _splits = <String, UlSourceSplit?>{};

  /// Lượng tính giới hạn của [flag] theo nguồn trong ngày đang xem; null khi không tách (phạm vi chỉ tính bổ sung).
  UlSourceSplit? ulSourceSplit(UlFlag flag) {
    final data = _data;
    if (!identical(data, _splitFor)) {
      _splitFor = data;
      _splits.clear();
    }
    return _splits.putIfAbsent(flag.nutrientId, () => _reports.ulSourceSplit(data, flag));
  }

  /// Các lần liên quan của lưu ý [notice]: tên sản phẩm (null khi sản phẩm đã xóa) và giờ (đặc tả alerts-improve-1,
  /// mục C).
  List<ScheduleNoticePart> noticeDetail(GroupedScheduleNotice notice) => notice.parts((id) => productOf(id)?.name);

  String? _tipDayKey;
  bool? _tipIsToday;
  DayTimesSettings? _tipDayTimes;
  bool? _tipHasUl;
  bool? _tipHidden;
  List<ScheduleNotice>? _tipNotices;
  List<ProductSummary>? _tipProducts;
  Map<int, List<ProductIngredient>>? _tipIngredients;
  ScheduleRule? _tipRule;

  /// Câu "Bạn có biết" của ngày; null khi không hiện.
  ScheduleRule? tipRule({required bool hasUlWarnings}) {
    final key = dayKey(_viewedDay.day);
    final isToday = viewingToday;
    final dayTimes = _s.dayTimes;
    final hidden = _s.uiState[UiStateKeys.hiddenTipDay] == key;
    final notices = _allNotices;
    final prods = _catalog.value.products;
    final ingredients = _catalog.value.ingredients;
    if (_tipDayKey == key &&
        _tipIsToday == isToday &&
        identical(_tipDayTimes, dayTimes) &&
        _tipHasUl == hasUlWarnings &&
        _tipHidden == hidden &&
        identical(_tipNotices, notices) &&
        identical(_tipProducts, prods) &&
        identical(_tipIngredients, ingredients)) {
      return _tipRule;
    }
    _tipDayKey = key;
    _tipIsToday = isToday;
    _tipDayTimes = dayTimes;
    _tipHasUl = hasUlWarnings;
    _tipHidden = hidden;
    _tipNotices = notices;
    _tipProducts = prods;
    _tipIngredients = ingredients;
    return _tipRule = _safety.tipRule(
      day: _viewedDay.day,
      isViewingToday: isToday,
      dayTimes: dayTimes,
      hasUlWarnings: hasUlWarnings,
      tipHidden: hidden,
      notices: notices,
      products: prods,
      ingredients: ingredients,
    );
  }

  // Trạng thái giao diện: ghi lỗi thì bỏ qua như trước (lần sau vẫn hiện lại).

  Future<void> dismissScheduleNotices(List<ScheduleNotice> notices) =>
      _settingsRepo.dismissScheduleNotices(ScheduleSafetyUseCase.signature(notices));

  Future<void> hideTipForToday() => _settingsRepo.hideTipForDay(dayKey(_viewedDay.day));

  Future<void> dismissAgeBumpedNotice() => _settingsRepo.dismissAgeBumpedNotice();

  @override
  void dispose() {
    _disposed = true;
    _midnight.cancel();
    _settings.cancel();
    _catalog.cancel();
    _journal?.cancel();
    _water?.cancel();
    _schedules?.cancel();
    _waterPlan?.cancel();
    _plans?.cancel();
    _activity?.cancel();
    _waterChanges.dispose();
    _backup.removeListener(notifyListeners);
    _viewedDay.removeListener(_onDayChanged);
    actions.dispose();
    resolvePendingDriveDelete.dispose();
    confirmPendingDriveDelete.dispose();
    takePlan.dispose();
    logPlanDifferent.dispose();
    skipPlan.dispose();
    super.dispose();
  }
}

/// `ChangeNotifier` báo từ ngoài lớp (kênh riêng của thẻ Nước).
class _Notifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// Khung giờ của thẻ "Lần uống tới": các lịch cùng giờ `timeOfDay` ngày `day` và pha lúc tính.
typedef NextDoseSlot = ({List<Schedule> items, String day, int timeOfDay, ScheduleWindowPhase phase});

/// Thời gian biểu uống nước trên thẻ Nước: giờ chưa uống kế tiếp (`next`, phút trong ngày), số giờ đã uống trên số giờ
/// của hôm nay, giờ đang tới cần hỏi "Đã uống" (`due`).
typedef WaterCardPlan = ({int? next, int taken, int total, WaterSlot? due});
