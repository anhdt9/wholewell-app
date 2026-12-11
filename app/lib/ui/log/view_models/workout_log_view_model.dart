/// ViewModel của màn Thêm buổi tập và Sửa buổi tập (PR 6.8a, đặc tả audit-ux-2026-12-04, mục 16): hoạt động trong gói
/// dữ liệu (kèm nhóm ghi gần đây) và hoạt động tự thêm (đặc tả custom-activity), calo ước tính, giờ bắt đầu; ghi, sửa,
/// xóa buổi tập; thêm, sửa, xóa hoạt động tự thêm.
///
/// Ghi qua `JournalDayRepository`, hoạt động tự thêm qua `ActivityRepository`, ngày đang xem từ `ViewedDayRepository`,
/// hồ sơ và ẩn calo từ cache cài đặt.
library;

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
import '../../../domain/activity_choice.dart';
import '../../../domain/entry_time.dart';
import '../../../domain/fold_text.dart';

class WorkoutLogViewModel extends ChangeNotifier {
  WorkoutLogViewModel({
    required JournalDayRepository journalDay,
    required ActivityRepository activities,
    required ViewedDayRepository viewedDay,
    required SettingsRepository settings,
    required this.pack,
    this.editing,
  }) : _journalDay = journalDay,
       _activities = activities,
       _viewedDay = viewedDay {
    _settings = settings.watch(notifyListeners);
    final day = viewedDay.day;
    final now = clock.now();
    _at = editing?.startAt ?? DateTime(day.year, day.month, day.day, now.hour, now.minute);
    _customHandle = activities.watchCustom(_onCustom);
    _recentHandle = journalDay.watchRecentActivities(_takeRecent);
    _takeRecent();
    save = Command1(_save);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.workout, id: editing!.id)));
    saveActivity = Command1(_saveActivity);
    deleteActivity = Command1(_activities.delete);
  }

  final JournalDayRepository _journalDay;
  final ActivityRepository _activities;
  final ViewedDayRepository _viewedDay;
  final ReferencePack pack;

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

  /// Thêm hoặc sửa buổi tập.
  late final Command1<void, WorkoutEntry> save;

  /// Xóa buổi tập đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

  /// Thêm (mã null) hay sửa hoạt động tự thêm; kết quả là mã hoạt động.
  late final Command1<int, (int?, CustomActivityInput)> saveActivity;

  /// Xóa hoạt động tự thêm (ẩn ngay; kết quả là mục để Hoàn tác).
  late final Command1<Undoable, int> deleteActivity;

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

  /// Giờ đang chọn chưa tới: không lưu được. Giữ nguyên giờ cũ thì không tính.
  bool get timeNotYet => isFutureEntryTime(_at, kept: editing?.startAt);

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
  }

  void _onCustom() => notifyListeners();

  /// Hoạt động có tên chứa [query] (không phân biệt hoa thường): hoạt động tự thêm trước, rồi của thư viện.
  List<ActivityChoice> activities(String query) {
    final q = query.toLowerCase();
    return [
      for (final c in mine)
        if (c.name.toLowerCase().contains(q)) c,
      for (final a in pack.activities.values)
        if (a.nameVi.toLowerCase().contains(q)) ActivityChoice.library(a),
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

  /// Calo của [minutes] phút [activity]: tự thêm theo số người dùng nhập, của thư viện theo hồ sơ; null khi chưa tính
  /// được.
  double? kcal(ActivityChoice activity, double minutes) =>
      workoutKcalOrNull(pack, _settings.value.profile, activity.entry(minutes));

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

  Future<Result<void>> _save(WorkoutEntry entry) {
    if (timeNotYet) return Future.value(const Result.error(FormatException('timeNotYet')));
    final e = editing;
    if (e != null) return _journalDay.updateWorkout(e.id, _at, entry);
    return _journalDay.addWorkout(_at, entry);
  }

  @override
  void dispose() {
    _settings.cancel();
    _recentHandle?.cancel();
    _customHandle.cancel();
    save.dispose();
    delete.dispose();
    saveActivity.dispose();
    deleteActivity.dispose();
    super.dispose();
  }
}
