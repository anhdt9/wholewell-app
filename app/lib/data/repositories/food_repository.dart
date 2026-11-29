/// Món ăn: thư viện món (isolate nền), món tự lưu, món gần đây, ghi và xóa món (PR 6.5).
///
/// Tới PR 6.9, bản thật là `AppStateFoodRepository` (lớp chuyển tiếp, refactor-plan mục 6): tìm thư viện và ghi món
/// (tính dòng chất, phản hồi giới hạn an toàn) còn ở `DiaryController`; xóa và bỏ lưu ghi thẳng qua `writeJournal`.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart';
import 'package:journal_db/models.dart';

import '../../domain/label_food_builder.dart';
import '../../domain/models/food_log_feedback.dart';

export 'package:food_library/food_library.dart' show FoodDetail, FoodSummary;

export '../../domain/label_food_builder.dart' show FoodPortionPreview;
export '../../domain/models/food_log_feedback.dart';

/// Báo người nghe khi trạng thái thư viện món đổi (mở xong hoặc hỏng).
abstract interface class FoodRepository implements Listenable {
  /// Thư viện món hỏng (tệp sai mã băm): chỉ còn nhập theo nhãn.
  bool get libraryBroken;

  Future<Result<List<FoodEntry>>> recentFoods({int limit = 10});

  Future<Result<List<CustomFood>>> searchCustomFoods(String query, {int limit = 30});

  /// Tìm trong thư viện (chờ thư viện mở xong).
  Future<Result<List<FoodSummary>>> searchLibrary(String query, {int limit = 30});

  /// Chi tiết món trong thư viện; null khi không còn món đó.
  Future<Result<FoodDetail?>> libraryFood(String foodRef);

  Future<Result<FoodEntry?>> foodById(int id);

  /// Ghi lại một món gần đây vào [meal] của ngày đang xem.
  Future<Result<FoodLogFeedback>> logRecentFood(FoodEntry sample, {required Meal meal});

  Future<Result<void>> deleteFood(int id);

  /// Bỏ lưu món tự tạo khỏi danh sách (món đã ghi giữ nguyên).
  Future<Result<void>> archiveCustomFood(int id);

  /// Dinh dưỡng xem trước của [grams] gam món thư viện (cùng cách tính với lúc ghi).
  FoodPortionPreview previewLibraryFood(FoodDetail food, {required double grams});

  /// Ghi món thư viện với khẩu phần đã chọn.
  Future<Result<FoodLogFeedback>> recordLibraryFood({
    required FoodDetail food,
    required String portionUnit,
    required double portionQty,
    required double grams,
    required Meal meal,
    required DateTime at,
  });

  /// Ghi món đã lưu với số lượng [usedQty] theo đơn vị trên nhãn.
  Future<Result<FoodLogFeedback>> recordCustomFood(
    CustomFood custom, {
    required double usedQty,
    required Meal meal,
    required DateTime at,
  });

  /// Ghi món nhập theo nhãn; [saveForReuse] lưu vào Món bạn đã lưu.
  Future<Result<FoodLogFeedback>> recordLabelFood(LabelFoodDraft draft, {required bool saveForReuse});

  /// Sửa món đã ghi (khẩu phần, bữa, ngày giờ).
  Future<Result<FoodLogFeedback>> updateLoggedFood(
    FoodEntry old, {
    required double newQty,
    String? newPortionUnit,
    double? newGramsIfLibrary,
    required Meal newMeal,
    required DateTime newAt,
  });
}
