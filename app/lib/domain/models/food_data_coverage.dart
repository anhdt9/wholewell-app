/// Chất mà thư viện món hầu như không có số liệu (dưới 5% số món; quy tắc của app, đặc tả later-batch-1, mục 4).
///
/// Đọc từ `assets/food_library_manifest.json` (trường `nutrientsWithoutFoodData`, do `tools/build_food_library.py`
/// tính); manifest cũ không có trường thì rỗng, tức hiện như trước.
library;

class FoodDataCoverage {
  const FoodDataCoverage(this._sparse);

  /// Không có chất nào (manifest cũ, nền tảng chưa hỗ trợ, test).
  static const none = FoodDataCoverage(<String>{});

  /// Từ manifest thư viện món đã đọc.
  factory FoodDataCoverage.fromManifest(Map<String, dynamic> manifest) {
    final raw = manifest['nutrientsWithoutFoodData'];
    if (raw is! List) return none;
    return FoodDataCoverage(Set.unmodifiable(raw.whereType<String>()));
  }

  final Set<String> _sparse;

  /// Thư viện món hầu như không có số liệu chất [nutrientId].
  bool lacksFoodData(String nutrientId) => _sparse.contains(nutrientId);
}
