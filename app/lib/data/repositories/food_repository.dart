/// Món ăn: thư viện món (isolate nền), món tự lưu, món gần đây, ghi và xóa món (PR 6.5).
///
/// Bản thật `JournalFoodRepository` (PR 6.9a).
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../domain/home_recipe_food.dart';
import '../../domain/label_food_builder.dart';
import '../../domain/models/food_log_feedback.dart';
import '../../domain/portion_label.dart';
import '../../domain/ul_preview.dart';
import '../services/food_library_service.dart';
import '../services/journal_db_service.dart';
import 'day_journal_data.dart';
import 'journal_write.dart';
import 'ul_seen_store.dart';

export 'package:food_library/food_library.dart' show FoodDetail, FoodSummary;

export '../../domain/home_recipe_food.dart' show HomeIngredient, HomeRecipeFood;
export '../../domain/label_food_builder.dart' show FoodPortionPreview;
export '../../domain/models/food_log_feedback.dart';

/// Bữa nguồn để ghi lại cả bữa (đặc tả food-repeat-meal): ngày của bữa và các món theo giờ ghi.
typedef PreviousMeal = ({DateTime day, List<FoodEntry> foods});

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

  /// Nguyên liệu của món mẫu [foodRef] theo thứ tự công thức, dạng nguyên liệu Món nhà nấu (đặc tả
  /// home-recipe-from-template); món không phải món mẫu trả rỗng.
  Future<Result<List<HomeRecipeItem>>> recipeTemplateItems(String foodRef);

  Future<Result<FoodEntry?>> foodById(int id);

  /// Trong các món [foodRefs], số món mà thư viện không tách phần axit folic thêm vào (đặc tả
  /// kiem-toan-dinh-duong-quyet-dinh, mục 3): món thư viện, món mẫu, món nhà nấu có nguyên liệu như vậy. Món nhập theo
  /// nhãn không tính. Lỗi khi không đọc được thư viện mà có món cần tra.
  Future<Result<int>> countFolicAcidUnseparated(Set<String> foodRefs);

  /// Ghi lại một món gần đây vào bữa [meal] lúc [at].
  Future<Result<FoodLogFeedback>> logRecentFood(FoodEntry sample, {required Meal meal, required DateTime at});

  /// Bữa nguồn để ghi lại (đặc tả food-repeat-meal): mọi món của bữa [meal] trong ngày gần nhất có bữa đó, từ ngày
  /// trước [day] về 7 ngày trước [day], xếp theo giờ ghi; null khi không có.
  Future<Result<PreviousMeal?>> previousMeal(DateTime day, Meal meal);

  /// Ghi lại cả bữa [sources] vào bữa [meal] lúc [at] trong một giao dịch, mỗi món như [logRecentFood]; một phản hồi cho
  /// cả bữa. Một món lỗi thì không món nào được ghi.
  Future<Result<FoodLogFeedback>> logMealAgain(List<FoodEntry> sources, {required Meal meal, required DateTime at});

  Future<Result<void>> deleteFood(int id);

  /// Xóa các món [ids] trong một giao dịch (Hoàn tác cả bữa vừa ghi lại).
  Future<Result<void>> deleteFoods(List<int> ids);

  /// Bỏ lưu món tự tạo khỏi danh sách (món đã ghi giữ nguyên).
  Future<Result<void>> archiveCustomFood(int id);

  /// Lưu lại món tự tạo vừa bỏ lưu (Hoàn tác); món về đúng chỗ cũ.
  Future<Result<void>> unarchiveCustomFood(int id);

  /// Món nhà nấu chưa bỏ lưu, mới sửa trước; [query] lọc theo tên (không dấu).
  Future<Result<List<HomeRecipe>>> homeRecipes(String query, {int limit = 30});

  /// Đọc nguyên liệu của món nhà nấu trong thư viện và dựng món để ghi (đặc tả home-recipes); nguyên liệu không còn thì
  /// có tên trong `missing` và không có món để ghi.
  Future<Result<HomeRecipeFood>> homeRecipeFood(HomeRecipe recipe);

  /// Tạo ([id] null) hoặc sửa món nhà nấu; trả id. Lần ghi cũ giữ số cũ.
  Future<Result<int>> saveHomeRecipe(HomeRecipeInput input, {int? id});

  /// Bỏ lưu món nhà nấu (ẩn khỏi danh sách, lần ghi cũ giữ nguyên).
  Future<Result<void>> archiveHomeRecipe(int id);

  /// Lưu lại món nhà nấu vừa bỏ lưu (Hoàn tác); món về đúng chỗ cũ.
  Future<Result<void>> unarchiveHomeRecipe(int id);

  /// Dinh dưỡng xem trước của [grams] gam món thư viện (cùng cách tính với lúc ghi).
  FoodPortionPreview previewLibraryFood(FoodDetail food, {required double grams});

  /// Các chất sẽ vượt giới hạn an toàn trong ngày của [at] nếu ghi thêm món có [lines] (đặc tả
  /// overlap-and-food-preview); chưa có hồ sơ hay chưa mở nhật ký thì rỗng.
  Future<Result<List<UlFlag>>> previewUl({required DateTime at, required List<IntakeLine> lines});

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

