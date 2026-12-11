// Món nhà nấu (đặc tả và thiết kế home-recipes): màn Ghi món có nhóm "Món nhà nấu", món thiếu nguyên liệu mời sửa,
// bỏ lưu; màn Tạo món kiểm tên, xem trước một phần, ẩn năng lượng khi người dùng chọn ẩn.
import 'package:food_library/food_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/home_recipe_food.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/home_recipe_view_model.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/food/widgets/home_recipe_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _noon = DateTime(2026, 12, 12, 12);

const _profile = Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55);

HomeRecipe _home(int id, String name, {double servings = 2}) => HomeRecipe(
  id: id,
  name: name,
  servings: servings,
  createdAt: _noon,
  updatedAt: _noon,
  archived: false,
  items: const [HomeRecipeItem(foodRef: 'usda:rice', nameSnapshot: 'Gạo', grams: 200)],
);

const _rice = FoodDetail(
  id: 'usda:rice',
  kind: FoodKind.usdaSr,
  nameVi: 'Gạo',
  isEstimate: false,
  addedSugarKnown: true,
  niacinFortifiedUnseparated: false,
  folateUnseparated: false,
  defaultPortionId: 'g',
  portions: [FoodPortion(id: 'g', labelVi: 'g', grams: 1)],
  nutrientsPer100g: [
    FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 360, unit: 'kcal'),
    FoodNutrientPer100g(nutrientId: 'protein', source: IntakeSource.food, amount: 7, unit: 'g'),
  ],
);

AddFoodViewModel _vm(FakeFoodRepository food) {
  final vm = AddFoodViewModel(
    food: food,
    settings: FakeSettingsRepository(SettingsData.empty),
    viewedDay: InMemoryViewedDayRepository(initialDay: _noon),
    journalDay: FakeJournalDayRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

HomeRecipeViewModel _editor(FakeFoodRepository food, {SettingsData settings = SettingsData.empty}) {
  final vm = HomeRecipeViewModel.create(food: food, settings: FakeSettingsRepository(settings), pack: testPack);
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  group('Ghi món', () {
    testWidgets('món nhà nấu đứng đầu "Món bạn đã lưu", có số phần và nhãn ước tính; bỏ lưu', (tester) async {
      final food = FakeFoodRepository()..homes = [_home(5, 'Canh chua')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      expect(find.text('Tạo món nhà nấu'), findsOneWidget);
      expect(find.text('Canh chua'), findsOneWidget);
      expect(find.text('2 phần'), findsOneWidget);

      await tester.tap(find.byTooltip('Tùy chọn'));
      await tester.pumpAndSettle();
      expect(find.text('Sửa món'), findsOneWidget);
      await tester.tap(find.text('Bỏ lưu món này'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ lưu'));
      await tester.pumpAndSettle();
      expect(food.calls, contains('archiveHome:5'));
    });

    testWidgets('tìm: nhóm "Món nhà nấu" rồi "Thư viện"', (tester) async {
      final food = FakeFoodRepository()
        ..homes = [_home(5, 'Canh chua')]
        ..libraryHits = const [
          FoodSummary(
            id: 'usda:rice',
            kind: FoodKind.usdaSr,
            nameVi: 'Gạo',
            isEstimate: false,
            addedSugarKnown: true,
            defaultPortionId: 'g',
            defaultPortionLabel: 'g',
            defaultPortionGrams: 1,
            energyKcalPer100g: 360,
          ),
        ];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await searchFor(tester, 'canh');
      final group = tester.getTopLeft(find.text('Món nhà nấu').last);
      final library = tester.getTopLeft(find.text('Thư viện').last);
      expect(group.dy, lessThan(library.dy));
      expect(find.text('Canh chua').hitTestable(), findsOneWidget);
    });

    testWidgets('món có nguyên liệu không còn trong thư viện: không ghi, mời sửa món', (tester) async {
      final h = _home(5, 'Canh chua');
      final food = FakeFoodRepository()
        ..homes = [h]
        ..homeFoods = {
          5: HomeRecipeFood(recipe: h, food: null, missing: const ['Gạo']),
        };
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await tester.tap(find.text('Canh chua'));
      await tester.pumpAndSettle();
      expect(find.text('Có nguyên liệu không còn trong thư viện: Gạo. Sửa món để ghi tiếp.'), findsOneWidget);
      expect(find.text('Sửa món'), findsOneWidget);
      expect(food.calls.where((c) => c.startsWith('record')), isEmpty);
    });
  });

  group('Tạo món nhà nấu', () {
    testWidgets('chưa có tên: bấm Lưu thì báo, không lưu; có tên thì lưu đủ nguyên liệu và số phần', (tester) async {
      final food = FakeFoodRepository();
      final vm = _editor(food)..addIngredient(_rice, 300);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      expect(find.text('Nguyên liệu (1)'), findsOneWidget);
      expect(find.text('300 g'), findsOneWidget);
      // Một phần (số phần mặc định 1) = 300 g.
      expect(find.text('Một phần (300 g)'), findsOneWidget);
      expect(find.text('Năng lượng'), findsOneWidget);

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập tên món.'), findsOneWidget);
      expect(food.savedHomes, isEmpty);

      await tester.enterText(find.byType(TextField).first, 'Cơm');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(food.savedHomes, hasLength(1));
      final (id, input) = food.savedHomes.single;
      expect(id, isNull);
      expect(input.name, 'Cơm');
      expect(input.servings, 1);
      expect(input.items.single.grams, 300);
    });

    testWidgets('người dùng ẩn năng lượng: xem trước không có dòng năng lượng', (tester) async {
      final vm = _editor(FakeFoodRepository(), settings: const SettingsData(profile: _profile, hideCalories: true))
        ..addIngredient(_rice, 100);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      expect(find.text('Một phần (100 g)'), findsOneWidget);
      expect(find.text('Năng lượng'), findsNothing);
    });

    test('số phần ngoài 0,5–50 thì không lưu được; lượng nguyên liệu từ 1 g', () {
      final vm = _editor(FakeFoodRepository())
        ..setName('Cơm')
        ..addIngredient(_rice, 100);
      expect(vm.canSave, isTrue);
      vm.setServingsText('0,4');
      expect(vm.canSave, isFalse);
      vm.setServingsText('50');
      expect(vm.canSave, isTrue);
      vm.setServingsText('51');
      expect(vm.canSave, isFalse);
      expect(HomeRecipeViewModel.gramsValid(0.5), isFalse);
      expect(HomeRecipeViewModel.gramsValid(homeRecipeMaxGrams + 1), isFalse);
    });
  });
}
