// Món nhà nấu có nguyên liệu mà nguồn thiếu số (kiểm toán 24/12/2026, D10; đặc tả home-recipes, "Nguyên liệu thiếu số"):
// giữ phần đã biết và ghi "ít nhất", không coi phần thiếu là 0, từ màn tạo món tới nhật ký, Hôm nay và báo cáo.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/domain/home_recipe_food.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/diary/widgets/diary_screen.dart';
import 'package:wholewell/ui/food/view_models/home_recipe_view_model.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/food/widgets/home_recipe_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

/// Cơm trắng: 129 kcal/100 g, đủ số.
const _rice = 'usda:2708403';

/// Dầu đậu phộng, bản ghi cũ: nguồn chỉ có số béo (93,4 g/100 g), không có năng lượng, đạm, bột đường.
const _oldOil = 'usda:1750348';

/// Dầu đậu phộng, bản ghi đủ số: 900 kcal/100 g.
const _fullOil = 'usda:2710187';

late SqliteFoodLibraryRepository _lib;

Future<FoodDetail> _food(String id) async => (await _lib.getById(id))!;

/// 100 g cơm và 10 g [oil], chia [servings] phần.
Future<FoodDetail> _friedRice(String oil, {double servings = 1}) async => buildHomeRecipeFood(
  foodRef: 'home:1',
  name: 'Cơm chiên',
  servings: servings,
  ingredients: [(food: await _food(_rice), grams: 100), (food: await _food(oil), grams: 10)],
);

Future<AppBootstrap> _state({bool hideCalories = false}) async {
  final state = testApp(foodLibrary: _lib);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  await state.setHideCalories(hideCalories);
  addTearDown(state.dispose);
  return state;
}

/// Lưu món nhà nấu bằng [oil] rồi ghi một phần vào bữa trưa lúc [at]; trả lần ghi đọc lại từ nhật ký.
Future<FoodEntry> _cookAndEat(AppBootstrap state, String oil, {DateTime? at}) async {
  final repo = state.foodRepository;
  await repo
      .saveHomeRecipe(
        HomeRecipeInput(
          name: 'Cơm chiên',
          servings: 1,
          items: [
            const HomeRecipeItem(foodRef: _rice, nameSnapshot: 'Cơm', grams: 100),
            HomeRecipeItem(foodRef: oil, nameSnapshot: 'Dầu đậu phộng', grams: 10),
          ],
        ),
      )
      .ok;
  final recipe = (await repo.homeRecipes('').ok).first;
  final built = await repo.homeRecipeFood(recipe).ok;
  expect(built.missing, isEmpty);
  final fb = await repo
      .recordLibraryFood(
        food: built.food!,
        portionUnit: homeServingLabel,
        portionQty: 1,
        grams: 110,
        meal: Meal.lunch,
        at: at ?? state.atNow(),
      )
      .ok;
  return (await state.journal.foodById(fb.savedFoodId!))!;
}