/// Bản thật (PR 6.9a): thư viện món qua [FoodLibraryService], nhật ký qua [JournalDbService]. Phản hồi sau khi ghi so
/// báo cáo của ngày được ghi trước và sau lần ghi (cờ giới hạn mới, chất vẫn vượt, bữa vượt đường bổ sung).
class JournalFoodRepository implements FoodRepository {
  JournalFoodRepository({required JournalDbService db, required FoodLibraryService library, required this.pack})
    : _db = db,
      _library = library;

  final JournalDbService _db;
  final FoodLibraryService _library;
  final ReferencePack pack;

  static const _failed = FoodLogFeedback(summary: SaveFailedSummary(), failed: true);

  @override
  void addListener(VoidCallback listener) => _library.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _library.removeListener(listener);

  @override
  bool get libraryBroken => _library.broken;

  @override
  Future<Result<List<FoodEntry>>> recentFoods({int limit = 10}) => _read(const [], (j) => j.recentFoods(limit: limit));

  @override
  Future<Result<List<CustomFood>>> searchCustomFoods(String query, {int limit = 30}) =>
      _read(const [], (j) => j.searchCustomFoods(query, limit: limit));

  @override
  Future<Result<List<FoodSummary>>> searchLibrary(String query, {int limit = 30}) => _guard(() async {
    final fl = await _library.ready();
    return fl == null ? const <FoodSummary>[] : fl.search(query, limit: limit);
  });

  @override
  Future<Result<FoodDetail?>> libraryFood(String foodRef) => _guard(() async {
    final fl = await _library.ready();
    return fl?.getById(foodRef);
  });

  @override
  Future<Result<List<HomeRecipeItem>>> recipeTemplateItems(String foodRef) => _guard(() async {
    final fl = await _library.ready();
    if (fl == null) throw const FoodLibraryIntegrityException('Thư viện món không mở được');
    return [
      for (final i in await fl.recipeIngredients(foodRef))
        HomeRecipeItem(foodRef: i.foodRef, nameSnapshot: i.nameVi, grams: i.grams),
    ];
  });

  @override
  Future<Result<FoodEntry?>> foodById(int id) => _read(null, (j) => j.foodById(id));

  @override
  Future<Result<int>> countFolicAcidUnseparated(Set<String> foodRefs) => _guard(() async {
    final refs = foodRefs.where(isLibraryBasedFoodRef).toList();
    if (refs.isEmpty) return 0;
    final fl = await _library.ready();
    if (fl == null) throw const FoodLibraryIntegrityException('Thư viện món không mở được');
    Future<bool> unseparated(String ref) async => (await fl.getById(ref))?.folateUnseparated ?? false;
    var count = 0;
    for (final ref in refs) {
      final recipeId = homeRecipeIdOf(ref);
      if (recipeId == null) {
        if (await unseparated(ref)) count++;
        continue;
      }
      final recipe = await _db.journal?.homeRecipeById(recipeId);
      for (final it in recipe?.items ?? const <HomeRecipeItem>[]) {
        if (await unseparated(it.foodRef)) {
          count++;
          break;
        }
      }
    }
    return count;
  });

