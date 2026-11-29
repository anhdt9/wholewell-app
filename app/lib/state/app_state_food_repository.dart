/// Lớp chuyển tiếp (refactor-plan mục 6, PR 6.5): `FoodRepository` gọi lại `DiaryController` (thư viện món, ghi món
/// và phản hồi). Xóa ở PR 6.9.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../data/repositories/food_repository.dart';
import '../data/repositories/journal_write.dart';
import 'app_state.dart';

class AppStateFoodRepository implements FoodRepository {
  AppStateFoodRepository(this._app);

  final AppState _app;

  @override
  void addListener(VoidCallback listener) => _app.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _app.removeListener(listener);

  @override
  bool get libraryBroken => _app.foodLibraryBroken;

  @override
  Future<Result<List<FoodEntry>>> recentFoods({int limit = 10}) => _guard(() => _app.diary.recentFoods(limit: limit));

  @override
  Future<Result<List<CustomFood>>> searchCustomFoods(String query, {int limit = 30}) =>
      _guard(() => _app.diary.searchCustomFoods(query, limit: limit));

  @override
  Future<Result<List<FoodSummary>>> searchLibrary(String query, {int limit = 30}) =>
      _guard(() => _app.diary.searchLibrary(query, limit: limit));

  @override
  Future<Result<FoodDetail?>> libraryFood(String foodRef) => _guard(() => _app.diary.getLibraryFood(foodRef));

  @override
  Future<Result<FoodEntry?>> foodById(int id) => _guard(() => _app.diary.foodById(id));

  @override
  Future<Result<FoodLogFeedback>> logRecentFood(FoodEntry sample, {required Meal meal}) =>
      _guard(() => _app.diary.logRecentFood(sample, meal: meal));

  @override
  Future<Result<void>> deleteFood(int id) => writeJournal(_app.journalDb, (j) => j.deleteFood(id));

  @override
  Future<Result<void>> archiveCustomFood(int id) => writeJournal(_app.journalDb, (j) => j.archiveCustomFood(id));

  @override
  FoodPortionPreview previewLibraryFood(FoodDetail food, {required double grams}) =>
      LabelFoodBuilder.previewLibraryFood(food, grams: grams, pack: _app.pack, foodLibrary: _app.foodLibrary);

  @override
  Future<Result<FoodLogFeedback>> recordLibraryFood({
    required FoodDetail food,
    required String portionUnit,
    required double portionQty,
    required double grams,
    required Meal meal,
    required DateTime at,
  }) => _guard(
    () => _app.diary.recordLibraryFood(
      food: food,
      portionUnit: portionUnit,
      portionQty: portionQty,
      grams: grams,
      meal: meal,
      at: at,
    ),
  );

  @override
  Future<Result<FoodLogFeedback>> recordCustomFood(
    CustomFood custom, {
    required double usedQty,
    required Meal meal,
    required DateTime at,
  }) => _guard(() => _app.diary.recordCustomFood(custom, usedQty: usedQty, meal: meal, at: at));

  @override
  Future<Result<FoodLogFeedback>> recordLabelFood(LabelFoodDraft draft, {required bool saveForReuse}) =>
      _guard(() => _app.diary.recordLabelFood(draft, saveForReuse: saveForReuse));

  @override
  Future<Result<FoodLogFeedback>> updateLoggedFood(
    FoodEntry old, {
    required double newQty,
    String? newPortionUnit,
    double? newGramsIfLibrary,
    required Meal newMeal,
    required DateTime newAt,
  }) => _guard(
    () => _app.diary.updateLoggedFood(
      old,
      newQty: newQty,
      newPortionUnit: newPortionUnit,
      newGramsIfLibrary: newGramsIfLibrary,
      newMeal: newMeal,
      newAt: newAt,
    ),
  );

  static Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Result.ok(await action());
    } on Exception catch (e) {
      return Result.error(e);
    }
  }
}
