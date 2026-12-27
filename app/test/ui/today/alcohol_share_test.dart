// Ngày có rượu, bia (đặc tả và thiết kế ruou-bia-nang-luong): cồn của món thư viện, món nhà nấu vào tổng năng lượng khi
// tính tỷ lệ đạm, béo, carb; phần "Cồn" ở thẻ Năng lượng; ngày chỉ có món không có đạm, béo, carb.
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show Meal, OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/home_recipe_food.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/today/widgets/macro_table.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

const _beer = 'usda:2710616';
const _nonAlcoholicBeer = 'usda:2710610';
const _redWine = 'usda:2710688';
const _whiskey = 'usda:2710700';
const _distilledWithTraceCarb = 'usda:171919';
const _water = 'usda:2710706';

const _within = 'Trong khoảng khuyến nghị';
const _withinAlcohol = 'Đạm, béo, carb trong khoảng khuyến nghị';
const _noMacros = 'Món đã ghi không có đạm, béo, carb.';

late SqliteFoodLibraryRepository _lib;

Future<AppBootstrap> _state({bool hideCalories = false}) async {
  final repo = memoryJournalRepository();
  await repo.saveProfile(_profile);
  await repo.saveHideCalories(hideCalories);
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo, foodLibrary: _lib);
  addTearDown(state.dispose);
  await state.start();
  return state;
}

/// Thức ăn 1.800 kcal, [protein], [fat], [carb] là phần trăm năng lượng.
Future<void> _food1800(AppBootstrap state, {required double protein, required double fat, required double carb}) =>
    state.addItem(
      IntakeItem(
        label: 'Cơm trưa',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {
          'energyKcal': 1800,
          'protein': 18 * protein / 4,
          'fat': 18 * fat / 9,
          'carbohydrate': 18 * carb / 4,
        },
      ),
    );

Future<void> _log(AppBootstrap state, FoodDetail food, double grams) async {
  await state.foodRepository
      .recordLibraryFood(
        food: food,
        portionUnit: 'g',
        portionQty: grams,
        grams: grams,
        meal: Meal.dinner,
        at: state.atNow(),
      )
      .ok;
}

Future<void> _drink(AppBootstrap state, String foodRef, double grams) async =>
    _log(state, (await _lib.getById(foodRef))!, grams);

/// Ngày trong thiết kế: thức ăn 18/27/55% và ba lon bia 330 g; cả ba chất trong khoảng.
Future<AppBootstrap> _beerDay({bool hideCalories = false}) async {
  final state = await _state(hideCalories: hideCalories);
  await _food1800(state, protein: 18, fat: 27, carb: 55);
  await _drink(state, _beer, 990);
  return state;
}

/// Thức ăn 15/37/48% và hai ly vang đỏ: béo trong khoảng, carb thấp hơn khoảng.
Future<AppBootstrap> _wineDay() async {
  final state = await _state();
  await _food1800(state, protein: 15, fat: 37, carb: 48);
  await _drink(state, _redWine, 300);
  return state;
}

