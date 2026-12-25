/// ViewModel của màn Tạo / Sửa món nhà nấu (đặc tả home-recipes, thiết kế home-recipes): tên, nguyên liệu trong thư viện
/// theo gam nguyên liệu sống, số phần, xem trước một phần, tìm nguyên liệu. Màn Ghi món tạo khi mở màn và hủy khi đóng.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show ReferencePack, mainFoodAmounts;
import 'package:journal_db/models.dart';

import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/home_recipe_food.dart';
import '../../../domain/label_food_builder.dart';
import '../../../domain/portion_steps.dart';

export '../../../data/repositories/food_repository.dart' show FoodDetail, FoodSummary, HomeIngredient;
export '../../../domain/home_recipe_food.dart' show homeRecipeMaxGrams;
export '../../../domain/label_food_builder.dart' show FoodPortionPreview;

/// Một nguyên liệu trên màn; [food] null khi thư viện không còn món đó (chỉ còn tên lúc thêm).
class HomeRecipeRow {
  const HomeRecipeRow({required this.foodRef, required this.name, required this.grams, this.food});

  final String foodRef;
  final String name;
  final double grams;
  final FoodDetail? food;

  bool get missing => food == null;

  /// Các số ([mainFoodAmounts]) mà nguồn không có cho nguyên liệu này; rỗng khi đủ hoặc khi món không còn trong thư viện.
  List<String> get unknownAmounts => [
    for (final id in mainFoodAmounts)
      if (!(food?.knows(id) ?? true)) id,
  ];
}

class HomeRecipeViewModel extends ChangeNotifier {
  /// Tạo món mới.
  HomeRecipeViewModel.create({required FoodRepository food, required SettingsRepository settings, required this.pack})
    : _food = food,
      recipe = null {
    _init(settings);
    _loaded = true;
  }

  /// Tạo món mới điền sẵn [name], [servings], [items] (chép từ món mẫu hoặc nhân bản món nhà nấu; đặc tả
  /// home-recipe-from-template): đọc chi tiết từng nguyên liệu như khi sửa, Lưu tạo món mới. Đóng khi chưa sửa gì so với
  /// bản điền sẵn thì không hỏi.
  HomeRecipeViewModel.prefilled({
    required FoodRepository food,
    required SettingsRepository settings,
    required this.pack,
    required String name,
    required double servings,
    required List<HomeRecipeItem> items,
  }) : _food = food,
       recipe = null {
    _name = name;
    _servings = servings;
    _rows = [for (final i in items) HomeRecipeRow(foodRef: i.foodRef, name: i.nameSnapshot, grams: i.grams)];
    _init(settings);
    unawaited(_loadDetails());
  }

  /// Sửa [recipe]: đọc chi tiết từng nguyên liệu trong thư viện.
  HomeRecipeViewModel.edit({
    required FoodRepository food,
    required SettingsRepository settings,
    required this.pack,
    required HomeRecipe this.recipe,
  }) : _food = food {
    _name = recipe!.name;
    _servings = recipe!.servings;
    _rows = [for (final i in recipe!.items) HomeRecipeRow(foodRef: i.foodRef, name: i.nameSnapshot, grams: i.grams)];
    _init(settings);
    unawaited(_loadDetails());
  }

  final FoodRepository _food;
  final ReferencePack pack;

  /// Món đang sửa; null khi tạo mới.
  final HomeRecipe? recipe;
  late final CacheHandle<SettingsData> _settings;

  /// Lưu món; kết quả là id món.
  late final Command0<int> save;

  String _name = '';
  double _servings = 1;
  List<HomeRecipeRow> _rows = const [];
  bool _loaded = false;
  bool _loadFailed = false;
  bool _disposed = false;

  late final String _initialKey;

  void _init(SettingsRepository settings) {
    _settings = settings.watch(notifyListeners);
    save = Command0(_save)..addListener(notifyListeners);
    _initialKey = _key;
  }

  Future<void> _loadDetails() async {
    final next = <HomeRecipeRow>[];
    for (final r in _rows) {
      final res = await _food.libraryFood(r.foodRef);
      if (_disposed) return;
      switch (res) {
        case Ok(:final value):
          next.add(HomeRecipeRow(foodRef: r.foodRef, name: value?.nameVi ?? r.name, grams: r.grams, food: value));
        case Err():
          _loadFailed = true;
          next.add(r);
      }
    }
    _rows = next;
    _loaded = true;
    notifyListeners();
  }

  bool get isEdit => recipe != null;
  bool get hideCalories => _settings.value.hideCalories ?? false;

  /// Đã đọc xong nguyên liệu (sửa món, tạo điền sẵn); tạo mới trống thì luôn xong.
  bool get loaded => _loaded;

  /// Đọc thư viện lỗi khi mở món để sửa.
  bool get loadFailed => _loadFailed;

  String get name => _name;
  double get servings => _servings;
  List<HomeRecipeRow> get rows => _rows;
  double get totalGrams => _rows.fold(0, (s, r) => s + r.grams);
  bool get hasMissing => _rows.any((r) => r.missing);
  bool get canAddMore => _rows.length < homeRecipeMaxItems;

