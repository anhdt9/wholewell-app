/// ViewModel của màn Thêm buổi tập và Sửa buổi tập (PR 6.8a, đặc tả audit-ux-2026-12-04, mục 16): hoạt động trong gói
/// dữ liệu (kèm nhóm ghi gần đây), calo ước tính theo hồ sơ, giờ bắt đầu; ghi, sửa, xóa.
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
import '../../../domain/entry_time.dart';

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
    final day = viewedDay.day;
    final now = clock.now();
    _at = editing?.startAt ?? DateTime(day.year, day.month, day.day, now.hour, now.minute);
    _recentHandle = journalDay.watchRecentActivities(_takeRecent);
    _takeRecent();
    save = Command1(_save);
    delete = Command0(() => _journalDay.deleteEntry((kind: JournalEntryKind.workout, id: editing!.id)));
  }

  final JournalDayRepository _journalDay;
  final ViewedDayRepository _viewedDay;
  final ReferencePack pack;

  /// Buổi tập đang sửa; null khi thêm mới.
  final WorkoutRecord? editing;

  /// Tên hoạt động của buổi tập đang sửa (chưa có trong gói thì mã).
  String get editingName => activity(editing?.workout.activityCode)?.nameVi ?? editing?.workout.activityCode ?? '';

  late final CacheHandle<SettingsData> _settings;
  CacheHandle<List<String>>? _recentHandle;
  List<Activity>? _recent;
  late DateTime _at;

  /// Thêm hoặc sửa buổi tập.
  late final Command1<void, WorkoutEntry> save;

  /// Xóa buổi tập đang sửa (xóa ngay, kết quả là mục để Hoàn tác).
  late final Command0<UndoableDelete?> delete;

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

  /// Nhóm "Gần đây" đã đọc xong.
  bool get recentLoaded => _recent != null;

  /// Hoạt động ghi gần đây, mới nhất trước.
  List<Activity> get recent => _recent ?? const [];

  /// Hoạt động không nằm trong [recent], theo thứ tự của gói.
  List<Activity> get others {
    final codes = {for (final a in recent) a.code};
    return [
      for (final a in pack.activities.values)
        if (!codes.contains(a.code)) a,
    ];
  }

  /// Chụp danh sách gần đây một lần khi đọc xong, sau đó giữ nguyên: không chèn hay đổi chỗ dòng đang xem (kể cả lúc
  /// vừa lưu). Đọc lỗi thì coi như chưa có.
  void _takeRecent() {
    final h = _recentHandle;
    if (_recent != null || h == null || (!h.loaded && h.error == null)) return;
    _recent = [for (final code in h.value) ?pack.activities[code]];
    notifyListeners();
  }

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
    if (timeNotYet) return Future.value(const Result.error(FormatException('timeNotYet')));
    final e = editing;
    if (e != null) return _journalDay.updateWorkout(e.id, _at, entry);
    return _journalDay.addWorkout(_at, entry);
  }

  @override
  void dispose() {
    _settings.cancel();
    _recentHandle?.cancel();
    save.dispose();
    delete.dispose();
    super.dispose();
  }
}