Finder _inTable(Finder f) => find.descendant(of: find.byType(MacroTable), matching: f);

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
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

  group('số của ngày, lấy cồn từ thư viện thật', () {
    test('ba lon bia: đạm 15%, béo 22%, carb 51%, cồn 12%; calo vẫn là số USDA', () async {
      final r = (await (await _beerDay()).report())!;
      expect([for (final m in r.macros) m.percentEnergy!.round()], [15, 22, 51]);
      expect(r.alcoholPercentEnergy!.round(), 12);
      expect(r.energyInKcal, closeTo(1800 + 43 * 9.9, 1e-6));
    });

    test('món nhà nấu có rượu vang: cồn cộng theo gam nguyên liệu, như calo', () async {
      final state = await _state();
      final stew = buildHomeRecipeFood(
        foodRef: 'home:1',
        name: 'Bò sốt vang',
        servings: 1,
        ingredients: [
          (food: (await _lib.getById(_redWine))!, grams: 100),
          (food: (await _lib.getById('usda:2708403'))!, grams: 100),
        ],
      );
      await _log(state, stew, 200);
      final foods = await state.todayFoods();
      final alcohol = foods.single.lines.fold(0.0, (s, l) => s + (l.amounts['alcohol'] ?? 0));
      expect(alcohol, closeTo(10.6, 1e-6));
      final r = (await state.report())!;
      expect(r.alcoholPercentEnergy, greaterThan(30));
      expect(r.macros.fold(r.alcoholPercentEnergy!, (a, m) => a + m.percentEnergy!), closeTo(100, 1e-9));
    });
  });

  testWidgets('có cồn, cả ba trong khoảng: chú thích có Cồn, dòng tóm tắt nêu rõ đạm, béo, carb; mở bảng thì dòng Cồn '
      'không có khoảng hay biểu tượng', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final semantics = tester.ensureSemantics();
    final state = await _beerDay();
    await pumpApp(tester, state, testTodayScreen(state));

    for (final legend in ['Đạm 15%', 'Béo 22%', 'Carb 51%', 'Cồn 12%']) {
      expect(find.text(legend), findsOneWidget, reason: legend);
    }
    expect(find.text(_withinAlcohol), findsOneWidget);
    expect(find.text(_within), findsNothing, reason: 'dưới "Cồn 12%" câu này dễ hiểu là cồn cũng đạt');
    expect(find.bySemanticsLabel(RegExp('Năng lượng đến từ: đạm 15%, béo 22%, carb 51%, cồn 12%')), findsOneWidget);
    final bar = tester.widget<MacroShareBar>(find.byType(MacroShareBar));
    expect(bar.segments, hasLength(4));
    expect(bar.segments.last.pattern, BarPattern.ticks);
    expect(bar.segments.fold(0.0, (a, s) => a + s.fraction), closeTo(1, 1e-9));

    await _tapVisible(tester, find.text(_withinAlcohol));
    expect(_inTable(find.text('Cồn')), findsOneWidget);
    expect(_inTable(find.text('12%')), findsOneWidget);
    expect(_inTable(find.byIcon(AppIcons.checkCircle)), findsNWidgets(3), reason: 'chỉ ba chất có trạng thái');
    expect(_inTable(find.textContaining('–')), findsNWidgets(3), reason: 'chỉ ba chất có khoảng khuyến nghị');
    expect(
      find.bySemanticsLabel(RegExp(r'Carb 51%, khoảng khuyến nghị 45 đến 65%, Trong khoảng\nCồn 12%$')),
      findsOneWidget,
    );
    expect(find.textContaining('Cảnh báo hôm nay'), findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('có chất ngoài khoảng: bảng đầy đủ có dòng Cồn dưới Carb', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final state = await _wineDay();
    await pumpApp(tester, state, testTodayScreen(state));

    expect(find.text(_withinAlcohol), findsNothing);
    for (final pct in ['13%', '32%', '44%', '11%']) {
      expect(_inTable(find.text(pct)), findsOneWidget, reason: pct);
    }
    expect(_inTable(find.byIcon(AppIcons.checkCircle)), findsNWidgets(2), reason: 'đạm và béo');
    expect(_inTable(find.byIcon(AppIcons.arrowUp)), findsNothing, reason: 'béo không còn bị báo cao hơn');
    final carb = tester.getTopLeft(_inTable(find.text('Carb'))).dy;
    final alcohol = tester.getTopLeft(_inTable(find.text('Cồn'))).dy;
    final fiber = tester.getTopLeft(_inTable(find.text('Chất xơ'))).dy;
    expect(carb < alcohol && alcohol < fiber, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('không có cồn, hoặc cồn làm tròn ra 0%: thẻ như trước', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    final semantics = tester.ensureSemantics();
    final state = await _state();
    await _food1800(state, protein: 18, fat: 27, carb: 55);
    await pumpApp(tester, state, testTodayScreen(state));
    void expectPlain(String reason) {
      expect(find.textContaining('Cồn'), findsNothing, reason: reason);
      expect(find.text(_within), findsOneWidget, reason: reason);
      expect(tester.widget<MacroShareBar>(find.byType(MacroShareBar)).segments, hasLength(3), reason: reason);
      expect(find.bySemanticsLabel(RegExp(r'Năng lượng đến từ: đạm \d+%, béo \d+%, carb \d+%($|\n)')), findsOneWidget);
    }

    expectPlain('không có cồn');
    await _drink(state, _nonAlcoholicBeer, 330);
    await tester.pumpAndSettle();
    expect((await state.report())!.alcoholPercentEnergy, inExclusiveRange(0, 0.5), reason: 'cồn vẫn vào tổng');
    expectPlain('một lon bia không cồn');
    semantics.dispose();
  });

  testWidgets('ngày chỉ có nước lọc hoặc rượu mạnh: một câu, không có thanh, bảng hay so với khoảng', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 4000));
    for (final (name, ref) in [
      ('nước lọc', _water),
      ('rượu mạnh', _whiskey),
      ('rượu mạnh có vết carb', _distilledWithTraceCarb),
    ]) {
      final state = await _state();
      await _drink(state, ref, 50);
      await pumpApp(tester, state, testTodayScreen(state));
      expect(find.text(_noMacros), findsOneWidget, reason: name);
      expect(find.byType(MacroShareBar), findsNothing, reason: name);
      expect(find.byType(MacroTable), findsNothing, reason: name);
      expect(find.textContaining('Chưa ghi bữa ăn nào'), findsNothing, reason: name);
      // Uống thêm bột chất xơ: chỉ thêm dòng chất xơ.
      await state.recordDose('Bột chất xơ', const [
        IntakeLine(nutrientId: 'fiber', source: IntakeSource.supplement, amounts: {'fiber': 5}),
      ]);
      await tester.pumpAndSettle();
      expect(find.text(_noMacros), findsOneWidget, reason: name);
      expect(_inTable(find.text('Chất xơ')), findsOneWidget, reason: name);
      expect(_inTable(find.text('Đạm')), findsNothing, reason: name);
      expect(tester.takeException(), isNull, reason: name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('chữ 200% ở 360 dp: có dòng Cồn, không tràn, trợ năng đạt; ẩn số calo vẫn có tỷ lệ Cồn', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 8000));
    final semantics = tester.ensureSemantics();
    final state = await _beerDay(hideCalories: true);
    await pumpApp(tester, state, testTodayScreen(state), textScale: 2);
    expect(find.text('Cồn 12%'), findsOneWidget);
    expect(find.textContaining('kcal'), findsNothing);
    expect(tester.takeException(), isNull);

    await _tapVisible(tester, find.text(_withinAlcohol));
    expect(find.bySemanticsLabel(RegExp(r'(^|\n)Cồn 12%($|\n)')), findsOneWidget);
    expect(_inTable(find.textContaining('Khuyến nghị')), findsNWidgets(3), reason: 'dòng Cồn không có dòng khoảng');
    expect(tester.takeException(), isNull);
    await expectA11yGuidelines(tester);
    semantics.dispose();
  });

  testWidgets('360 dp, chữ thường: bảng có dòng Cồn không tràn', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 4000));
    final state = await _wineDay();
    await pumpApp(tester, state, testTodayScreen(state));
    expect(_inTable(find.text('Cồn')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectA11yGuidelines(tester);
  });
}
