/// ViewModel của màn Vận động (đặc tả activity-weekly): tuần này và 4 tuần trước, mỗi tuần tổng hợp bằng
/// `activitySummary` của engine; mức khuyến nghị đọc từ gói dữ liệu.
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/journal_day_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/activity_weeks.dart';

export '../../../domain/activity_weeks.dart' show ActivityWeekView;

class ActivityWeeklyViewModel extends ChangeNotifier {
  ActivityWeeklyViewModel({
    required JournalDayRepository journalDay,
    required SettingsRepository settings,
    required this.pack,
  }) : today = clock.now() {
    _settings = settings.watch(notifyListeners);
    _workouts = journalDay.watchActivityWeeks(today, weekCount, _changed);
  }

  /// Tuần này và 4 tuần trước.
  static const weekCount = 5;

  final ReferencePack pack;

  /// Hôm nay lúc mở màn: tuần này là tuần chứa ngày này.
  final DateTime today;

  late final CacheHandle<SettingsData> _settings;
  late final CacheHandle<List<WorkoutRecord>> _workouts;
  List<ActivityWeekView>? _weeks;
  final _expanded = <int>{};

  void _changed() {
    _weeks = null;
    notifyListeners();
  }

  bool get loaded => _workouts.loaded;

  /// Đọc buổi tập lỗi.
  bool get failed => _workouts.error != null;

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    try {
      await _workouts.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    _changed();
  }

  bool get caution => _settings.value.caution;

  /// 5 tuần, tuần này trước.
  List<ActivityWeekView> get weeks => _weeks ??= activityWeeks(pack, _workouts.value, today, weekCount);

  ActivityWeekView get thisWeek => weeks.first;
  List<ActivityWeekView> get pastWeeks => weeks.sublist(1);

  /// Cả 5 tuần chưa có buổi tập nào.
  bool get isEmpty => weeks.every((w) => w.isEmpty);

  Range get moderateRange => pack.weeklyModerateMin;
  Range get vigorousRange => pack.weeklyVigorousMin;
  int get strengthDaysTarget => pack.strengthDaysPerWeek;

  /// Tên hoạt động của buổi tập (như Nhật ký): tên trong thư viện, tên hoạt động tự thêm, hay mã.
  String activityName(WorkoutRecord r) =>
      pack.activities[r.workout.activityCode]?.nameVi ?? r.customName ?? r.workout.activityCode;

  /// Mức gắng sức và tăng cơ của buổi tập theo cách engine tính phút; null khi không biết hoạt động.
  ({WorkoutIntensity intensity, bool strengthening, bool aerobic})? intensityOf(WorkoutRecord r) =>
      workoutIntensityOf(pack, r.workout);

  /// Tuần trước thứ [index] (0 là tuần ngay trước) đang mở danh sách buổi tập.
  bool isExpanded(int index) => _expanded.contains(index);

  void toggle(int index) {
    if (!_expanded.remove(index)) _expanded.add(index);
    notifyListeners();
  }

  @override
  void dispose() {
    _settings.cancel();
    _workouts.cancel();
    super.dispose();
  }
}
