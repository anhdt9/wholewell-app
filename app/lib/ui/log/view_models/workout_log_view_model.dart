/// ViewModel của màn Thêm buổi tập và Sửa buổi tập (PR 6.8a, đặc tả audit-ux-2026-12-04, mục 16): hoạt động trong gói
/// dữ liệu (kèm nhóm ghi gần đây) và hoạt động tự thêm (đặc tả custom-activity), calo ước tính, giờ bắt đầu; ghi, sửa,
/// xóa buổi tập; thêm, sửa, xóa hoạt động tự thêm. Lịch tập (đặc tả planner, đợt 4): giờ chưa tới của hôm nay thì đặt
/// lịch một lần; có buổi theo lịch cùng hoạt động thì chọn "Thay cho buổi theo lịch" hay "Ghi thêm"; buổi ghi từ lịch có
/// chú thích khi sửa. `pickOnly`: chỉ chọn một hoạt động (màn Chọn hoạt động của lịch tập).
///
/// Ghi qua `JournalDayRepository`, hoạt động tự thêm qua `ActivityRepository`, ngày đang xem từ `ViewedDayRepository`,
/// hồ sơ và ẩn calo từ cache cài đặt.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/activity_repository.dart';
import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';
import '../../../data/repositories/workout_plan_repository.dart';
import '../../../domain/activity_choice.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/fold_text.dart';
import '../../../domain/workout_plans.dart';

/// Lưu một buổi tập: `entry` và buổi theo lịch mà nó thay cho (`replace`, null khi "Ghi thêm" hay không có).
typedef WorkoutSave = ({WorkoutEntry entry, PlanSession? replace});

