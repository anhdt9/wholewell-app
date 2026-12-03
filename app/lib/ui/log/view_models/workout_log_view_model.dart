/// ViewModel của màn Thêm buổi tập và Sửa buổi tập (PR 6.8a): tìm hoạt động trong gói dữ liệu (MET), calo ước tính
/// theo hồ sơ; ghi, sửa, xóa.
///
/// Ghi qua `JournalDayRepository`, ngày đang xem từ `ViewedDayRepository`, hồ sơ và ẩn calo từ cache cài đặt.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../data/repositories/viewed_day_repository.dart';

class WorkoutLogViewModel extends ChangeNotifier {
  WorkoutLogViewModel({
    required JournalDayRepository journalDay,
    required ViewedDayRepository viewedDay,
    required SettingsRepository settings,
    required this.pack,
    this.editing,
  }) : _journalDay = journalDay,
       _viewedDay = viewedDay {
    _settings = settings.watch(notifyListeners);
    save = Command1(_save);
    delete = Command0(() => _journalDay.deleteWorkout(editing!.id));
  }

  final JournalDayRepository _journalDay;
  final ViewedDayRepository _viewedDay;
  final ReferencePack pack;

  /// Buổi tập đang sửa; null khi thêm mới.
  final WorkoutRecord? editing;

  /// Xóa có Hoàn tác (đặc tả audit-decisions-2026-12, T2): ẩn ngay, màn trước hiện thông báo rồi xóa thật.
  UndoableDelete deleteSoon() => _journalDay.deleteSoon((kind: JournalEntryKind.workout, id: editing!.id));

  /// Tên hoạt động của buổi tập đang sửa (chưa có trong gói thì mã).
  String get editingName => activity(editing?.workout.activityCode)?.nameVi ?? editing?.workout.activityCode ?? '';

  late final CacheHandle<SettingsData> _settings;

  /// Thêm hoặc sửa buổi tập.
  late final Command1<void, WorkoutEntry> save;

  /// Xóa buổi tập đang sửa.
  late final Command0<void> delete;

  bool get isEditing => editing != null;
  bool get hideCalories => _settings.value.hideCalories ?? false;

  /// Hoạt động có tên chứa [query] (không phân biệt hoa thường).
  List<Activity> activities(String query) {
    final q = query.toLowerCase();
    return [
      for (final a in pack.activities.values)
        if (a.nameVi.toLowerCase().contains(q)) a,
    ];
  }

  Activity? activity(String? code) => code == null ? null : pack.activities[code];

  /// Calo ước tính của [minutes] phút [activity]; null khi chưa có hồ sơ.
  double? kcal(Activity activity, double minutes) {
    final profile = _settings.value.profile;
    if (profile == null) return null;
    return workoutKcal(pack, profile, WorkoutEntry(activityCode: activity.code, minutes: minutes));
  }

  Future<Result<void>> _save(WorkoutEntry entry) {
    final e = editing;
    if (e != null) return _journalDay.updateWorkout(e.id, e.startAt, entry);
    final d = _viewedDay.day;
    final now = clock.now();
    return _journalDay.addWorkout(DateTime(d.year, d.month, d.day, now.hour, now.minute, now.second), entry);
  }

  @override
  void dispose() {
    _settings.cancel();
    save.dispose();
    delete.dispose();
    super.dispose();
  }
}
