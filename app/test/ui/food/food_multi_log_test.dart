// Ghi nhiều món trong một bữa (đặc tả food-multi-log, thiết kế đã duyệt 09/12/2026): ghi xong thì ở lại màn Ghi món,
// phản hồi trên màn này, mục "Vừa ghi", nút "Xong"; Gần đây giữ thứ tự trong lần mở màn.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';
import 'package:wholewell/ui/food/widgets/food_portion_screen.dart';
import 'package:wholewell/ui/food/widgets/home_recipe_screen.dart';
import 'package:wholewell/ui/food/widgets/label_food_screen.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55);

const _pho = FoodDetail(
  id: 'recipe:pho-bo',
  kind: FoodKind.recipe,
  nameVi: 'Phở bò',
  nameEn: 'Pho bo',
  isEstimate: true,
  addedSugarKnown: true,
  niacinFortifiedUnseparated: false,
  folateUnseparated: false,
  defaultPortionId: 'p1',
  portions: [FoodPortion(id: 'p1', labelVi: 'Bát vừa', grams: 500)],
  nutrientsPer100g: [
    FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 90, unit: 'kcal'),
    FoodNutrientPer100g(nutrientId: 'addedSugar', source: IntakeSource.food, amount: 0, unit: 'g'),
  ],
);

/// Nhật ký có sẵn món [name] hôm qua (để thành món Gần đây), kèm hồ sơ để có báo cáo ngày.
Future<AppBootstrap> _state({
  String name = 'Cơm trắng',
  List<IntakeLine> lines = const [
    IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': 195}),
  ],
  FoodLibraryRepository? library,
}) async {
  final state = testApp(repo: memoryJournalRepository(), foodLibrary: library);
  addTearDown(state.dispose);
  await state.start();
  await state.saveProfile(_profile);
  final yesterday = clock.now().subtract(const Duration(days: 1));
  await state.journal.addFood(
    FoodEntryInput(
      at: DateTime(yesterday.year, yesterday.month, yesterday.day, 12),
      meal: Meal.lunch,
      name: name,
      portionUnit: 'bát',
      portionQty: 1,
      addedSugarKnown: true,
      packVersion: state.pack.version,
      lines: lines,
    ),
  );
  return state;
}

Future<void> _pumpAddFood(WidgetTester tester, AppBootstrap state) async {
  await pumpApp(tester, state, AddFoodScreen(viewModel: testAddFoodViewModel(state)));
  await tester.tap(find.widgetWithText(PillChip, 'Trưa'));
  await tester.pumpAndSettle();
}

Future<void> _tapRecent(WidgetTester tester, [String title = 'Cơm trắng · 1 bát']) async {
  await tester.tap(find.text(title).first);
  await tester.pumpAndSettle();
}

/// Tên món trong một dòng "Vừa ghi" (dòng vuốt xóa được); dòng "Ghi lại bữa …" cũng có tên món ở dòng phụ.
Finder _loggedRow(String name) => find.descendant(of: find.byType(Dismissible), matching: find.text(name));