HomeRecipeViewModel _editor(List<(FoodDetail, double)> ingredients, {bool hideCalories = false}) {
  final vm = HomeRecipeViewModel.create(
    food: FakeFoodRepository(),
    settings: FakeSettingsRepository(SettingsData(profile: _profile, hideCalories: hideCalories)),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  for (final (food, grams) in ingredients) {
    vm.addIngredient(food, grams);
  }
  return vm;
}

void main() {
  // Mở lại cho từng test: đóng app (dispose) cũng đóng thư viện.
  setUp(() async {
    _lib = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: 'assets/food_library.db',
      expectedSha256: 'test',
      alreadyVerified: true,
    );
  });
  tearDown(() => _lib.close());

  group('thư viện thật', () {
    test('100 g cơm và 10 g dầu: thiếu số thì "ít nhất 129 kcal", đủ số thì 219 kcal', () async {
      FoodPortionPreview preview(FoodDetail food) =>
          LabelFoodBuilder.previewFromLines(computeFoodIntakeLines(food, 110, pack: testPack), sugarKnown: true);

      final old = preview(await _friedRice(_oldOil));
      expect(old.kcal, closeTo(129, 1e-6));
      expect(old.fat, closeTo(0.28 + 9.34, 1e-6));
      expect(old.partial, {'energyKcal', 'protein', 'carbohydrate'});

      final full = preview(await _friedRice(_fullOil));
      expect(full.kcal, closeTo(219, 1e-6));
      expect(full.fat, closeTo(0.28 + 10, 1e-6));
      expect(full.partial, isEmpty);
    });

    test('nhật ký kết luận đủ số hay thiếu số giống thư viện, cho mọi món có tên tiếng Việt', () async {
      final named = jsonDecode(File('../tools/data/vi_food_names.json').readAsStringSync()) as List<Object?>;
      final missing = <String>[];
      for (final entry in named) {
        final food = await _food('usda:${(entry! as Map<String, Object?>)['fdcId']}');
        final lines = computeFoodIntakeLines(food, 100, pack: testPack);
        for (final key in mainFoodAmounts) {
          expect(foodAmountKnown(lines, key, fromLabel: false), food.knows(key), reason: '${food.id} $key');
        }
        if (!food.knows('energyKcal')) missing.add(food.id);
      }
      // Các bản ghi cũ không có số năng lượng còn giữ tên cho món nhà nấu đã lưu.
      expect(missing, containsAll([_oldOil, 'usda:748608', 'usda:2727585']));
      expect(missing, isNot(contains(_fullOil)));
    });
  });

  group('ghi vào nhật ký', () {
    test('lưu rồi đọc lại, sửa khẩu phần, ghi lại món và cả bữa đều giữ "chỉ là phần đã biết"', () async {
      final state = await _state();
      final entry = await _cookAndEat(state, _oldOil);
      expect(entry.energyKcal, closeTo(129, 1e-6));
      expect((entry.energyKnown, entry.macrosKnown), (false, false));

      final repo = state.foodRepository;
      final again = await repo.logRecentFood(entry, meal: Meal.dinner, at: state.atNow()).ok;
      expect((await state.journal.foodById(again.savedFoodId!))!.energyKnown, isFalse);
      await repo.logMealAgain([entry], meal: Meal.snack, at: state.atNow()).ok;
      final foods = await state.todayFoods();
      expect(foods, hasLength(3));
      expect(foods.every((f) => !f.energyKnown && !f.macrosKnown), isTrue);

      await repo.updateLoggedFood(entry, newQty: 2, newMeal: Meal.lunch, newAt: entry.at).ok;
      final doubled = (await state.journal.foodById(entry.id))!;
      expect(doubled.energyKcal, closeTo(258, 1e-6));
      expect((doubled.energyKnown, doubled.macrosKnown), (false, false));
    });

    test('báo cáo ngày đếm món thiếu số, không đánh giá tỷ lệ; món đủ số thì như thường', () async {
      final partial = await _state();
      await _cookAndEat(partial, _oldOil);
      final r = (await partial.report())!;
      expect(r.energyInKcal, closeTo(129, 1e-6));
      expect((r.foodsMissingEnergy, r.foodsMissingMacros), (1, 1));
      expect(r.macroRatioNotComputed, NotComputedReason.incompleteMacroData);

      final full = await _state();
      await _cookAndEat(full, _fullOil);
      final ok = (await full.report())!;
      expect(ok.energyInKcal, closeTo(219, 1e-6));
      expect((ok.foodsMissingEnergy, ok.foodsMissingMacros), (0, 0));
      expect(ok.macroRatioNotComputed, isNull);
    });
  });

  group('màn hình', () {
    const partialNote = 'Có nguyên liệu chưa đủ số, nên số thật có thể cao hơn.';
    // Phần "ít nhất …" dùng dấu cách không ngắt để không bị cắt giữa số và đơn vị.
    const macros = 'Đạm ít\u00A0nhất\u00A02,67\u00A0g · Béo 9,62 g · Carb ít\u00A0nhất\u00A028\u00A0g';

    testWidgets('Tạo món: nguyên liệu ghi rõ thiếu số nào, một phần ghi "ít nhất"', (tester) async {
      usePhoneViewport(tester, size: const Size(360, 1600));
      final rice = await _food(_rice);
      final vm = _editor([(rice, 100), (await _food(_oldOil), 10)]);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      expect(find.text('Chưa có số năng lượng, đạm, carb'), findsOneWidget);
      expect(find.text('ít nhất 129 kcal'), findsOneWidget);
      expect(find.text('ít nhất 2,67 g'), findsOneWidget);
      expect(find.text('9,62 g'), findsOneWidget);
      expect(find.text('ít nhất 28 g'), findsOneWidget);
      expect(find.text(partialNote), findsOneWidget);
      await expectA11yGuidelines(tester);

      final full = _editor([(rice, 100), (await _food(_fullOil), 10)]);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: full));
      expect(find.text('219 kcal'), findsOneWidget);
      expect(find.textContaining('ít nhất'), findsNothing);
      expect(find.textContaining('Chưa có số'), findsNothing);
      expect(find.text(partialNote), findsNothing);
    });

    testWidgets('Tạo món khi ẩn số calo: không nhắc năng lượng; chỉ thiếu năng lượng thì không ghi gì', (tester) async {
      usePhoneViewport(tester, size: const Size(360, 1600));
      final rice = await _food(_rice);
      final vm = _editor([(rice, 100), (await _food(_oldOil), 10)], hideCalories: true);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      expect(find.text('Chưa có số đạm, carb'), findsOneWidget);
      expect(find.textContaining('ăng lượng'), findsNothing);
      expect(find.textContaining('kcal'), findsNothing);
      expect(find.text(partialNote), findsOneWidget);

      const energyOnly = FoodDetail(
        id: 'usda:x',
        kind: FoodKind.usdaFoundation,
        nameVi: 'Rau X',
        isEstimate: false,
        addedSugarKnown: true,
        niacinFortifiedUnseparated: false,
        folateUnseparated: false,
        portions: [],
        nutrientsPer100g: [
          FoodNutrientPer100g(nutrientId: 'protein', source: IntakeSource.food, amount: 1, unit: 'g'),
          FoodNutrientPer100g(nutrientId: 'fat', source: IntakeSource.food, amount: 0, unit: 'g'),
          FoodNutrientPer100g(nutrientId: 'carbohydrate', source: IntakeSource.food, amount: 4, unit: 'g'),
        ],
      );
      final only = _editor([(rice, 100), (energyOnly, 10)], hideCalories: true);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: only));
      expect(find.text('Rau X'), findsOneWidget);
      expect(find.textContaining('Chưa có số'), findsNothing);
      expect(find.textContaining('ít nhất'), findsNothing);
      expect(find.text(partialNote), findsNothing);
    });

    testWidgets('Tạo món với chữ 200%: số xuống dưới tên, dòng "Chưa có số" không bị cắt', (tester) async {
      usePhoneViewport(tester, size: const Size(360, 3200));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final vm = _editor([(await _food(_rice), 100), (await _food(_oldOil), 10)]);
      await pumpScreen(tester, HomeRecipeScreen(viewModel: vm));
      expect(tester.takeException(), isNull);
      final label = tester.getRect(find.text('Năng lượng'));
      final value = tester.getRect(find.text('ít nhất 129 kcal'));
      expect(value.top, greaterThanOrEqualTo(label.bottom));
      expect(value.left, label.left);
      expect(tester.widget<Text>(find.text('Chưa có số năng lượng, đạm, carb')).maxLines, isNull);
    });

    testWidgets('Khẩu phần: "Ít nhất 129 kcal" và câu giải thích; ẩn số calo thì chỉ còn đạm, béo, carb', (
      tester,
    ) async {
      final food = await _friedRice(_oldOil);
      final state = await _state();
      await pumpApp(
        tester,
        state,
        testPortionScreen(state, food: food, initialMeal: Meal.lunch, initialAt: state.atNow()),
      );
      expect(find.text('Ít nhất 129 kcal'), findsOneWidget);
      expect(find.text(macros), findsOneWidget);
      expect(find.text(partialNote), findsOneWidget);
      expect(find.textContaining('Khoảng'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      final hidden = await _state(hideCalories: true);
      await pumpApp(
        tester,
        hidden,
        testPortionScreen(hidden, food: food, initialMeal: Meal.lunch, initialAt: hidden.atNow()),
      );
      expect(find.textContaining('kcal'), findsNothing);
      expect(find.text(macros), findsOneWidget);
      expect(find.text(partialNote), findsOneWidget);
    });

    testWidgets('Sửa món đã ghi: "Ít nhất …", nhân theo số phần mới', (tester) async {
      final state = await _state();
      final entry = await _cookAndEat(state, _oldOil);
      await pumpApp(tester, state, testEditFoodScreen(state, entry));
      expect(find.text('Ít nhất 129 kcal'), findsOneWidget);
      expect(find.textContaining('không còn trong thư viện'), findsNothing);
      await tester.tap(find.byIcon(AppIcons.add));
      await tester.pumpAndSettle();
      expect(find.text('Ít nhất 194 kcal'), findsOneWidget);
    });

    testWidgets('Nhật ký, Hôm nay: dòng món ghi "ít nhất"; món nguồn không có số năng lượng thì không ghi 0 kcal', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await _cookAndEat(state, _oldOil);
      await state.foodRepository
          .recordLibraryFood(
            food: await _food(_oldOil),
            portionUnit: 'Gram',
            portionQty: 10,
            grams: 10,
            meal: Meal.lunch,
            at: state.atNow(),
          )
          .ok;
      await pumpApp(tester, state, Scaffold(body: DiaryScreen(viewModel: testDiaryViewModel(state))));
      expect(find.text('ít nhất 129 kcal'), findsOneWidget);
      expect(find.textContaining('kcal'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.text('Có 2 món chưa rõ hết năng lượng, số thật có thể cao hơn.'), findsOneWidget);
      expect(find.text('Chưa đánh giá tỷ lệ: 2 món chưa rõ hết đạm, béo, carb.'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('Ghi món (chữ ${scale.round() * 100}%): "Gần đây" và "Ghi lại bữa" ghi "ít nhất"', (tester) async {
        usePhoneViewport(tester, size: const Size(360, 3200));
        final state = await _state();
        final now = clock.now();
        await _cookAndEat(state, _oldOil, at: DateTime(now.year, now.month, now.day - 1, 12));
        await pumpApp(tester, state, AddFoodScreen(viewModel: testAddFoodViewModel(state)), textScale: scale);
        await tester.tap(find.widgetWithText(PillChip, 'Trưa'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final name in ['Cơm chiên · 1 phần', 'Ghi lại 1 món bữa trưa hôm qua']) {
          final row = find.widgetWithText(ListTile, name);
          final title = tester.getRect(find.descendant(of: row, matching: find.text(name)));
          final text = scale == 1 ? 'ít nhất\n129 kcal' : 'ít nhất 129 kcal';
          final amount = tester.getRect(find.descendant(of: row, matching: find.text(text)));
          // Cuối dòng thì "ít nhất" nằm riêng một hàng; chữ lớn thì calo xuống dưới tên. Cả hai để tên không bị bóp.
          if (scale == 1) {
            expect(amount.left, greaterThanOrEqualTo(title.right), reason: name);
          } else {
            expect(amount.top, greaterThanOrEqualTo(title.bottom), reason: name);
            expect(amount.left, title.left, reason: name);
          }
        }
      });
    }
  });
}
