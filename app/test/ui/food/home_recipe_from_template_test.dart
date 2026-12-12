// Chỉnh món Việt mẫu thành Món nhà nấu, nhân bản Món nhà nấu (đặc tả và thiết kế home-recipe-from-template).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/home_recipe_food.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/home_recipe_view_model.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/food/widgets/food_portion_screen.dart';
import 'package:wholewell/ui/food/widgets/home_recipe_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _noon = DateTime(2026, 12, 12, 12);

FoodDetail _food(String id, String name, {FoodKind kind = FoodKind.usdaSr, double grams = 100}) => FoodDetail(
  id: id,
  kind: kind,
  nameVi: name,
  isEstimate: kind == FoodKind.recipe,
  addedSugarKnown: true,
  niacinFortifiedUnseparated: false,
  folateUnseparated: false,
  defaultPortionId: 'p',
  portions: [FoodPortion(id: 'p', labelVi: 'Bát vừa', grams: grams)],
  nutrientsPer100g: const [
    FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 100, unit: 'kcal'),
    FoodNutrientPer100g(nutrientId: 'protein', source: IntakeSource.food, amount: 5, unit: 'g'),
  ],
);

final _pho = _food('recipe:pho-bo', 'Phở bò', kind: FoodKind.recipe, grams: 255);
final _noodle = _food('usda:1', 'Bánh phở');
final _beef = _food('usda:2', 'Thịt bò');

const _phoItems = [
  HomeRecipeItem(foodRef: 'usda:1', nameSnapshot: 'Bánh phở', grams: 180),
  HomeRecipeItem(foodRef: 'usda:2', nameSnapshot: 'Thịt bò', grams: 75),
];

FoodSummary _hit(FoodDetail f) => FoodSummary(
  id: f.id,
  kind: f.kind,
  nameVi: f.nameVi,
  isEstimate: f.isEstimate,
  addedSugarKnown: true,
  defaultPortionId: 'p',
  defaultPortionLabel: 'Bát vừa',
  defaultPortionGrams: f.portions.single.grams,
  energyKcalPer100g: 100,
);

FakeFoodRepository _repo() => FakeFoodRepository()
  ..details = {_pho.id: _pho, _noodle.id: _noodle, _beef.id: _beef}
  ..templateItems = _phoItems;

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

HomeRecipe _home(int id, String name, {double servings = 4, List<HomeRecipeItem> items = _phoItems}) => HomeRecipe(
  id: id,
  name: name,
  servings: servings,
  createdAt: _noon,
  updatedAt: _noon,
  archived: false,
  items: items,
);

Future<void> _openTemplate(WidgetTester tester, FakeFoodRepository food, FoodDetail item) async {
  food.libraryHits = [_hit(item)];
  await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
  await searchFor(tester, item.nameVi);
  await tester.tap(find.text(item.nameVi).hitTestable().last);
  await tester.pumpAndSettle();
}

String _nameField(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField).first).controller!.text;

