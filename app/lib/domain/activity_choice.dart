/// Hoạt động chọn được khi ghi buổi tập: của thư viện (2024 Adult Compendium trong gói) hoặc người dùng tự thêm (đặc tả
/// custom-activity).
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'fold_text.dart';

/// Một hoạt động: [library] hoặc [custom], đúng một trong hai.
class ActivityChoice {
  const ActivityChoice.library(Activity this.library) : custom = null;
  const ActivityChoice.custom(CustomActivity this.custom) : library = null;

  final Activity? library;
  final CustomActivity? custom;

  bool get isCustom => custom != null;
  String get code => custom?.code ?? library!.code;
  String get name => custom?.name ?? library!.nameVi;

  /// Buổi tập [minutes] phút của hoạt động này (kèm số của hoạt động tự thêm cho engine); [weightKg]: cân nặng đã lưu
  /// của buổi đang sửa (đặc tả workout-weight), null thì engine dùng hồ sơ.
  WorkoutEntry entry(double minutes, {double? weightKg}) =>
      WorkoutEntry(activityCode: code, minutes: minutes, custom: custom?.params, weightKg: weightKg);
}

/// Calo của [w]: hoạt động tự thêm theo số người dùng nhập (không cần hồ sơ), null khi để trống; hoạt động của thư viện
/// theo MET và cân nặng, null khi chưa có hồ sơ hay mã lạ.
double? workoutKcalOrNull(ReferencePack pack, Profile? profile, WorkoutEntry w) {
  if (w.custom != null) return customWorkoutKcal(w);
  if (profile == null || !pack.activities.containsKey(w.activityCode)) return null;
  return workoutKcal(pack, profile, w);
}

/// Tên [name] trùng tên một hoạt động của thư viện hay một hoạt động tự thêm chưa xóa (trừ [exceptId]); so không phân
/// biệt hoa thường, dấu, khoảng trắng thừa.
bool activityNameTaken(
  String name, {
  required ReferencePack pack,
  required Iterable<CustomActivity> custom,
  int? exceptId,
}) {
  final key = foldVietnamese(name);
  if (key.isEmpty) return false;
  for (final a in pack.activities.values) {
    if (foldVietnamese(a.nameVi) == key) return true;
  }
  for (final c in custom) {
    if (!c.archived && c.id != exceptId && foldVietnamese(c.name) == key) return true;
  }
  return false;
}