  @override
  Future<Result<void>> deleteFood(int id) => writeJournal(_db, (j) => j.deleteFood(id));

  @override
  Future<Result<void>> deleteFoods(List<int> ids) => writeJournal(
    _db,
    (j) => j.transaction(() async {
      for (final id in ids) {
        await j.deleteFood(id);
      }
    }),
  );

  @override
  Future<Result<void>> archiveCustomFood(int id) => writeJournal(_db, (j) => j.archiveCustomFood(id));

  @override
  Future<Result<void>> unarchiveCustomFood(int id) => writeJournal(_db, (j) => j.unarchiveCustomFood(id));

  @override
  Future<Result<List<HomeRecipe>>> homeRecipes(String query, {int limit = 30}) =>
      _read(const [], (j) => j.homeRecipes(query: query, limit: limit));

  @override
  Future<Result<HomeRecipeFood>> homeRecipeFood(HomeRecipe recipe) => _guard(() async {
    final fl = await _library.ready();
    if (fl == null) throw const FoodLibraryIntegrityException('Thư viện món không mở được');
    final found = <HomeIngredient>[];
    final missing = <String>[];
    for (final it in recipe.items) {
      final d = await fl.getById(it.foodRef);
      if (d == null) {
        missing.add(it.nameSnapshot);
      } else {
        found.add((food: d, grams: it.grams));
      }
    }
    return HomeRecipeFood(
      missing: missing,
      food: missing.isNotEmpty || found.isEmpty
          ? null
          : buildHomeRecipeFood(
              foodRef: recipe.foodRef,
              name: recipe.name,
              servings: recipe.servings,
              ingredients: found,
            ),
    );
  });

  @override
  Future<Result<int>> saveHomeRecipe(HomeRecipeInput input, {int? id}) =>
      writeJournal(_db, (j) => j.saveHomeRecipe(input, id: id));

  @override
  Future<Result<void>> archiveHomeRecipe(int id) => writeJournal(_db, (j) => j.archiveHomeRecipe(id));

  @override
  Future<Result<void>> unarchiveHomeRecipe(int id) => writeJournal(_db, (j) => j.unarchiveHomeRecipe(id));