void main() {
  group('Từ món mẫu', () {
    testWidgets(
      'món mẫu có dòng chỉnh; chạm thì mở Tạo món nhà nấu điền sẵn, không ghi; đóng không sửa thì không hỏi',
      (tester) async {
        final food = _repo();
        await _openTemplate(tester, food, _pho);
        expect(find.byType(FoodPortionScreen), findsOneWidget);
        await tester.ensureVisible(find.text('Chỉnh nguyên liệu cho nhà mình'));
        expect(find.text('Chép công thức sang Món nhà nấu để sửa gam.'), findsOneWidget);
        await tester.tap(find.text('Chỉnh nguyên liệu cho nhà mình'));
        await tester.pumpAndSettle();

        expect(find.byType(HomeRecipeScreen), findsOneWidget);
        expect(find.text('Tạo món nhà nấu'), findsOneWidget);
        expect(_nameField(tester), 'Phở bò nhà mình');
        expect(find.text('Nguyên liệu (2)'), findsOneWidget);
        expect(find.text('Bánh phở'), findsOneWidget);
        expect(find.text('180 g'), findsOneWidget);
        expect(find.text('75 g'), findsOneWidget);
        expect(find.text('Một phần (255 g)'), findsOneWidget, reason: 'chia 1 phần = khẩu phần mặc định của món mẫu');
        expect(food.calls, contains('template:recipe:pho-bo'));
        expect(food.calls.where((c) => c.startsWith('record')), isEmpty, reason: 'không ghi nhật ký');

        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byType(HomeRecipeScreen), findsNothing, reason: 'chưa sửa gì: đóng luôn, không hỏi');
        expect(food.savedHomes, isEmpty);
      },
    );

    testWidgets('lưu: tạo món mới đúng tên, nguyên liệu, gam, 1 phần', (tester) async {
      final food = _repo();
      await _openTemplate(tester, food, _pho);
      await tester.ensureVisible(find.text('Chỉnh nguyên liệu cho nhà mình'));
      await tester.tap(find.text('Chỉnh nguyên liệu cho nhà mình'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      final (id, input) = food.savedHomes.single;
      expect(id, isNull, reason: 'món mới');
      expect(input.name, 'Phở bò nhà mình');
      expect(input.servings, 1);
      expect(
        [for (final i in input.items) (i.foodRef, i.nameSnapshot, i.grams)],
        [('usda:1', 'Bánh phở', 180.0), ('usda:2', 'Thịt bò', 75.0)],
      );
    });

    testWidgets('món USDA thường: không có dòng chỉnh', (tester) async {
      await _openTemplate(tester, _repo(), _noodle);
      expect(find.byType(FoodPortionScreen), findsOneWidget);
      expect(find.text('Chỉnh nguyên liệu cho nhà mình', skipOffstage: false), findsNothing);
    });

    testWidgets('đọc nguyên liệu lỗi: báo, không mở màn tạo', (tester) async {
      final food = _repo()..templateError = Exception('hỏng');
      await _openTemplate(tester, food, _pho);
      await tester.ensureVisible(find.text('Chỉnh nguyên liệu cho nhà mình'));
      await tester.tap(find.text('Chỉnh nguyên liệu cho nhà mình'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeRecipeScreen), findsNothing);
      expect(find.textContaining('Chưa đọc được món này'), findsOneWidget);
    });
  });

  group('Nhân bản', () {
    testWidgets('⋮ Nhân bản: Tạo món điền sẵn "(bản sao)", cùng nguyên liệu và số phần; lưu ra món mới', (
      tester,
    ) async {
      final food = _repo()..homes = [_home(5, 'Canh chua nhà mình')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await tester.tap(find.byTooltip('Tùy chọn'));
      await tester.pumpAndSettle();
      expect(find.text('Nhân bản'), findsOneWidget);
      await tester.tap(find.text('Nhân bản'));
      await tester.pumpAndSettle();

      expect(find.text('Tạo món nhà nấu'), findsOneWidget);
      expect(_nameField(tester), 'Canh chua nhà mình (bản sao)');
      expect(find.text('Nguyên liệu (2)'), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      final (id, input) = food.savedHomes.single;
      expect(id, isNull, reason: 'món gốc không bị sửa');
      expect(input.name, 'Canh chua nhà mình (bản sao)');
      expect(input.servings, 4);
      expect(input.items.map((i) => i.grams), [180, 75]);
    });

    testWidgets('món gốc có nguyên liệu không còn trong thư viện: hiện như màn Sửa, không lưu được', (tester) async {
      final food = _repo()
        ..details['usda:2'] = null
        ..homes = [_home(5, 'Canh chua')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await tester.tap(find.byTooltip('Tùy chọn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhân bản'));
      await tester.pumpAndSettle();
      expect(find.text('Không còn trong thư viện'), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(food.savedHomes, isEmpty);
    });
  });

  test('ViewModel điền sẵn: chưa sửa thì không có thay đổi; đổi tên thì có', () async {
    final vm = HomeRecipeViewModel.prefilled(
      food: _repo(),
      settings: FakeSettingsRepository(SettingsData.empty),
      pack: testPack,
      name: 'Phở bò nhà mình',
      servings: 1,
      items: _phoItems,
    );
    addTearDown(vm.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(vm.isEdit, isFalse);
    expect(vm.loaded, isTrue);
    expect(vm.canSave, isTrue);
    expect(vm.hasChanges, isFalse);
    vm.setName('Phở bò');
    expect(vm.hasChanges, isTrue);
  });

  test(
    'thư viện thật: chép 34 món mẫu sang Món nhà nấu (chia 1 phần) ra cùng số với món mẫu ở khẩu phần mặc định',
    () async {
      final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
      final lib = await SqliteFoodLibraryRepository.openVerifiedPath(
        path: 'assets/food_library.db',
        expectedSha256: 'test',
        alreadyVerified: true,
      );
      addTearDown(lib.close);
      // Danh sách món mẫu lấy từ tệp công thức gốc (tools/data/vn_recipes.json).
      final recipes = jsonDecode(File('../tools/data/vn_recipes.json').readAsStringSync()) as List<Object?>;
      final all = [for (final r in recipes) 'recipe:${(r! as Map<String, Object?>)['slug']}'];
      expect(all, hasLength(34));
      for (final id in all) {
        final template = (await lib.getById(id))!;
        final grams = template.defaultPortion!.grams;
        final ingredients = [
          for (final i in await lib.recipeIngredients(id)) (food: (await lib.getById(i.foodRef))!, grams: i.grams),
        ];
        final home = buildHomeRecipeFood(foodRef: 'home:1', name: 'x', servings: 1, ingredients: ingredients);
        expect(home.addedSugarKnown, template.addedSugarKnown, reason: id);
        Map<String, double> sums(FoodDetail f) {
          final out = <String, double>{};
          for (final l in lib.computeLines(f, grams, pack: pack)) {
            final k = '${l.nutrientId}|${l.source}|${l.form}';
            out[k] = (out[k] ?? 0) + (l.amounts[l.nutrientId] ?? 0);
          }
          return out;
        }

        final want = sums(template);
        final got = sums(home);
        expect(want, isNotEmpty, reason: id);
        for (final k in {...want.keys, ...got.keys}) {
          if (k.startsWith('addedSugar|') && !template.addedSugarKnown) continue;
          final w = want[k] ?? 0;
          final g = got[k] ?? 0;
          expect((g - w).abs(), lessThanOrEqualTo(1e-3 + 1e-5 * w.abs()), reason: '$id $k: mẫu $w, nhà nấu $g');
        }
      }
    },
  );
}
