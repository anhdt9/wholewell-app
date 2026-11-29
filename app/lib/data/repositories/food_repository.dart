/// Món ăn: thư viện món (isolate nền), món tự lưu, món gần đây, ghi và xóa món (PR 6.5).
///
/// Tới PR 6.9, bản thật là `AppStateFoodRepository` (lớp chuyển tiếp, refactor-plan mục 6): tìm thư viện và ghi món
/// (tính dòng chất, phản hồi giới hạn an toàn) còn ở `DiaryController`; xóa và bỏ lưu ghi thẳng qua `writeJournal`.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart';
import 'package:journal_db/models.dart';

import '../../domain/models/food_log_feedback.dart';

export 'package:food_library/food_library.dart' show FoodDetail, FoodSummary;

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
}
