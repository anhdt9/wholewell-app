/// Bản giả của `FoodRepository` (refactor-plan 3.6): danh sách và kết quả do test đặt, ghi lại lời gọi.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/food_repository.dart';

class FakeFoodRepository extends ChangeNotifier implements FoodRepository {
  bool _libraryBroken = false;

  @override
  bool get libraryBroken => _libraryBroken;
  set libraryBroken(bool v) {
    _libraryBroken = v;
    notifyListeners();
  }

  List<FoodEntry> recents = const [];
  List<CustomFood> customs = const [];
  List<FoodSummary> libraryHits = const [];
  FoodDetail? detail;
  FoodLogFeedback logFeedback = const FoodLogFeedback(summaryText: 'Đã ghi.');

  /// Lỗi trả cho lần ghi kế tiếp (bỏ lưu, xóa).
  Exception? nextWriteError;

  final calls = <String>[];

  @override
  Future<Result<List<FoodEntry>>> recentFoods({int limit = 10}) async {
    calls.add('recent');
    return Result.ok(recents);
  }

  @override
  Future<Result<List<CustomFood>>> searchCustomFoods(String query, {int limit = 30}) async {
    calls.add('custom:$query');
    return Result.ok(customs);
  }

  @override
  Future<Result<List<FoodSummary>>> searchLibrary(String query, {int limit = 30}) async {
    calls.add('library:$query');
    return Result.ok(libraryHits);
  }

  @override
  Future<Result<FoodDetail?>> libraryFood(String foodRef) async => Result.ok(detail);

  @override
  Future<Result<FoodEntry?>> foodById(int id) async => const Result.ok(null);

  @override
  Future<Result<FoodLogFeedback>> logRecentFood(FoodEntry sample, {required Meal meal}) async {
    calls.add('log:${sample.id}:${meal.name}');
    return Result.ok(logFeedback);
  }

  @override
  Future<Result<void>> deleteFood(int id) async => _write('delete:$id');

  @override
  Future<Result<void>> archiveCustomFood(int id) async => _write('archive:$id');

  Result<void> _write(String call) {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    calls.add(call);
    return const Result.ok(null);
  }
}
