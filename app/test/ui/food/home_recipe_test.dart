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
      expect(food.calls, contains('archiveHome:5'));
      expect(find.text('Đã bỏ lưu “Canh chua”.'), findsOneWidget);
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
          5: const HomeRecipeFood(food: null, missing: ['Gạo']),
        };
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await tester.tap(find.text('Canh chua'));
      await tester.pumpAndSettle();
      expect(find.text('Có nguyên liệu không còn trong thư viện: Gạo. Sửa món để ghi tiếp.'), findsOneWidget);
      expect(find.text('Sửa món'), findsOneWidget);
      expect(food.calls.where((c) => c.startsWith('record')), isEmpty);
    });
  });

  group('Tìm nguyên liệu: thêm nhiều một lượt (bot-thao-tac-thua, mục C)', () {
    FoodDetail detail(String id, String name) => FoodDetail(
      id: id,
      kind: FoodKind.usdaSr,
      nameVi: name,
      isEstimate: false,
      addedSugarKnown: true,
      niacinFortifiedUnseparated: false,
      folateUnseparated: false,
      defaultPortionId: 'g',
      portions: const [],
      nutrientsPer100g: const [
        FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 100, unit: 'kcal'),
      ],
    );
    FoodSummary summary(FoodDetail d) => FoodSummary(
      id: d.id,
      kind: d.kind,
      nameVi: d.nameVi,
      isEstimate: false,
      addedSugarKnown: true,
      energyKcalPer100g: 100,
    );
    final foods = [
      detail('usda:pork', 'Thịt ba chỉ'),
      detail('usda:egg', 'Trứng gà'),
      detail('usda:sauce', 'Nước mắm'),
    ];
    FakeFoodRepository library() => FakeFoodRepository()
      ..libraryHits = [for (final d in foods) summary(d)]
      ..details.addAll({for (final d in foods) d.id: d});

    Future<void> addOne(WidgetTester tester, String name, String grams) async {
      await searchFor(tester, name);
      await tester.tap(find.descendant(of: find.byType(ListView), matching: find.text(name)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, grams);
      await tester.tap(find.widgetWithText(FilledButton, 'Thêm'));
      await tester.pumpAndSettle();
    }

    testWidgets('thêm 3 nguyên liệu liên tiếp không rời màn tìm; "Xong" về món với đủ 3 dòng đúng gam', (tester) async {
      final vm = _editor(library());
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      await tester.tap(find.text('Thêm nguyên liệu'));
      await tester.pumpAndSettle();
      expect(find.text('Xong'), findsNothing, reason: 'chưa thêm gì thì chưa có Xong');

      await addOne(tester, 'Thịt ba chỉ', '300');
      expect(find.byType(HomeRecipeScreen).hitTestable(), findsNothing, reason: 'vẫn ở màn tìm');
      expect(find.text('Đã thêm 1: Thịt ba chỉ'), findsOneWidget);
      expect(find.text('Xong'), findsOneWidget);
      final field = tester.widget<EditableText>(find.byType(EditableText).first);
      expect(field.controller.text, '', reason: 'chữ đã xóa để gõ tiếp');
      expect(field.focusNode.hasFocus, isTrue, reason: 'bàn phím giữ để gõ tiếp');

      await addOne(tester, 'Trứng gà', '100');
      await addOne(tester, 'Nước mắm', '15');
      expect(find.text('Đã thêm 3: Thịt ba chỉ, Trứng gà, Nước mắm'), findsOneWidget);

      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeRecipeScreen).hitTestable(), findsOneWidget);
      expect(find.text('Nguyên liệu (3)'), findsOneWidget);
      expect(
        [for (final r in vm.rows) (r.name, r.grams)],
        [('Thịt ba chỉ', 300.0), ('Trứng gà', 100.0), ('Nước mắm', 15.0)],
      );
    });

    testWidgets('quay lại sau khi thêm: giữ nguyên liệu đã thêm, không hỏi lại', (tester) async {
      final vm = _editor(library());
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      await tester.tap(find.text('Thêm nguyên liệu'));
      await tester.pumpAndSettle();
      await addOne(tester, 'Trứng gà', '50');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(HomeRecipeScreen).hitTestable(), findsOneWidget);
      expect(vm.rows.single.name, 'Trứng gà');
    });

    testWidgets('thêm nguyên liệu thứ 40 thì tự về món và báo "Tối đa 40 nguyên liệu."', (tester) async {
      final vm = _editor(library());
      for (var i = 0; i < 39; i++) {
        vm.addIngredient(_rice, 10);
      }
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      await tester.ensureVisible(find.text('Thêm nguyên liệu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm nguyên liệu'));
      await tester.pumpAndSettle();
      await addOne(tester, 'Nước mắm', '15');
      expect(find.byType(HomeRecipeScreen).hitTestable(), findsOneWidget);
      expect(vm.rows, hasLength(40));
      expect(find.text('Tối đa 40 nguyên liệu.'), findsOneWidget);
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

    testWidgets('đổi chỗ nguyên liệu bằng menu Chuyển lên, Chuyển xuống; lưu theo thứ tự mới', (tester) async {
      const egg = FoodDetail(
        id: 'usda:egg',
        kind: FoodKind.usdaSr,
        nameVi: 'Trứng',
        isEstimate: false,
        addedSugarKnown: true,
        niacinFortifiedUnseparated: false,
        folateUnseparated: false,
        defaultPortionId: 'g',
        portions: [FoodPortion(id: 'g', labelVi: 'g', grams: 1)],
        nutrientsPer100g: [],
      );
      final food = FakeFoodRepository();
      final vm = _editor(food)
        ..setName('Cơm trứng')
        ..addIngredient(_rice, 200)
        ..addIngredient(egg, 50);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      double top(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(top('Gạo'), lessThan(top('Trứng')));

      // Dòng đầu: không có Chuyển lên.
      await tester.tap(find.byTooltip('Tùy chọn').first);
      await tester.pumpAndSettle();
      expect(find.text('Chuyển lên'), findsNothing);
      expect(find.text('Chuyển xuống'), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      // Dòng cuối: không có Chuyển xuống; Chuyển lên đổi chỗ.
      await tester.tap(find.byTooltip('Tùy chọn').last);
      await tester.pumpAndSettle();
      expect(find.text('Chuyển xuống'), findsNothing);
      await tester.tap(find.text('Chuyển lên'));
      await tester.pumpAndSettle();
      expect(top('Trứng'), lessThan(top('Gạo')));
      expect(vm.hasChanges, isTrue);

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect([for (final i in food.savedHomes.single.$2.items) i.foodRef], ['usda:egg', 'usda:rice']);
    });

    test('move ra ngoài danh sách thì bỏ qua', () {
      final vm = _editor(FakeFoodRepository())..addIngredient(_rice, 100);
      var notified = 0;
      vm
        ..addListener(() => notified++)
        ..move(0, -1)
        ..move(0, 1);
      expect(notified, 0);
      expect(vm.rows.single.foodRef, 'usda:rice');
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
