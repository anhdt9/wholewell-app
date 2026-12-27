// Món nhà nấu, lớp repository (đặc tả home-recipes): lưu, tìm, đọc nguyên liệu từ thư viện, ghi món đi đường món thư
// viện, sửa món không đổi lần ghi cũ, bỏ lưu là ẩn.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/food_repository.dart';
import 'package:wholewell/data/services/food_library_service.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/domain/home_recipe_food.dart' show homeServingLabel;

import '../../helpers/pump_app.dart';

FoodDetail _food(String id, String name, double protein, {bool folateUnseparated = false}) => FoodDetail(
  id: id,
  kind: FoodKind.usdaSr,
  nameVi: name,
  isEstimate: false,
  addedSugarKnown: true,
  niacinFortifiedUnseparated: false,
  folateUnseparated: folateUnseparated,
  defaultPortionId: 'g',
  portions: const [FoodPortion(id: 'g', labelVi: 'g', grams: 1)],
  nutrientsPer100g: [FoodNutrientPer100g(nutrientId: 'protein', source: IntakeSource.food, amount: protein, unit: 'g')],
);

final _rice = _food('usda:rice', 'Gạo', 7);
final _pork = _food('usda:pork', 'Thịt lợn', 20);

JournalFoodRepository _repo(JournalRepository j, List<FoodDetail> foods) {
  final service = FoodLibraryService()..attach(FakeFoodLibraryRepository(foods));
  return JournalFoodRepository(db: MemoryJournalDbService(j), library: service, pack: testPack);
}

const _input = HomeRecipeInput(
  name: 'Cơm rang',
  servings: 2,
  items: [
    HomeRecipeItem(foodRef: 'usda:rice', nameSnapshot: 'Gạo', grams: 200),
    HomeRecipeItem(foodRef: 'usda:pork', nameSnapshot: 'Thịt lợn', grams: 100),
  ],
);

T _ok<T>(Result<T> r) => switch (r) {
  Ok(:final value) => value,
  Err(:final error) => throw StateError('$error'),
};

double _protein(FoodEntry e) =>
    e.lines.where((l) => l.nutrientId == 'protein').fold(0, (s, l) => s + (l.amounts['protein'] ?? 0));

void main() {
  test('đếm món chưa tách phần axit folic thêm vào: món thư viện, món nhà nấu có nguyên liệu như vậy; món theo nhãn '
      'không tính; không mở được thư viện thì báo lỗi (kiểm toán dinh dưỡng D13)', () async {
    final j = memoryJournalRepository();
    final repo = _repo(j, [_rice, _pork, _food('usda:bread', 'Bánh mì', 9, folateUnseparated: true)]);
    HomeRecipeInput recipe(String name, List<String> refs) => HomeRecipeInput(
      name: name,
      servings: 1,
      items: [for (final r in refs) HomeRecipeItem(foodRef: r, nameSnapshot: r, grams: 50)],
    );
    final plain = _ok(await repo.saveHomeRecipe(recipe('Cơm thịt', ['usda:rice', 'usda:pork'])));
    final toast = _ok(await repo.saveHomeRecipe(recipe('Bánh mì kẹp', ['usda:bread', 'usda:pork', 'usda:bread'])));

    Future<int> count(Set<String> refs) async => _ok(await repo.countFolicAcidUnseparated(refs));
    expect(await count({}), 0);
    expect(await count({'usda:rice', 'home:$plain'}), 0);
    expect(await count({'usda:bread'}), 1);
    expect(await count({'usda:rice', 'usda:bread', 'home:$plain', 'home:$toast'}), 2);
    expect(await count({'custom:1'}), 0);
    expect(await count({'usda:khong-con', 'home:999'}), 0, reason: 'món không còn trong thư viện');

    final broken = JournalFoodRepository(db: MemoryJournalDbService(j), library: FoodLibraryService(), pack: testPack);
    expect(await broken.countFolicAcidUnseparated({'usda:bread'}), isA<Err<int>>());
    expect(_ok(await broken.countFolicAcidUnseparated({'custom:1'})), 0, reason: 'không cần thư viện');
  });

  test('lưu, tìm theo tên không dấu, đọc thành món ước tính', () async {
    final j = memoryJournalRepository();
    final repo = _repo(j, [_rice, _pork]);
    final id = _ok(await repo.saveHomeRecipe(_input));
    final found = _ok(await repo.homeRecipes('com rang'));
    expect(found.map((r) => r.id), [id]);
    final home = _ok(await repo.homeRecipeFood(found.single));
    expect(home.missing, isEmpty);
    expect(home.food!.id, 'home:$id');
    expect(home.food!.isEstimate, isTrue);
    expect(home.food!.portions.single.grams, 150);
  });

  test('nguyên liệu không còn trong thư viện: không ghi được, báo tên lúc thêm', () async {
    final j = memoryJournalRepository();
    final repo = _repo(j, [_rice]);
    final id = _ok(await repo.saveHomeRecipe(_input));
    final recipe = _ok(await repo.homeRecipes('')).singleWhere((r) => r.id == id);
    final home = _ok(await repo.homeRecipeFood(recipe));
    expect(home.food, isNull);
    expect(home.missing, ['Thịt lợn']);
  });

  test('ghi một phần đi đường món thư viện; sửa món không đổi lần ghi cũ', () async {
    final j = memoryJournalRepository();
    final repo = _repo(j, [_rice, _pork]);
    final id = _ok(await repo.saveHomeRecipe(_input));
    final recipe = _ok(await repo.homeRecipes('')).single;
    final food = _ok(await repo.homeRecipeFood(recipe)).food!;
    final at = DateTime(2026, 12, 12, 12);
    _ok(
      await repo.recordLibraryFood(
        food: food,
        portionUnit: homeServingLabel,
        portionQty: 1,
        grams: 150,
        meal: Meal.lunch,
        at: at,
      ),
    );
    // Một phần: (200 × 7 + 100 × 20) / 100 / 2 = 17 g đạm.
    final logged = (await j.foodsOn('2026-12-12')).single;
    expect(logged.foodRef, 'home:$id');
    expect(_protein(logged), closeTo(17, 1e-9));

    _ok(
      await repo.saveHomeRecipe(
        const HomeRecipeInput(
          name: 'Cơm rang',
          servings: 1,
          items: [HomeRecipeItem(foodRef: 'usda:pork', nameSnapshot: 'Thịt lợn', grams: 300)],
        ),
        id: id,
      ),
    );
    final edited = _ok(await repo.homeRecipeFood(_ok(await repo.homeRecipes('')).single)).food!;
    expect(edited.portions.single.grams, 300);
    expect(_protein((await j.foodsOn('2026-12-12')).single), closeTo(17, 1e-9));
  });

  test('bỏ lưu: món ẩn khỏi danh sách, lần ghi cũ giữ nguyên', () async {
    final j = memoryJournalRepository();
    final repo = _repo(j, [_rice, _pork]);
    final id = _ok(await repo.saveHomeRecipe(_input));
    _ok(await repo.archiveHomeRecipe(id));
    expect(_ok(await repo.homeRecipes('')), isEmpty);
    expect(await j.homeRecipeById(id), isNotNull);
  });
}