/// Đóng thông báo nhỏ đang hiện (để thông báo sau dễ tìm).
Future<void> _hideSnack(WidgetTester tester) async {
  ScaffoldMessenger.of(tester.element(find.byType(AddFoodScreen))).hideCurrentSnackBar();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('320 dp, chữ 200%: hai lối tạo món có tên riêng và chạm được cả khi mở bàn phím', (tester) async {
    usePhoneViewport(tester, size: const Size(320, 800));
    // Luôn có dòng ghi lại bữa trưa, không phụ thuộc giờ chạy test.
    final state = await _state();
    await pumpApp(
      tester,
      state,
      AddFoodScreen(viewModel: testAddFoodViewModel(state)..setMeal(Meal.lunch)),
      textScale: 2,
      brightness: Brightness.dark,
    );
    Future<void> checkEntries() async {
      // Bắt đầu từ đầu danh sách (chạm ô tìm không đổi danh sách nên vị trí cuộn còn từ lần trước), kể cả khi dòng
      // chưa được dựng.
      final list = find.byType(ListView).last;
      final scrollable = find.descendant(of: list, matching: find.byType(Scrollable)).first;
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      for (final name in ['Tạo món nhà nấu', 'Nhập theo nhãn']) {
        final row = find.descendant(of: list, matching: find.text(name));
        await tester.scrollUntilVisible(row, 100, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(row.hitTestable(), findsOneWidget);
        expect(tester.getSemantics(row).label, contains(name));
      }
      await expectA11yGuidelines(tester);
    }

    await checkEntries();
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await checkEntries();
  });

  testWidgets('lưu công thức chưa ghi vào bữa, chọn khẩu phần rồi ghi và hoàn tác đúng món', (tester) async {
    usePhoneViewport(tester);
    final state = await _state(library: FakeFoodLibraryRepository([_pho]));
    await _pumpAddFood(tester, state);
    await tester.tap(find.text('Tạo món nhà nấu'));
    await tester.pumpAndSettle();
    final editor = tester.widget<HomeRecipeScreen>(find.byType(HomeRecipeScreen)).viewModel;
    editor.addIngredient(_pho, 500);
    await tester.enterText(find.byType(TextField).first, 'Phở nhà');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(FoodPortionScreen), findsOneWidget);
    await closeDialog(tester);
    await tester.pumpAndSettle();
    expect((await state.dayData()).foods, isEmpty);
    expect(find.text('Phở nhà'), findsOneWidget);
    await tester.tap(find.text('Phở nhà'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    final logged = (await state.dayData()).foods.single;
    expect((logged.name, logged.meal, logged.day), ('Phở nhà', Meal.lunch, dayKey(state.day)));
    await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).foods, isEmpty);
    expect(find.text('Phở nhà'), findsOneWidget);
  });

  testWidgets('ghi món Gần đây: ở lại màn, thông báo có Hoàn tác trên màn này, "Vừa ghi" một dòng, có "Xong"', (
    tester,
  ) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    expect(find.text('Xong'), findsNothing, reason: 'chưa ghi món nào thì chưa có "Xong"');

    await _tapRecent(tester);

    expect(find.byType(AddFoodScreen), findsOneWidget);
    expect(find.text('Đã ghi Cơm trắng, 1 bát'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Hoàn tác'), findsOneWidget);
    expect(find.text('Vừa ghi (1)'), findsOneWidget);
    expect(find.text('1 bát · bữa trưa'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Xong'), findsOneWidget);
    expect((await state.dayData()).foods.single.name, 'Cơm trắng');
    await expectA11yGuidelines(tester);
  });

  testWidgets(
    'ghi liên tiếp 3 món qua Gần đây, khẩu phần thư viện, Nhập theo nhãn: đúng bữa, đúng ngày, mới nhất trên',
    (tester) async {
      final state = await _state(library: FakeFoodLibraryRepository([_pho]));
      await _pumpAddFood(tester, state);

      await _tapRecent(tester);

      await searchFor(tester, 'pho bo');
      await tester.tap(find.text('Phở bò'));
      await tester.pumpAndSettle();
      expect(find.byType(FoodPortionScreen), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.byType(FoodPortionScreen), findsNothing);
      expect(find.byType(AddFoodScreen), findsOneWidget);
      expect(find.text('Vừa ghi (2)'), findsOneWidget, reason: 'màn tìm đã đóng, về danh sách của Ghi món');
      expect(find.byType(SearchBar).hitTestable(), findsOneWidget);

      // Hai dòng tạo món theo sau Vừa ghi và Ghi lại bữa, trước Gần đây.
      await _hideSnack(tester);
      final order = [
        for (final title in [
          'Vừa ghi (2)',
          'Ghi lại 1 món bữa trưa hôm qua',
          'Tạo món nhà nấu',
          'Nhập theo nhãn',
          'Gần đây',
        ])
          tester.getTopLeft(find.text(title)).dy,
      ];
      expect(order, orderedEquals([...order]..sort()));
      await tester.ensureVisible(find.text('Nhập theo nhãn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhập theo nhãn'));
      await tester.pumpAndSettle();
      expect(find.byType(LabelFoodScreen), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Tên món'), 'Bánh quy');
      await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
      await tester.pumpAndSettle();
      expect(find.byType(LabelFoodScreen), findsNothing);
      expect(find.text('Vừa ghi (3)'), findsOneWidget);

      final foods = (await state.dayData()).foods;
      expect(foods.map((f) => f.name), unorderedEquals(['Cơm trắng', 'Phở bò', 'Bánh quy']));
      expect(foods.every((f) => f.meal == Meal.lunch), isTrue);
      expect(foods.every((f) => f.day == dayKey(state.day)), isTrue);
      final y = [
        for (final n in ['Bánh quy', 'Phở bò', 'Cơm trắng']) tester.getTopLeft(_loggedRow(n)).dy,
      ];
      expect(y, orderedEquals([...y]..sort()), reason: 'món mới nhất ở trên');
      await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
      await tester.pumpAndSettle();
      expect((await state.dayData()).foods.map((f) => f.name), unorderedEquals(['Cơm trắng', 'Phở bò']));
    },
  );

  testWidgets('đổi bữa giữa chừng: món sau vào bữa mới; mỗi dòng ghi đúng bữa', (tester) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    await _tapRecent(tester);
    await tester.tap(find.widgetWithText(PillChip, 'Tối'));
    await tester.pumpAndSettle();
    await _tapRecent(tester);

    expect(find.text('Vừa ghi (2)'), findsOneWidget);
    expect(find.text('1 bát · bữa trưa'), findsOneWidget);
    expect(find.text('1 bát · bữa tối'), findsOneWidget);
    final meals = (await state.dayData()).foods.map((f) => f.meal);
    expect(meals, unorderedEquals([Meal.lunch, Meal.dinner]));
  });

  testWidgets('Gần đây giữ thứ tự khi ghi liên tiếp; chạm lại món là ghi thêm một phần', (tester) async {
    // Khung điện thoại đủ chỗ để chạm món thứ hai khi thông báo của lần ghi đầu còn hiện.
    usePhoneViewport(tester);
    final state = await _state();
    final yesterday = clock.now().subtract(const Duration(days: 1));
    await state.journal.addFood(
      FoodEntryInput(
        at: DateTime(yesterday.year, yesterday.month, yesterday.day, 13),
        meal: Meal.lunch,
        name: 'Trà đá',
        portionUnit: 'cốc',
        portionQty: 1,
        addedSugarKnown: true,
        packVersion: state.pack.version,
        lines: const [],
      ),
    );
    await _pumpAddFood(tester, state);
    final teaY = tester.getTopLeft(find.text('Trà đá · 1 cốc')).dy;
    final riceY = tester.getTopLeft(find.text('Cơm trắng · 1 bát')).dy;
    expect(teaY, lessThan(riceY), reason: 'mới ghi gần nhất ở trên khi mở màn');

    await _tapRecent(tester);
    await _tapRecent(tester);

    expect(
      tester.getTopLeft(find.text('Trà đá · 1 cốc')).dy,
      lessThan(tester.getTopLeft(find.text('Cơm trắng · 1 bát')).dy),
      reason: 'món vừa ghi không nhảy lên đầu Gần đây trong lần mở màn này',
    );
    expect(find.text('Vừa ghi (2)'), findsOneWidget);
    expect((await state.dayData()).foods.where((f) => f.name == 'Cơm trắng'), hasLength(2));
  });

  testWidgets('Hoàn tác trên thông báo: món rời nhật ký và "Vừa ghi"; món khác giữ nguyên; hết món thì ẩn "Xong"', (
    tester,
  ) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    await _tapRecent(tester);
    await _hideSnack(tester);
    await _tapRecent(tester);
    expect(find.text('Vừa ghi (2)'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('Vừa ghi (1)'), findsOneWidget);
    expect((await state.dayData()).foods, hasLength(1));

    await tester.drag(find.byType(Dismissible).first, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('Vừa ghi'), findsNothing);
    expect(find.text('Xong'), findsNothing);
  });

  testWidgets('vuốt xóa dòng "Vừa ghi": "Đã xóa …"; Hoàn tác khôi phục món và dòng', (tester) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    await _tapRecent(tester);
    await _hideSnack(tester);

    await tester.drag(find.byType(Dismissible).first, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Đã xóa Cơm trắng'), findsOneWidget);
    expect(find.textContaining('Vừa ghi'), findsNothing);
    expect((await state.dayData()).foods, isEmpty);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('Vừa ghi (1)'), findsOneWidget);
    expect((await state.dayData()).foods, hasLength(1));
  });

  testWidgets('chạm dòng "Vừa ghi" mở Sửa món; xóa ở đó thì dòng rời mục', (tester) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    await _tapRecent(tester);
    await _hideSnack(tester);

    await tester.tap(_loggedRow('Cơm trắng'));
    await tester.pumpAndSettle();
    expect(find.byType(EditFoodScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Xóa khỏi nhật ký'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa khỏi nhật ký'));
    await tester.pumpAndSettle();
    expect(find.byType(EditFoodScreen), findsNothing);
    expect(find.byType(AddFoodScreen), findsOneWidget);
    expect(find.textContaining('Vừa ghi'), findsNothing);
  });

  testWidgets('món làm vượt giới hạn mới: bảng cảnh báo trên Ghi món; Đã hiểu ở lại; Hoàn tác lần ghi bỏ món', (
    tester,
  ) async {
    final state = await _state(
      name: 'Hàu nướng',
      lines: const [
        IntakeLine(nutrientId: 'zinc', source: IntakeSource.food, amounts: {'zinc': 50}),
      ],
    );
    await _pumpAddFood(tester, state);

    await _tapRecent(tester, 'Hàu nướng · 1 bát');
    expect(find.text('Đã hiểu'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing, reason: 'một phản hồi: bảng, không kèm thông báo nhỏ');
    await tester.tap(find.text('Đã hiểu'));
    await tester.pumpAndSettle();
    expect(find.byType(AddFoodScreen), findsOneWidget);
    expect(find.text('Vừa ghi (1)'), findsOneWidget);

    await tester.drag(find.byType(Dismissible).first, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await _hideSnack(tester);
    await _tapRecent(tester, 'Hàu nướng · 1 bát');
    await tester.tap(find.text('Hoàn tác lần ghi'));
    await tester.pumpAndSettle();
    expect(find.byType(AddFoodScreen), findsOneWidget);
    expect(find.textContaining('Vừa ghi'), findsNothing);
    expect((await state.dayData()).foods, isEmpty);
  });

  testWidgets('"Xong" và nút quay lại về màn trước, không hỏi, không thêm phản hồi', (tester) async {
    final state = await _state();
    await pumpApp(
      tester,
      state,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context)
                .push<void>(MaterialPageRoute(builder: (_) => AddFoodScreen(viewModel: testAddFoodViewModel(state)))),
            child: const Text('Mở'),
          ),
        ),
      ),
    );
    for (final leave in ['Xong', 'back']) {
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PillChip, 'Trưa'));
      await tester.pumpAndSettle();
      await _tapRecent(tester);
      if (leave == 'Xong') {
        await tester.tap(find.widgetWithText(TextButton, 'Xong'));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.byType(AddFoodScreen), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar).evaluate().length, lessThanOrEqualTo(1));
    }
    expect((await state.dayData()).foods, hasLength(2));
  });
}
