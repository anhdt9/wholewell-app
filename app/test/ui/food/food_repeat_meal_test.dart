// Ghi lại một bữa đã ăn (đặc tả food-repeat-meal, thiết kế đã duyệt 09/12/2026): dòng "Ghi lại bữa …" ở Ghi món, một
// chạm ghi cả bữa, một phản hồi, Hoàn tác gỡ cả bữa và dòng hiện lại. Lớp repository: data/repositories/
// food_repeat_meal_repository_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55);

DateTime _daysAgo(int n, int hour, [int minute = 0]) {
  final now = clock.now();
  return DateTime(now.year, now.month, now.day - n, hour, minute);
}

Future<void> _addFood(
  AppBootstrap state,
  DateTime at,
  String name,
  double kcal, {
  Meal meal = Meal.lunch,
  List<IntakeLine> extra = const [],
}) => state.journal.addFood(
  FoodEntryInput(
    at: at,
    meal: meal,
    name: name,
    portionUnit: 'bát',
    portionQty: 1,
    addedSugarKnown: true,
    packVersion: state.pack.version,
    lines: [
      IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': kcal}),
      ...extra,
    ],
  ),
);

/// Hôm qua có bữa trưa 3 món (195 + 120 + 180 kcal); [extra] thêm vào mỗi món.
Future<AppBootstrap> _state({List<IntakeLine> extra = const []}) async {
  final state = testApp(repo: memoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.saveProfile(_profile);
  await _addFood(state, _daysAgo(1, 12), 'Cơm trắng', 195, extra: extra);
  await _addFood(state, _daysAgo(1, 12, 10), 'Canh chua cá', 120, extra: extra);
  await _addFood(state, _daysAgo(1, 12, 20), 'Cá kho tộ', 180, extra: extra);
  return state;
}

Future<void> _pumpAddFood(WidgetTester tester, AppBootstrap state, {String meal = 'Trưa'}) async {
  await pumpApp(tester, state, AddFoodScreen(viewModel: testAddFoodViewModel(state)));
  await tester.tap(find.widgetWithText(PillChip, meal));
  await tester.pumpAndSettle();
}

Finder get _repeatRow => find.widgetWithText(ListTile, 'Ghi lại 3 món bữa trưa hôm qua');

void main() {
  testWidgets('dòng "Ghi lại bữa trưa hôm qua" đủ 3 tên và tổng kcal; chạm ghi đúng 3 món vào bữa trưa hôm nay, '
      'một thông báo, dòng ẩn, các món vào "Vừa ghi"', (tester) async {
    final state = await _state();
    await _pumpAddFood(tester, state);

    expect(_repeatRow, findsOneWidget);
    expect(find.text('Cơm trắng, Canh chua cá, Cá kho tộ'), findsOneWidget);
    expect(find.descendant(of: _repeatRow, matching: find.text('495 kcal')), findsOneWidget);
    expect(find.descendant(of: _repeatRow, matching: find.byIcon(AppDuotone.addCircle.secondary)), findsOneWidget);
    expect(find.bySemanticsLabel('Ghi lại 3 món bữa trưa hôm qua: Cơm trắng, Canh chua cá, Cá kho tộ'), findsOneWidget);
    await expectA11yGuidelines(tester);

    await tester.tap(_repeatRow);
    await tester.pumpAndSettle();

    final today = await state.todayFoods();
    expect(
      [for (final f in today) (f.name, f.meal, f.portionQty, f.portionUnit)],
      [
        ('Cơm trắng', Meal.lunch, 1, 'bát'),
        ('Canh chua cá', Meal.lunch, 1, 'bát'),
        ('Cá kho tộ', Meal.lunch, 1, 'bát'),
      ],
    );
    expect(find.byType(AddFoodScreen), findsOneWidget);
    expect(find.text('Đã ghi 3 món vào bữa trưa'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget, reason: 'một phản hồi cho cả bữa');
    expect(_repeatRow, findsNothing, reason: 'ghi xong thì dòng ẩn trong lần mở màn này');
    expect(find.text('Vừa ghi (3)'), findsOneWidget);
    final logged = [
      for (final name in ['Cơm trắng', 'Canh chua cá', 'Cá kho tộ']) tester.getTopLeft(find.text(name).first).dy,
    ];
    expect(logged, orderedEquals([...logged]..sort()), reason: 'các món theo thứ tự của bữa nguồn');
  });

  testWidgets('Hoàn tác xóa cả 3 món, dòng ghi lại hiện lại', (tester) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    await tester.tap(_repeatRow);
    await tester.pumpAndSettle();
    expect(await state.todayFoods(), hasLength(3));

    await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
    await tester.pumpAndSettle();

    expect(await state.todayFoods(), isEmpty);
    expect(find.textContaining('Vừa ghi'), findsNothing);
    expect(_repeatRow, findsOneWidget);
  });

  testWidgets('vuốt xóa một món không ăn lần này: các món khác ở lại, dòng ghi lại vẫn ẩn', (tester) async {
    final state = await _state();
    await _pumpAddFood(tester, state);
    await tester.tap(_repeatRow);
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(AddFoodScreen))).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    await tester.drag(find.widgetWithText(Dismissible, 'Canh chua cá'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect([for (final f in await state.todayFoods()) f.name], ['Cơm trắng', 'Cá kho tộ']);
    expect(find.text('Vừa ghi (2)'), findsOneWidget);
    expect(_repeatRow, findsNothing);
  });

  testWidgets('đổi chip bữa: dòng đổi theo bữa mới (ngày cũ ghi d/m), ẩn khi bữa đó không có trong 7 ngày trước', (
    tester,
  ) async {
    final state = await _state();
    final threeDaysAgo = _daysAgo(3, 7);
    await _addFood(state, threeDaysAgo, 'Bánh mì trứng', 350, meal: Meal.breakfast);
    await _addFood(state, _daysAgo(8, 19), 'Lẩu', 600, meal: Meal.dinner);
    await _pumpAddFood(tester, state);
    expect(_repeatRow, findsOneWidget);

    await tester.tap(find.widgetWithText(PillChip, 'Sáng'));
    await tester.pumpAndSettle();
    expect(_repeatRow, findsNothing);
    expect(find.text('Ghi lại 1 món bữa sáng ${threeDaysAgo.day}/${threeDaysAgo.month}'), findsOneWidget);
    expect(find.text('Bánh mì trứng'), findsOneWidget);

    await tester.tap(find.widgetWithText(PillChip, 'Tối'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'Ghi lại \d+ món bữa')), findsNothing, reason: 'bữa tối chỉ có cách hơn 7 ngày');

    await tester.tap(find.widgetWithText(PillChip, 'Trưa'));
    await tester.pumpAndSettle();
    await tester.tap(_repeatRow);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PillChip, 'Sáng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('món bữa sáng'), findsOneWidget, reason: 'bữa khác vẫn có dòng của nó');
    await tester.tap(find.widgetWithText(PillChip, 'Trưa'));
    await tester.pumpAndSettle();
    expect(_repeatRow, findsNothing, reason: 'bữa trưa vừa ghi lại: vẫn ẩn tới khi rời màn');
  });

  testWidgets('xem ngày hôm kia: nguồn là bữa trước ngày đang xem, tiêu đề ghi d/m dù là "hôm qua" của ngày đó', (
    tester,
  ) async {
    final state = await _state();
    final viewed = _daysAgo(2, 0);
    state.viewedDay.setDay(viewed);
    final source = _daysAgo(3, 12);
    await _addFood(state, source, 'Bún chả', 450);
    await _pumpAddFood(tester, state);

    expect(_repeatRow, findsNothing, reason: 'món hôm qua ở sau ngày đang xem');
    expect(find.text('Ghi lại 1 món bữa trưa ${source.day}/${source.month}'), findsOneWidget);
    await tester.tap(find.text('Ghi lại 1 món bữa trưa ${source.day}/${source.month}'));
    await tester.pumpAndSettle();
    final logged = await state.journal.foodsOn(dayKey(viewed));
    expect([for (final f in logged) (f.name, f.meal)], [('Bún chả', Meal.lunch)]);
  });

  testWidgets('bật "Ẩn số calo": dòng không hiện kcal', (tester) async {
    final state = await _state();
    await state.setHideCalories(true);
    await _pumpAddFood(tester, state);
    expect(_repeatRow, findsOneWidget);
    expect(find.descendant(of: _repeatRow, matching: find.textContaining('kcal')), findsNothing);
  });

  testWidgets('cả bữa làm kẽm mới vượt giới hạn: một bảng cảnh báo; "Hoàn tác lần ghi" xóa cả bữa', (tester) async {
    final state = await _state(
      extra: const [
        IntakeLine(nutrientId: 'zinc', source: IntakeSource.food, amounts: {'zinc': 20}),
      ],
    );
    await _pumpAddFood(tester, state);
    await tester.tap(_repeatRow);
    await tester.pumpAndSettle();

    expect(find.text('Đã hiểu'), findsOneWidget);
    expect(find.text('Đã ghi 3 món vào bữa trưa'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing, reason: 'một phản hồi: bảng, không kèm thông báo nhỏ');
    expect(find.widgetWithText(TextButton, 'Sửa'), findsNothing, reason: 'ghi cả bữa: không có một món để sửa');

    await tester.tap(find.text('Hoàn tác lần ghi'));
    await tester.pumpAndSettle();
    expect(await state.todayFoods(), isEmpty);
    expect(_repeatRow, findsOneWidget);
  });

  group('với repository giả', () {
    final source = FoodEntry(
      id: 7,
      at: DateTime(2025, 6, 1, 12),
      day: '2025-06-01',
      meal: Meal.lunch,
      name: 'Cơm trắng',
      foodRef: null,
      portionUnit: 'bát',
      portionQty: 1,
      labelBasisQty: null,
      labelBasisUnit: null,
      addedSugarKnown: true,
      packVersion: 'cu',
      lines: const [],
    );

    Future<FakeFoodRepository> pumpFake(WidgetTester tester) async {
      final food = FakeFoodRepository()
        ..previousMeals = {
          Meal.lunch: (day: DateTime(2025, 6, 1), foods: [source]),
        };
      final vm = AddFoodViewModel(
        food: food,
        settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
        viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2025, 6, 2, 12)),
        journalDay: FakeJournalDayRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      final state = testApp(repo: memoryJournalRepository());
      addTearDown(state.dispose);
      await pumpApp(tester, state, AddFoodScreen(viewModel: vm));
      await tester.tap(find.widgetWithText(PillChip, 'Trưa'));
      await tester.pumpAndSettle();
      return food;
    }

    testWidgets('ghi lỗi: "Chưa lưu được. Thử lại", dòng vẫn hiện để thử lại', (tester) async {
      final food = await pumpFake(tester);
      food.mealAgainResult = const Result.ok(FoodLogFeedback(summary: SaveFailedSummary(), failed: true));
      final row = find.widgetWithText(ListTile, 'Ghi lại 1 món bữa trưa 1/6');
      expect(row, findsOneWidget);

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(food.calls, contains('logMealAgain:7:lunch'));
      expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
      expect(row, findsOneWidget);
    });

    testWidgets('Hoàn tác gỡ mọi mã của bữa trong một lần gọi', (tester) async {
      final food = await pumpFake(tester);
      food.mealAgainResult = const Result.ok(
        FoodLogFeedback(savedFoodIds: [21, 22], summary: MealRepeatedSummary(2, MealSlot.lunch)),
      );
      await tester.tap(find.widgetWithText(ListTile, 'Ghi lại 1 món bữa trưa 1/6'));
      await tester.pumpAndSettle();
      expect(find.text('Đã ghi 2 món vào bữa trưa'), findsOneWidget);

      await tester.tap(find.widgetWithText(SnackBarAction, 'Hoàn tác'));
      await tester.pumpAndSettle();
      expect(food.calls, contains('deleteFoods:21,22'));
      expect(food.calls.where((c) => c.startsWith('delete:')), isEmpty);
    });
  });
}