  bool get nameValid => _name.trim().isNotEmpty;
  bool get servingsValid => _servings >= homeRecipeMinServings && _servings <= homeRecipeMaxServings;
  static bool gramsValid(double g) => g >= 1 && g <= homeRecipeMaxGrams;

  /// Lưu được: có tên, ít nhất một nguyên liệu, mọi nguyên liệu còn trong thư viện, số phần hợp lệ.
  bool get canSave => _loaded && nameValid && _rows.isNotEmpty && !hasMissing && servingsValid;

  String get _key => '${_name.trim()}|$_servings|${[for (final r in _rows) '${r.foodRef}:${r.grams}'].join(',')}';

  bool get hasChanges => _key != _initialKey;

  /// Gam một phần; null khi chưa có nguyên liệu hay số phần không hợp lệ.
  double? get gramsPerServing => _rows.isEmpty || !servingsValid ? null : totalGrams / _servings;

  /// Số chính của một phần (cùng cách tính với lúc ghi); null khi chưa dựng được món.
  FoodPortionPreview? get onePortion {
    final g = gramsPerServing;
    if (g == null || hasMissing) return null;
    final food = buildHomeRecipeFood(
      foodRef: recipe?.foodRef ?? 'home:new',
      name: _name,
      servings: _servings,
      ingredients: [for (final r in _rows) (food: r.food!, grams: r.grams)],
    );
    return LabelFoodBuilder.previewLibraryFood(food, grams: g, pack: pack);
  }

  void setName(String v) {
    _name = v;
    notifyListeners();
  }

  /// Gõ số phần (cho số lẻ, vd. 0,5).
  void setServingsText(String raw) {
    _servings = parseQty(raw);
    notifyListeners();
  }

  /// Nút − / +: bước 1, không dưới 1 khi bấm − từ số ≥ 1 (số lẻ nhập tay).
  void stepServings(int dir) {
    final next = dir > 0 ? (_servings + 1).floorToDouble() : (_servings - 1).ceilToDouble();
    _servings = next.clamp(1, homeRecipeMaxServings);
    notifyListeners();
  }

  /// Thêm nguyên liệu [food] với [grams] gam; quá 40 nguyên liệu thì không thêm.
  void addIngredient(FoodDetail food, double grams) {
    if (!canAddMore) return;
    _rows = [..._rows, HomeRecipeRow(foodRef: food.id, name: food.nameVi, grams: grams, food: food)];
    notifyListeners();
  }

  void setGrams(int index, double grams) {
    final r = _rows[index];
    _rows = [..._rows]..[index] = HomeRecipeRow(foodRef: r.foodRef, name: r.name, grams: grams, food: r.food);
    notifyListeners();
  }

  /// Đổi chỗ nguyên liệu [index] với dòng kề trên ([by] = -1) hoặc dưới ([by] = 1); ra ngoài danh sách thì bỏ qua.
  void move(int index, int by) {
    final to = index + by;
    if (index < 0 || index >= _rows.length || to < 0 || to >= _rows.length) return;
    final next = [..._rows];
    final r = next.removeAt(index);
    next.insert(to, r);
    _rows = next;
    notifyListeners();
  }

  void removeAt(int index) {
    _rows = [..._rows]..removeAt(index);
    notifyListeners();
  }

  // ---- Tìm nguyên liệu ----

  List<FoodSummary> _hits = const [];
  String _query = '';
  bool _searching = false;
  int _searchGen = 0;
  Timer? _debounce;

  List<FoodSummary> get hits => _hits;
  String get query => _query;
  bool get searching => _searching;

  /// Gõ tìm: đợi 150 ms sau lần gõ cuối. Chỉ món trong thư viện (USDA và công thức mẫu).
  void search(String value) {
    _query = value.trim();
    _debounce?.cancel();
    if (_query.isEmpty) {
      _searchGen++;
      _hits = const [];
      _searching = false;
      notifyListeners();
      return;
    }
    _searching = true;
    _debounce = Timer(const Duration(milliseconds: 150), () => unawaited(_runSearch(_query)));
    notifyListeners();
  }

  Future<void> _runSearch(String q) async {
    final gen = ++_searchGen;
    final r = await _food.searchLibrary(q, limit: 30);
    if (_disposed || gen != _searchGen) return;
    _hits = switch (r) {
      Ok(:final value) => value,
      Err() => const [],
    };
    _searching = false;
    notifyListeners();
  }

  /// Chi tiết một kết quả tìm; null khi không đọc được.
  Future<FoodDetail?> detailOf(FoodSummary s) async => switch (await _food.libraryFood(s.id)) {
    Ok(:final value) => value,
    Err() => null,
  };

  Future<Result<int>> _save() {
    final input = HomeRecipeInput(
      name: _name.trim(),
      servings: _servings,
      items: [for (final r in _rows) HomeRecipeItem(foodRef: r.foodRef, nameSnapshot: r.name, grams: r.grams)],
    );
    return _food.saveHomeRecipe(input, id: recipe?.id);
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _settings.cancel();
    save
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