  @override
  Future<Result<List<UlFlag>>> previewUl({required DateTime at, required List<IntakeLine> lines}) async {
    final j = _db.journal;
    if (j == null || lines.isEmpty) return const Result.ok([]);
    try {
      final profile = await j.loadProfile();
      if (profile == null) return const Result.ok([]);
      final data = await loadDayJournalData(j, at);
      return Result.ok(ulPreviewFlags(pack, profile, intakeItemsFor(data.foods, data.doses), at: at, lines: lines));
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  @override
  FoodPortionPreview previewLibraryFood(FoodDetail food, {required double grams}) =>
      LabelFoodBuilder.previewLibraryFood(food, grams: grams, pack: pack, foodLibrary: _library.library);

  @override
  Future<Result<FoodLogFeedback>> recordLibraryFood({
    required FoodDetail food,
    required String portionUnit,
    required double portionQty,
    required double grams,
    required Meal meal,
    required DateTime at,
  }) async {
    final fl = await _library.ready();
    if (fl == null) return const Result.ok(_failed);
    return _record(
      _libraryInput(fl, food, portionUnit: portionUnit, portionQty: portionQty, grams: grams, meal: meal, at: at),
    );
  }

  FoodEntryInput _libraryInput(
    FoodLibraryRepository fl,
    FoodDetail food, {
    required String portionUnit,
    required double portionQty,
    required double grams,
    required Meal meal,
    required DateTime at,
  }) => FoodEntryInput(
    at: at,
    meal: meal,
    name: food.nameVi,
    foodRef: food.id,
    portionUnit: portionUnit,
    portionQty: portionQty,
    addedSugarKnown: food.addedSugarKnown,
    packVersion: pack.version,
    lines: fl.computeLines(food, grams, pack: pack),
  );

  @override
  Future<Result<FoodLogFeedback>> logRecentFood(FoodEntry sample, {required Meal meal, required DateTime at}) async {
    final fl = await _library.ready();
    return _record(await _repeatInput(fl, sample, meal: meal, at: at));
  }

  /// Bản ghi lại của [sample] vào bữa [meal] lúc [at]: món thư viện tính lại theo gói hiện tại; món nhãn, món đã lưu, món
  /// nhà nấu, món không còn trong thư viện hoặc khẩu phần không đổi được ra gam thì giữ nguyên dòng chất đã ghi.
  Future<FoodEntryInput> _repeatInput(
    FoodLibraryRepository? fl,
    FoodEntry sample, {
    required Meal meal,
    required DateTime at,
  }) async {
    if (sample.fromLibrary && fl != null) {
      final detail = await fl.getById(sample.foodRef!);
      final grams = detail?.gramsForPortion(sample.portionUnit, sample.portionQty);
      if (detail != null && grams != null && grams > 0) {
        return _libraryInput(
          fl,
          detail,
          portionUnit: sample.portionUnit,
          portionQty: sample.portionQty,
          grams: grams,
          meal: meal,
          at: at,
        );
      }
    }
    return FoodEntryInput(
      at: at,
      meal: meal,
      name: sample.name,
      foodRef: sample.foodRef,
      portionUnit: sample.portionUnit,
      portionQty: sample.portionQty,
      labelBasisQty: sample.labelBasisQty,
      labelBasisUnit: sample.labelBasisUnit,
      addedSugarKnown: sample.addedSugarKnown,
      packVersion: sample.packVersion,
      lines: sample.lines,
    );
  }

  @override
  Future<Result<PreviousMeal?>> previousMeal(DateTime day, Meal meal) => _read<PreviousMeal?>(null, (j) async {
    final foods = await j.foodsBetween(
      dayKey(DateTime(day.year, day.month, day.day - 7)),
      dayKey(DateTime(day.year, day.month, day.day - 1)),
    );
    String? latest;
    for (final f in foods) {
      if (f.meal == meal && (latest == null || f.day.compareTo(latest) > 0)) latest = f.day;
    }
    if (latest == null) return null;
    final picked = [
      for (final f in foods)
        if (f.meal == meal && f.day == latest) f,
    ]..sort((a, b) => a.at != b.at ? a.at.compareTo(b.at) : a.id.compareTo(b.id));
    final d = DateTime.parse(latest);
    return (day: DateTime(d.year, d.month, d.day), foods: List<FoodEntry>.unmodifiable(picked));
  });

  @override
  Future<Result<FoodLogFeedback>> logMealAgain(
    List<FoodEntry> sources, {
    required Meal meal,
    required DateTime at,
  }) async {
    final j = _db.journal;
    if (j == null || sources.isEmpty) return const Result.ok(_failed);
    final fl = await _library.ready();
    final List<FoodEntryInput> inputs;
    try {
      inputs = [for (final s in sources) await _repeatInput(fl, s, meal: meal, at: at)];
    } on Exception {
      return const Result.ok(_failed);
    }
    final before = await _reportOf(j, at);
    // Một giao dịch cho cả bữa: một món lỗi thì không món nào được ghi.
    final res = await writeJournal(_db, (j) => j.transaction(() async => [for (final e in inputs) await j.addFood(e)]));
    final ids = switch (res) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (ids == null) return const Result.ok(_failed);
    final fb = _feedback(
      savedFoodIds: ids,
      summary: MealRepeatedSummary(ids.length, _slotOf(meal)),
      before: before,
      after: await _reportOf(j, at),
      meal: _slotOf(meal),
      at: at,
      addedLines: [for (final e in inputs) ...e.lines],
    );
    await markNewUlFlagsSeen(j, at, fb.newUlFlags);
    return Result.ok(fb);
  }

  static MealSlot _slotOf(Meal m) => switch (m) {
    Meal.breakfast => MealSlot.breakfast,
    Meal.lunch => MealSlot.lunch,
    Meal.dinner => MealSlot.dinner,
    Meal.snack => MealSlot.snack,
  };

  @override
  Future<Result<FoodLogFeedback>> recordCustomFood(
    CustomFood custom, {
    required double usedQty,
    required Meal meal,
    required DateTime at,
  }) {
    final FoodEntryInput input;
    try {
      input = LabelFoodBuilder.entryFromCustomFood(custom, usedQty: usedQty, meal: meal, at: at, pack: pack);
    } on FormatException {
      // Món đã lưu có đơn vị không đọc được: không ghi, không đoán đơn vị.
      return Future.value(const Result.ok(FoodLogFeedback(summary: CustomFoodUnreadableSummary(), failed: true)));
    }
    return _record(input);
  }

  @override
  Future<Result<FoodLogFeedback>> recordLabelFood(LabelFoodDraft draft, {required bool saveForReuse}) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(_failed);
    final built = LabelFoodBuilder.build(draft, pack: pack, profile: await j.loadProfile());
    final e = built.entryInput;
    return _record(
      e,
      write: (j) => j.transaction(() async {
        final ref = saveForReuse ? 'custom:${await j.saveCustomFood(built.customFoodInput)}' : null;
        return j.addFood(
          FoodEntryInput(
            at: e.at,
            meal: e.meal,
            name: e.name,
            foodRef: ref,
            portionUnit: e.portionUnit,
            portionQty: e.portionQty,
            labelBasisQty: e.labelBasisQty,
            labelBasisUnit: e.labelBasisUnit,
            addedSugarKnown: e.addedSugarKnown,
            packVersion: e.packVersion,
            lines: e.lines,
          ),
        );
      }),
    );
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
    final fl = await _library.ready();
    final j = _db.journal;
    if (j == null) return const Result.ok(_failed);
    final targetUnit = newPortionUnit ?? old.portionUnit;
    final qtyChanged = (newQty - old.portionQty).abs() > 1e-9 || targetUnit != old.portionUnit;
    final metaChanged = newMeal != old.meal || newAt != old.at;
    var lines = old.lines;

    final before = await _reportOf(j, newAt);
    final res = await writeJournal(
      _db,
      (j) => j.transaction(() async {
        if (qtyChanged) {
          if (old.labelBasisQty != null) {
            await j.scaleLabelFoodPortion(old.id, newQty, at: newAt, meal: newMeal);
            lines = (await j.foodById(old.id))?.lines ?? lines;
          } else {
            final detail = old.fromLibrary && fl != null ? await fl.getById(old.foodRef!) : null;
            final grams = detail == null ? null : (newGramsIfLibrary ?? detail.gramsForPortion(targetUnit, newQty));
            final fromLibrary = fl != null && detail != null && grams != null && grams > 0;
            // Món nhà nấu, món hoặc tên khẩu phần cũ không còn trong thư viện mới: nhân theo tỉ lệ, giữ bản gói cũ.
            lines = fl != null && detail != null && grams != null && grams > 0
                ? fl.computeLines(detail, grams, pack: pack)
                : [for (final l in old.lines) l.scaled(newQty / old.portionQty)];
            await j.replaceFoodLines(
              old.id,
              portionQty: newQty,
              portionUnit: targetUnit,
              at: newAt,
              meal: newMeal,
              lines: lines,
              packVersion: fromLibrary ? pack.version : old.packVersion,
            );
          }
        } else if (metaChanged) {
          await j.updateFoodMeta(old.id, at: newAt, meal: newMeal);
        }
      }),
    );
    if (res is Err) return const Result.ok(_failed);
    final fb = _feedback(
      savedFoodId: old.id,
      summary: SavedSummary(old.name, portionLabel(_qtyLabel(newQty), targetUnit)),
      before: before,
      after: await _reportOf(j, newAt),
      meal: _slotOf(newMeal),
      at: newAt,
      addedLines: lines,
    );
    await markNewUlFlagsSeen(j, newAt, fb.newUlFlags);
    return Result.ok(fb);
  }

  /// Ghi [input] (hoặc [write] khi cần ghi kèm, vd. lưu món để dùng lại), rồi so báo cáo của ngày đó.
  Future<Result<FoodLogFeedback>> _record(
    FoodEntryInput input, {
    Future<int> Function(JournalRepository j)? write,
  }) async {
    final j = _db.journal;
    if (j == null) return const Result.ok(_failed);
    final before = await _reportOf(j, input.at);
    final res = await writeJournal(_db, write ?? (j) => j.addFood(input));
    final id = switch (res) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (id == null) return const Result.ok(_failed);
    final fb = _feedback(
      savedFoodId: id,
      summary: LoggedSummary(input.name, portion: portionLabel(_qtyLabel(input.portionQty), input.portionUnit)),
      before: before,
      after: await _reportOf(j, input.at),
      meal: _slotOf(input.meal),
      at: input.at,
      addedLines: input.lines,
    );
    // Bảng phản hồi báo chất mới vượt: tính là đã đọc (alerts-improve-1, mục D).
    await markNewUlFlagsSeen(j, input.at, fb.newUlFlags);
    return Result.ok(fb);
  }

  Future<DailyReport?> _reportOf(JournalRepository j, DateTime at) async {
    try {
      return await readDayReport(j, pack, DateTime(at.year, at.month, at.day));
    } on JournalStorageException {
      return null;
    }
  }

  FoodLogFeedback _feedback({
    int? savedFoodId,
    List<int> savedFoodIds = const [],
    required FeedbackSummary summary,
    required DailyReport? before,
    required DailyReport? after,
    required MealSlot meal,
    required DateTime at,
    required List<IntakeLine> addedLines,
  }) {
    if (after == null) return FoodLogFeedback(savedFoodId: savedFoodId, savedFoodIds: savedFoodIds, summary: summary);
    final prevKeys = {for (final f in before?.ulFlags ?? const <UlFlag>[]) (f.nutrientId, f.kind)};
    final newFlags = [
      for (final f in after.ulFlags)
        if (!prevKeys.contains((f.nutrientId, f.kind))) f,
    ];
    return FoodLogFeedback(
      savedFoodId: savedFoodId,
      savedFoodIds: savedFoodIds,
      summary: summary,
      newUlFlags: newFlags,
      stillOverUl: newFlags.isEmpty ? stillOverUlOf(pack, after, addedLines) : const [],
      // Chỉ bữa vừa ghi (thiết kế mvp-overview: dòng đường "nếu bữa đó quá 10 g"); bữa phụ gom theo khoảng giờ.
      mealsOverSugar: [
        for (final m in after.sugar.mealsOverLimit)
          if (m.meal == meal && _inWindow(at, m.startAt, m.endAt)) m,
      ],
    );
  }

  static bool _inWindow(DateTime at, DateTime? start, DateTime? end) =>
      (start == null || !at.isBefore(start)) && (end == null || !at.isAfter(end));

  static String _qtyLabel(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-6) return v.round().toString();
    return v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
  }

  /// Đọc nhật ký; chưa mở dữ liệu thì trả [empty] như trước.
  Future<Result<T>> _read<T>(T empty, Future<T> Function(JournalRepository j) read) => _guard(() async {
    final j = _db.journal;
    return j == null ? empty : read(j);
  });

  static Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Result.ok(await action());
    } on Exception catch (e) {
      return Result.error(e);
    }
  }
}
