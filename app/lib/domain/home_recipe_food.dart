/// Món nhà nấu (đặc tả home-recipes): ghép nguyên liệu trong thư viện món theo gam nguyên liệu sống thành một món thư
/// viện ước tính, để ghi, xem trước, sửa lần ghi, ghi lại bữa đi đúng đường của món thư viện.
///
/// Số mỗi 100 g của món = tổng số của nguyên liệu (theo gam) chia tổng gam. Cộng theo chất, nguồn, dạng và đơn vị, không
/// gộp dạng khác nhau (axit folic tăng cường và folate tự nhiên vẫn là hai dòng); lượng tính giới hạn là tổng lượng tính
/// giới hạn của nguyên liệu (nguyên liệu không ghi riêng thì lấy lượng thường). Không có hệ số hao hụt khi nấu.
///
/// Nguyên liệu mà nguồn thiếu số năng lượng, đạm, béo hay bột đường: món giữ phần đã biết và ghi rõ đó chưa phải tổng
/// (`FoodNutrientPer100g.partial`), không coi phần thiếu là 0.
library;

import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart' show IntakeSource, mainFoodAmounts;

/// Mã và nhãn khẩu phần "phần" của món nhà nấu (nồi chia mấy phần).
const homeServingId = 'serving';
const homeServingLabel = 'phần';

/// Giới hạn khi tạo món (thiết kế home-recipes).
const homeRecipeMaxItems = 40;
const homeRecipeMaxGrams = 10000.0;
const homeRecipeMinServings = 0.5;
const homeRecipeMaxServings = 50.0;

/// Món lấy số từ thư viện món: món thư viện, món mẫu, món nhà nấu (không phải món nhập theo nhãn).
bool isLibraryBasedFoodRef(String foodRef) =>
    foodRef.startsWith('usda:') || foodRef.startsWith('recipe:') || foodRef.startsWith('home:');

/// Món là ước tính: công thức mẫu của thư viện (`recipe:`) hay món nhà nấu (`home:`).
bool isEstimateFoodRef(String? foodRef) =>
    foodRef != null && (foodRef.startsWith('recipe:') || foodRef.startsWith('home:'));

/// Một nguyên liệu đã đọc chi tiết từ thư viện.
typedef HomeIngredient = ({FoodDetail food, double grams});

/// Món nhà nấu [name] chia [servings] phần, ghép từ [ingredients], thành món thư viện ước tính có khẩu phần "phần".
/// [foodRef] là mã khi ghi (`home:<id>`; món chưa lưu dùng mã tạm). [ingredients] không được rỗng.
FoodDetail buildHomeRecipeFood({
  required String foodRef,
  required String name,
  required double servings,
  required List<HomeIngredient> ingredients,
}) {
  if (ingredients.isEmpty) throw ArgumentError.value(ingredients, 'ingredients', 'Cần ít nhất một nguyên liệu');
  final totalGrams = ingredients.fold<double>(0, (s, i) => s + i.grams);
  final sums = <(String, IntakeSource, String?, String), ({double amount, double? ul})>{};
  for (final (:food, :grams) in ingredients) {
    final f = grams / 100;
    for (final n in food.nutrientsPer100g) {
      final key = (n.nutrientId, n.source, n.form, n.unit);
      final prev = sums[key];
      final amount = (prev?.amount ?? 0) + n.amount * f;
      // Có nguyên liệu ghi riêng lượng tính giới hạn: cộng lượng đó, nguyên liệu không ghi thì cộng lượng thường.
      final ul = prev?.ul != null || n.ulAmount != null
          ? (prev?.ul ?? prev?.amount ?? 0) + (n.ulAmount ?? n.amount) * f
          : null;
      sums[key] = (amount: amount, ul: ul);
    }
  }
  final incomplete = {
    for (final id in mainFoodAmounts)
      if (ingredients.any((i) => !i.food.knows(id))) id,
  };
  final per100 = 100 / totalGrams;
  return FoodDetail(
    id: foodRef,
    kind: FoodKind.recipe,
    nameVi: name,
    isEstimate: true,
    addedSugarKnown: ingredients.every((i) => i.food.addedSugarKnown),
    niacinFortifiedUnseparated: ingredients.any((i) => i.food.niacinFortifiedUnseparated),
    folateUnseparated: ingredients.any((i) => i.food.folateUnseparated),
    defaultPortionId: homeServingId,
    portions: [FoodPortion(id: homeServingId, labelVi: homeServingLabel, grams: totalGrams / servings)],
    nutrientsPer100g: [
      for (final MapEntry(key: (id, source, form, unit), :value) in sums.entries)
        FoodNutrientPer100g(
          nutrientId: id,
          source: source,
          form: form,
          amount: value.amount * per100,
          ulAmount: value.ul == null ? null : value.ul! * per100,
          unit: unit,
          partial: incomplete.contains(id),
        ),
    ],
  );
}

/// Món nhà nấu đã đọc nguyên liệu: [food] để ghi (null khi có nguyên liệu không còn trong thư viện), [missing] là tên
/// các nguyên liệu không còn (tên lúc thêm).
class HomeRecipeFood {
  const HomeRecipeFood({required this.food, required this.missing});

  final FoodDetail? food;
  final List<String> missing;
}
