/// Bản giả của `FoodRepository` (refactor-plan 3.6): danh sách và kết quả do test đặt, ghi lại lời gọi.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show IntakeLine, UlFlag;
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/food_repository.dart';
import 'package:wholewell/domain/label_food_builder.dart';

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

  /// Lỗi trả về khi tìm trong thư viện món; null là tìm bình thường.
  Exception? librarySearchError;
  FoodDetail? detail;
  FoodLogFeedback logFeedback = const FoodLogFeedback(summary: TextSummary('Đã ghi.'));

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
    if (librarySearchError case final e?) return Result.error(e);
    return Result.ok(libraryHits);
  }

  /// Chi tiết theo mã món (ưu tiên hơn [detail]); giá trị null là món không còn trong thư viện.
  Map<String, FoodDetail?> details = {};

  @override
  Future<Result<FoodDetail?>> libraryFood(String foodRef) async {
    calls.add('detail:$foodRef');
    return Result.ok(details.containsKey(foodRef) ? details[foodRef] : detail);
  }

  /// Nguyên liệu món mẫu trả cho [recipeTemplateItems]; [templateError] khác null thì trả lỗi.
  List<HomeRecipeItem> templateItems = const [];
  Exception? templateError;

  @override
  Future<Result<List<HomeRecipeItem>>> recipeTemplateItems(String foodRef) async {
    calls.add('template:$foodRef');
    final e = templateError;
    return e == null ? Result.ok(templateItems) : Result.error(e);
  }

  @override
  Future<Result<FoodEntry?>> foodById(int id) async => const Result.ok(null);

  /// Kết quả của [countFolicAcidUnseparated].
  Result<int> folicAcidUnseparated = const Result.ok(0);

  @override
  Future<Result<int>> countFolicAcidUnseparated(Set<String> foodRefs) async => folicAcidUnseparated;

  @override
  Future<Result<FoodLogFeedback>> logRecentFood(FoodEntry sample, {required Meal meal, required DateTime at}) async {
    calls.add('log:${sample.id}:${meal.name}');
    return Result.ok(logFeedback);
  }

  /// Bữa nguồn của [previousMeal], theo bữa.
  Map<Meal, PreviousMeal> previousMeals = {};

  @override
  Future<Result<PreviousMeal?>> previousMeal(DateTime day, Meal meal) async {
    calls.add('previousMeal:${meal.name}');
    return Result.ok(previousMeals[meal]);
  }

  /// Kết quả của lần ghi lại bữa kế tiếp.
  Result<FoodLogFeedback> mealAgainResult = const Result.ok(FoodLogFeedback(summary: TextSummary('Đã ghi.')));

  @override
  Future<Result<FoodLogFeedback>> logMealAgain(
    List<FoodEntry> sources, {
    required Meal meal,
    required DateTime at,
  }) async {
    calls.add('logMealAgain:${sources.map((s) => s.id).join(',')}:${meal.name}');
    return mealAgainResult;
  }

  @override
  Future<Result<void>> deleteFood(int id) async => _write('delete:$id');

  @override
  Future<Result<void>> deleteFoods(List<int> ids) async => _write('deleteFoods:${ids.join(',')}');

  @override
  Future<Result<void>> archiveCustomFood(int id) async => _write('archive:$id');

  @override
  Future<Result<void>> unarchiveCustomFood(int id) async => _write('unarchive:$id');

  /// Món nhà nấu đã lưu (lọc theo tên chứa [homeRecipes] query, không phân biệt hoa thường).
  List<HomeRecipe> homes = [];

  /// Kết quả đọc món nhà nấu, theo id; không có thì món không có nguyên liệu nào còn.
  Map<int, HomeRecipeFood> homeFoods = {};

  /// Lần lưu món nhà nấu: (id khi sửa, dữ liệu).
  final savedHomes = <(int?, HomeRecipeInput)>[];

  @override
  Future<Result<List<HomeRecipe>>> homeRecipes(String query, {int limit = 30}) async {
    calls.add('home:$query');
    final q = query.trim().toLowerCase();
    return Result.ok([
      for (final h in homes)
        if (!h.archived && (q.isEmpty || h.name.toLowerCase().contains(q))) h,
    ]);
  }

  @override
  Future<Result<HomeRecipeFood>> homeRecipeFood(HomeRecipe recipe) async =>
      Result.ok(homeFoods[recipe.id] ?? const HomeRecipeFood(food: null, missing: []));

  @override
  Future<Result<int>> saveHomeRecipe(HomeRecipeInput input, {int? id}) async {
    final e = nextWriteError;
    if (e != null) {
      nextWriteError = null;
      return Result.error(e);
    }
    savedHomes.add((id, input));
    return Result.ok(id ?? 100 + savedHomes.length);
  }

  @override
  Future<Result<void>> archiveHomeRecipe(int id) async => _write('archiveHome:$id');

  @override
  Future<Result<void>> unarchiveHomeRecipe(int id) async => _write('unarchiveHome:$id');

  /// Xem trước món thư viện (bản giả: kcal theo gam, không dòng chất).
  /// Dòng chất của món thư viện theo gam (mặc định không có dòng nào).
  List<IntakeLine> Function(FoodDetail food, double grams) libraryLines = (_, _) => const [];

  @override
  FoodPortionPreview previewLibraryFood(FoodDetail food, {required double grams}) =>
      LabelFoodBuilder.previewFromLines(libraryLines(food, grams), sugarKnown: food.addedSugarKnown);

  /// Kết quả của `previewUl` và các lần gọi (dòng chất đã gửi).
  Result<List<UlFlag>> previewUlResult = const Result.ok([]);
  final previewUlCalls = <List<IntakeLine>>[];

  @override
  Future<Result<List<UlFlag>>> previewUl({required DateTime at, required List<IntakeLine> lines}) async {
    previewUlCalls.add(lines);
    return previewUlResult;
  }

  /// Kết quả của lần ghi hoặc sửa món kế tiếp.
  Result<FoodLogFeedback> recordResult = const Result.ok(FoodLogFeedback(summary: TextSummary('Đã ghi.')));

  @override
  Future<Result<FoodLogFeedback>> recordLibraryFood({
    required FoodDetail food,
    required String portionUnit,
    required double portionQty,
    required double grams,
    required Meal meal,
    required DateTime at,
  }) async {
    calls.add('recordLibrary:${food.id}:$portionUnit:$portionQty:$grams:${meal.name}');
    return recordResult;
  }

  @override
  Future<Result<FoodLogFeedback>> recordCustomFood(
    CustomFood custom, {
    required double usedQty,
    required Meal meal,
    required DateTime at,
  }) async {
    calls.add('recordCustom:${custom.id}:$usedQty:${meal.name}');
    return recordResult;
  }

  @override
  Future<Result<FoodLogFeedback>> recordLabelFood(LabelFoodDraft draft, {required bool saveForReuse}) async {
    calls.add('recordLabel:${draft.name}:${draft.usedQty}:${draft.micros.length}:$saveForReuse');
    return recordResult;
  }

  @override
  Future<Result<FoodLogFeedback>> updateLoggedFood(
    FoodEntry old, {
    required double newQty,
    String? newPortionUnit,
    double? newGramsIfLibrary,
    required Meal newMeal,
    required DateTime newAt,
  }) async {
    calls.add('update:${old.id}:$newQty:$newPortionUnit:${newMeal.name}');
    return recordResult;
  }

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