class WorkoutLogViewModel extends ChangeNotifier {
  WorkoutLogViewModel({
    required JournalDayRepository journalDay,
    required ActivityRepository activities,
    required ViewedDayRepository viewedDay,
    required SettingsRepository settings,
    required this.pack,
    WorkoutPlanRepository? plans,
    this.editing,
    this.pickOnly = false,
  }) : _journalDay = journalDay,
       _activities = activities,
       _viewedDay = viewedDay,
       _planRepo = plans {
    _settings = settings.watch(notifyListeners);
    final day = viewedDay.day;
    final now = clock.now();
    _at = editing?.startAt ?? DateTime(day.year, day.month, day.day, now.hour, now.minute);
    _customHandle = activities.watchCustom(_onCustom);
    _recentHandle = journalDay.watchRecentActivities(_takeRecent);
    _takeRecent();
    if (!pickOnly) _plans = plans?.watch(editing?.day ?? dayKey(day), notifyListeners);
    save = Command1(_save);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.workout, id: editing!.id)));
    saveActivity = Command1(_saveActivity);
    deleteActivity = Command1(_activities.delete);
    quickLog = Command1(_quickLog);
  }

  final JournalDayRepository _journalDay;
  final ActivityRepository _activities;
  final ViewedDayRepository _viewedDay;
  final WorkoutPlanRepository? _planRepo;
  CacheHandle<WorkoutPlanData>? _plans;
  final ReferencePack pack;

  /// Chỉ chọn một hoạt động rồi trả mã (màn Chọn hoạt động của lịch tập): không thời lượng, giờ, calo.
  final bool pickOnly;

  /// Nhắc giờ cho lịch một lần (giờ chưa tới).
  bool remindOneOff = true;

  /// Buổi tập đang sửa; null khi thêm mới.
  final WorkoutRecord? editing;

  /// Tên hoạt động của buổi tập đang sửa (chưa có trong gói thì mã).
  String get editingName {
    final e = editing;
    if (e == null) return '';
    return activity(e.workout.activityCode)?.name ?? e.customName ?? e.workout.activityCode;
  }

  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<List<CustomActivity>> _customHandle;
  CacheHandle<List<String>>? _recentHandle;
  List<String>? _recentCodes;
  late DateTime _at;

  /// Thêm hoặc sửa buổi tập; giờ chưa tới của hôm nay thì đặt lịch một lần. `replace`: buổi theo lịch
  /// mà buổi này thay cho.
  late final Command1<void, WorkoutSave> save;

  /// Xóa buổi tập đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  /// Thêm (mã null) hay sửa hoạt động tự thêm; kết quả là mã hoạt động.
  late final Command1<int, (int?, CustomActivityInput)> saveActivity;

  /// Xóa hoạt động tự thêm (ẩn ngay; kết quả là mục để Hoàn tác).
  late final Command1<Undoable, int> deleteActivity;

  /// Ghi nhanh một hoạt động ở nhóm "Gần đây" với số phút lần trước (đặc tả workout-quick-log); kết quả là mã buổi tập
  /// vừa ghi.
  late final Command1<int, ActivityChoice> quickLog;

  /// Số phút lần ghi gần nhất của từng hoạt động ở nhóm "Gần đây", đọc một lần sau khi chụp danh sách.
  final Map<String, double> _recentMinutes = {};
  ActivityChoice? _quickActivity;

  /// Hoạt động đang ghi nhanh (vòng quay trên nút của dòng đó).
  String? get quickLoggingCode => quickLog.running ? _quickActivity?.code : null;

  bool get isEditing => editing != null;
  bool get hideCalories => _settings.value.hideCalories ?? false;
  DateTime get viewedDay => _viewedDay.day;
  bool get viewingToday => dayKey(_viewedDay.day) == dayKey(clock.now());

  /// Giờ bắt đầu: buổi mới mặc định giờ hiện tại trên ngày đang xem, buổi đang sửa là giờ đã ghi.
  DateTime get at => _at;

  /// Đổi giờ trong ngày, không đổi ngày. Chọn lại đúng giờ cũ thì giữ nguyên (không coi là đã sửa).
  void setTime(int hour, int minute) {
    final kept = editing?.startAt;
    _at = kept != null && kept.hour == hour && kept.minute == minute
        ? kept
        : DateTime(_at.year, _at.month, _at.day, hour, minute);
    notifyListeners();
  }

  /// Giờ đang chọn chưa tới: không lưu được (trừ khi thành lịch một lần, [plansOneOff]). Giữ nguyên giờ cũ thì không
  /// tính.
  bool get timeNotYet => isFutureEntryTime(_at, kept: editing?.startAt);

  /// Giờ chưa tới khi thêm buổi cho hôm nay: lưu thành lịch một lần hôm nay, không ghi nhật ký.
  bool get plansOneOff => !isEditing && !pickOnly && _planRepo != null && viewingToday && timeNotYet;

  /// Buổi theo lịch chưa đánh dấu của ngày đang ghi có hoạt động [code], gần giờ chọn nhất; null khi không có hay
  /// đang sửa, đang đặt lịch một lần.
  PlanSession? matchingSession(String? code) {
    final d = _plans?.value;
    if (code == null || d == null || isEditing || plansOneOff) return null;
    final sessions = planSessionsOn(dayKey(_at), plans: d.plans, skips: d.skips, logged: d.logged);
    return matchingPlanSession(sessions, code, _at);
  }

  /// Buổi theo lịch mà buổi đang sửa thuộc về; null khi ghi tay hay không còn đọc được lịch.
  WorkoutPlan? get editingPlan {
    final ref = editing?.plan;
    if (ref == null) return null;
    for (final p in _plans?.value.plans ?? const <WorkoutPlan>[]) {
      if (p.id == ref.planId) return p;
    }
    return null;
  }

  void setRemindOneOff(bool v) {
    remindOneOff = v;
    notifyListeners();
  }

  /// Nhóm "Gần đây" và hoạt động tự thêm đã đọc xong (đọc lỗi thì coi như chưa có).
  bool get recentLoaded => _recentCodes != null && (_customHandle.loaded || _customHandle.error != null);

  /// Hoạt động của thư viện ghi gần đây, mới nhất trước. Hoạt động tự thêm đã nằm ở nhóm [mine] ngay dưới.
  List<ActivityChoice> get recent => [
    for (final code in _recentCodes ?? const <String>[])
      if (pack.activities[code] case final a?) ActivityChoice.library(a),
  ];

  /// Hoạt động tự thêm chưa xóa, theo tên.
  List<ActivityChoice> get mine {
    final list = [
      for (final c in _customHandle.value)
        if (!c.archived) c,
    ]..sort((a, b) => foldVietnamese(a.name).compareTo(foldVietnamese(b.name)));
    return [for (final c in list) ActivityChoice.custom(c)];
  }

  /// Hoạt động tự thêm chưa xóa (để kiểm tên trùng ở biểu mẫu).
  Iterable<CustomActivity> get _liveCustom => _customHandle.value.where((c) => !c.archived);

  /// Hoạt động của thư viện không nằm trong [recent], theo thứ tự của gói.
  List<ActivityChoice> get others {
    final codes = {for (final a in recent) a.code};
    return [
      for (final a in pack.activities.values)
        if (!codes.contains(a.code)) ActivityChoice.library(a),
    ];
  }

  /// Chụp danh sách gần đây một lần khi đọc xong, sau đó giữ nguyên: không chèn hay đổi chỗ dòng đang xem (kể cả lúc
  /// vừa lưu). Đọc lỗi thì coi như chưa có.
  void _takeRecent() {
    final h = _recentHandle;
    if (_recentCodes != null || h == null || (!h.loaded && h.error == null)) return;
    _recentCodes = h.value;
    notifyListeners();
    if (!isEditing && !pickOnly) unawaited(_readRecentMinutes(h.value));
  }

  Future<void> _readRecentMinutes(List<String> codes) async {
    for (final code in codes) {
      final m = await _journalDay.lastWorkoutMinutes(code);
      if (_disposed) return;
      // Ghi nhanh chỉ dùng số phút hợp lệ như ô nhập (số nguyên 1–600); buổi cũ ghi số lẻ thì làm tròn.
      final valid = m == null ? null : validWorkoutMinutes(m.round());
      if (valid != null) _recentMinutes[code] = valid.toDouble();
    }
    if (_recentMinutes.isNotEmpty) notifyListeners();
  }

  /// Ghi nhanh được: thêm mới (không sửa, không phải màn chọn hoạt động), giờ không ở tương lai.
  bool get canQuickLog => !isEditing && !pickOnly && !timeNotYet;

  /// Số phút ghi nhanh của [code] (lần ghi gần nhất); null khi không ghi nhanh được.
  double? quickMinutes(String code) => canQuickLog ? _recentMinutes[code] : null;

  Future<Result<int>> _quickLog(ActivityChoice activity) async {
    final minutes = quickMinutes(activity.code);
    if (minutes == null) return const Result.error(FormatException('quickLog'));
    _quickActivity = activity;
    // Buổi theo lịch chưa đánh dấu cùng hoạt động, lệch không quá 2 giờ: đánh dấu buổi đó như "Thay cho buổi theo lịch".
    // Xa hơn thì ghi thêm, buổi theo lịch vẫn chờ và vẫn nhắc (kiểm toán S24 22/12/2026, mục 9).
    final match = matchingSession(activity.code);
    final plan = match != null && isNearPlanSession(match, _at) ? match : null;
    _quickLoggedPlan = plan;
    return _journalDay.addWorkout(_at, activity.entry(minutes), plan: plan?.ref);
  }

  PlanSession? _quickLoggedPlan;

  /// Buổi theo lịch mà lần ghi nhanh gần nhất đánh dấu; null khi lần đó là ghi thêm.
  PlanSession? get quickLoggedPlan => _quickLoggedPlan;

  /// Buổi [session] lệch giờ đang chọn không quá 2 giờ: Thêm buổi tập chọn sẵn "Thay cho buổi theo lịch".
  bool isNearSession(PlanSession session) => isNearPlanSession(session, _at);

  /// Hoàn tác ghi nhanh: xóa buổi tập [id] vừa ghi.
  UndoAction undoQuickLog(int id) =>
      () => _journalDay.deleteEntry((kind: JournalEntryKind.workout, id: id));

  void _onCustom() => notifyListeners();

  /// Hoạt động có tên chứa [query] (không phân biệt hoa thường, dấu tiếng Việt, khoảng trắng hai đầu): hoạt động tự thêm trước, rồi của thư viện.
  List<ActivityChoice> activities(String query) {
    final q = foldVietnamese(query.trim());
    return [
      for (final c in mine)
        if (foldVietnamese(c.name).contains(q)) c,
      for (final a in pack.activities.values)
        if (foldVietnamese(a.nameVi).contains(q)) ActivityChoice.library(a),
    ];
  }

  /// Hoạt động có mã [code]: của thư viện, hay tự thêm (kể cả đã xóa, để sửa buổi tập cũ).
  ActivityChoice? activity(String? code) {
    if (code == null) return null;
    if (pack.activities[code] case final a?) return ActivityChoice.library(a);
    final id = customActivityIdOf(code);
    if (id == null) return null;
    for (final c in _customHandle.value) {
      if (c.id == id) return ActivityChoice.custom(c);
    }
    return null;
  }

  /// Calo của [minutes] phút [activity]: tự thêm theo số người dùng nhập, của thư viện theo hồ sơ (buổi đang sửa theo
  /// cân nặng lúc ghi, đặc tả workout-weight); null khi chưa tính được.
  double? kcal(ActivityChoice activity, double minutes) =>
      workoutKcalOrNull(pack, _settings.value.profile, activity.entry(minutes, weightKg: editing?.workout.weightKg));

  /// Calo của [activity] lấy từ MET của Compendium mà người dùng ngoài tuổi 19–59 của số liệu đó: 18 tuổi hay từ 60 tuổi
  /// (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 8).
  bool outsideMetAges(ActivityChoice activity) {
    final age = _settings.value.profile?.ageYears;
    return activity.library != null && age != null && (age < _metMinAge || age > _metMaxAge);
  }

  /// "2024 Adult Compendium for ages 19-59" (pacompendium.com/adult-compendium, tra 27/12/2026).
  static const _metMinAge = 19;
  static const _metMaxAge = 59;

  /// Tên [name] trùng tên hoạt động của thư viện hay hoạt động tự thêm khác (trừ [exceptId]).
  bool nameTaken(String name, {int? exceptId}) =>
      activityNameTaken(name, pack: pack, custom: _liveCustom, exceptId: exceptId);

  Future<Result<int>> _saveActivity((int?, CustomActivityInput) args) async {
    final (id, input) = args;
    if (id == null) return _activities.add(input);
    return switch (await _activities.update(id, input)) {
      Ok() => Result.ok(id),
      Err(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _save(WorkoutSave input) async {
    final entry = input.entry;
    if (plansOneOff) {
      final minutes = entry.minutes.round();
      if (minutes < 1 || minutes > maxWorkoutPlanMinutes) return const Result.error(FormatException('minutes'));
      final today = dayKey(_at);
      return switch (await _planRepo!.add(
        WorkoutPlanInput(
          timeOfDay: _at.hour * 60 + _at.minute,
          validFrom: today,
          validTo: shiftDay(today, 1),
          remind: remindOneOff,
          items: [WorkoutPlanItem(entry.activityCode, minutes)],
        ),
      )) {
        Ok() => const Result.ok(null),
        Err(:final error) => Result.error(error),
      };
    }
    if (timeNotYet) return const Result.error(FormatException('timeNotYet'));
    final e = editing;
    if (e != null) return _journalDay.updateWorkout(e.id, _at, entry);
    return _journalDay.addWorkout(_at, entry, plan: input.replace?.ref);
  }

  /// Số phút của lần ghi gần nhất của [code], để điền sẵn ô phút khi thêm buổi tập (đặc tả ux-thao-tac-2026-12-18,
  /// mục 5); null khi chưa ghi lần nào.
  Future<double?> lastMinutesOf(String code) => _journalDay.lastWorkoutMinutes(code);

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    quickLog.dispose();
    _settings.cancel();
    _recentHandle?.cancel();
    _customHandle.cancel();
    _plans?.cancel();
    save.dispose();
    delete.dispose();
    saveActivity.dispose();
    deleteActivity.dispose();
    super.dispose();
  }
}
