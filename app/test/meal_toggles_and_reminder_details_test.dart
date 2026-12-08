import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/meal_times.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _makeReadyState(
  ReferencePack pack, {
  FakeNotificationService? scheduler,
  InMemoryJournalRepository? repo,
}) async {
  final state = testApp(
    pack: pack,
    repo: repo ?? InMemoryJournalRepository(),
    notifications: scheduler ?? FakeNotificationService(),
  );
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('#26 Tắt từng bữa chính hoặc cả 3 bữa', () {
    test('defaultMealFor bỏ qua bữa đã tắt và trả Meal.snack khi tắt cả 3', () {
      const noBreakfast = DayTimesSettings(hasBreakfast: false, hasLunch: true, hasDinner: true);
      expect(defaultMealFor(DateTime(2026, 11, 27, 7, 15), noBreakfast), Meal.snack);
      expect(defaultMealFor(DateTime(2026, 11, 27, 12, 15), noBreakfast), Meal.lunch);

      const noMeals = DayTimesSettings(hasBreakfast: false, hasLunch: false, hasDinner: false);
      expect(defaultMealFor(DateTime(2026, 11, 27, 7, 15), noMeals), Meal.snack);
      expect(defaultMealFor(DateTime(2026, 11, 27, 12, 15), noMeals), Meal.snack);
      expect(defaultMealFor(DateTime(2026, 11, 27, 19, 15), noMeals), Meal.snack);
    });

    testWidgets('DayTimesScreen bật/tắt bữa, giữ giờ cũ khi bật lại, tắt cả 3 hiện "Chỉ bữa phụ" trên MeScreen', (
      tester,
    ) async {
      final state = await _makeReadyState(pack);
      addTearDown(state.dispose);

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tôi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Giờ trong ngày'));
      await tester.pumpAndSettle();

      expect(find.text('Lưu'), findsNothing);

      // Bỏ chọn bữa sáng: giờ mờ, không bấm được; chọn lại thì giờ cũ 07:00 vẫn được giữ.
      ListTile breakfast() => tester.widget<ListTile>(find.widgetWithText(ListTile, 'Bữa sáng'));
      expect(find.text('07:00'), findsOneWidget);
      final boxes = find.byType(Checkbox);
      expect(boxes, findsNWidgets(3));

      await tester.tap(boxes.at(0));
      await tester.pumpAndSettle();
      expect(breakfast().onTap, isNull);

      await tester.tap(boxes.at(0));
      await tester.pumpAndSettle();
      expect(breakfast().onTap, isNotNull);
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('Lưu'), findsNothing, reason: 'trở về như cũ thì không còn gì để lưu');

      // Bỏ chọn cả 3 bữa -> hiện note và lưu.
      await tester.tap(boxes.at(0));
      await tester.tap(boxes.at(1));
      await tester.tap(boxes.at(2));
      await tester.pumpAndSettle();
      expect(find.text('Đã tắt hết bữa chính — món mới mặc định vào Phụ.'), findsOneWidget);

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect((await state.dayTimesSettings()).hasBreakfast, isFalse);
      expect((await state.dayTimesSettings()).hasLunch, isFalse);
      expect((await state.dayTimesSettings()).hasDinner, isFalse);
      expect((await state.dayTimesSettings()).breakfast, 420);
      expect(find.byType(MeScreen), findsOneWidget);
      expect(find.text('Chỉ bữa phụ'), findsOneWidget);
      expect(find.text('Đã lưu giờ trong ngày.'), findsOneWidget);
    });

    testWidgets('AddFoodScreen, LabelFoodScreen, EditScheduleScreen ẩn bữa tắt; EditFoodScreen giữ được món cũ', (
      tester,
    ) async {
      final repo = InMemoryJournalRepository();
      final state = await _makeReadyState(pack, repo: repo);
      addTearDown(state.dispose);

      await state.saveDayTimesSettings(
        const DayTimesSettings(hasBreakfast: false, hasLunch: true, hasDinner: false, dayTimesConfirmed: true),
      );

      // AddFoodScreen chỉ còn Trưa và Phụ.
      await pumpApp(tester, state, AddFoodScreen(viewModel: testAddFoodViewModel(state)));
      expect(find.text('Sáng'), findsNothing);
      expect(find.text('Trưa'), findsOneWidget);
      expect(find.text('Tối'), findsNothing);
      expect(find.text('Phụ'), findsOneWidget);

      // LabelFoodScreen mở với initialMeal=Meal.snack cũng chỉ hiện Trưa và Phụ.
      await pumpApp(tester, state, testLabelFoodScreen(state, initialMeal: Meal.snack));
      expect(find.text('Sáng'), findsNothing);
      expect(find.text('Trưa'), findsOneWidget);
      expect(find.text('Tối'), findsNothing);
      expect(find.text('Phụ'), findsOneWidget);

      // EditScheduleScreen chỉ còn chip Trưa 12:00 và take_with_meal nhắc nếu đặt vào 07:00.
      final prodId = await state.createProductWithIngredientsAndBox(
        name: 'Vitamin D3 1000 IU',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [
          IngredientDraft(
            nutrientId: 'vitD',
            form: 'unknown',
            amountPerServing: 25,
            unit: 'ug',
            labelAmount: 1000,
            labelUnit: 'IU',
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
      );
      final prod = (await state.allProducts()).singleWhere((p) => p.product.id == prodId).product;
      await pumpApp(tester, state, testEditScheduleScreen(state, prod));
      expect(find.widgetWithText(FilterChip, 'Sáng 07:00'), findsNothing);
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Trưa 12:00')).selected, isTrue);
      expect(find.widgetWithText(FilterChip, 'Tối 19:00'), findsNothing);

      // Món cũ từng ghi ở Bữa sáng trước khi tắt vẫn mở & sửa được ở EditFoodScreen.
      final entryId = await repo.addFood(
        FoodEntryInput(
          at: clock.now(),
          meal: Meal.breakfast,
          name: 'Phở sáng cũ',
          portionUnit: 'bát',
          portionQty: 1,
          addedSugarKnown: true,
          packVersion: pack.version,
          lines: const [
            IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': 400}),
          ],
        ),
      );
      final oldEntry = (await state.todayFoods()).singleWhere((e) => e.id == entryId);
      await pumpApp(tester, state, testEditFoodScreen(state, oldEntry));
      expect(find.text('Sáng'), findsOneWidget);
      expect(find.text('Trưa'), findsOneWidget);
      expect(find.text('Tối'), findsNothing);
      expect(find.text('Phụ'), findsOneWidget);
    });
  });

  group('#27 Bỏ bước 4/4 Hiển thị calo trong onboarding', () {
    testWidgets('CSDL cũ đang dở bước calorie_display (đã có profile) tự hoàn tất và vào Hôm nay', (tester) async {
      final dir = Directory.systemTemp.createTempSync('ww_legacy_cal_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final opener = DbOpener(
        files: DbFiles(dir),
        keys: FakeSecureKeyStore(),
        executorFactory: sameIsolateExecutor,
        retryDelay: Duration.zero,
      );
      // Mở và dò CSDL chạy trên isolate riêng (rà soát P1-7): cần thời gian thật, không chạy trong thời gian giả lập.
      await tester.runAsync(() async {
        final res = await opener.createNew(
          const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 29, caution: false),
        );
        final repo = (res as Opened).repository;
        await repo.saveProfile(
          const Profile(
            ageYears: 29,
            sex: Sex.female,
            heightCm: 162,
            weightKg: 54,
            activityLevel: ActivityLevel.active,
          ),
        );
        await repo.saveOnboardingStep(OnboardingStep.calorieDisplay);
        await repo.close();
      });

      final state = testAppWithOpener(opener, pack: pack);
      await tester.runAsync(state.start);
      addTearDown(() async {
        await state.journalDb.journal?.close();
        state.dispose();
      });

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.byType(TodayScreen), findsOneWidget);
      expect(await tester.runAsync(state.hideCalories), isFalse);
      await scrollToTodayEnergy(tester);
      expect(find.text('Năng lượng'), findsOneWidget);
      expect(await tester.runAsync(() => state.journalDb.journal!.loadOnboardingStep()), OnboardingStep.done);
    });
  });

  group('#28 Tùy chọn Hiện tên sản phẩm trên thông báo (mặc định tắt)', () {
    testWidgets('Mặc định không gửi detailText; bật công tắc đồng bộ tên SP, tắt lập tức xóa sạch', (tester) async {
      final scheduler = FakeNotificationService();
      final state = await _makeReadyState(pack, scheduler: scheduler);
      addTearDown(state.dispose);

      await state.grantNotificationConsent('notif-1');
      await state.saveDayTimesSettings(const DayTimesSettings(dayTimesConfirmed: true, reminderShowDetails: false));

      final p1 = await state.createProductWithIngredientsAndBox(
        name: 'Vitamin C 500 mg',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [
          IngredientDraft(
            nutrientId: 'vitC',
            form: 'unknown',
            amountPerServing: 500,
            unit: 'mg',
            labelAmount: 500,
            labelUnit: 'mg',
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
      );
      await state.addSchedule(p1, 480, 1, validFrom: dayKey(clock.now()));
      final coordinator = startTestCoordinator(state);
      await tester.pump();

      expect(scheduler.syncedSlots, hasLength(1));
      expect(scheduler.syncedSlots.single.entries.single.name, isNull);
      expect(scheduler.syncedSlots.single.toMap().toString(), isNot(contains('name')));

      await pumpApp(tester, state, testNotificationSettingsScreen(state));

      final detailTile = find.widgetWithText(SwitchListTile, 'Hiện tên sản phẩm trên thông báo');
      expect(detailTile, findsOneWidget);
      expect(tester.widget<SwitchListTile>(detailTile).value, isFalse);

      // Bật hiện tên sản phẩm -> hiện cảnh báo màn hình khóa & đồng bộ detailText chỉ gồm tên sản phẩm.
      await tester.tap(detailTile);
      await tester.pumpAndSettle();

      expect((await state.dayTimesSettings()).reminderShowDetails, isTrue);
      expect(find.textContaining('Tên sản phẩm bổ sung sẽ hiển thị trên thông báo'), findsOneWidget);
      expect(scheduler.syncedSlots.single.entries.single.name, 'Vitamin C 500 mg');
      expect(scheduler.syncedSlots.single.toMap().toString(), contains('name: Vitamin C 500 mg'));

      // Tắt lại -> xóa ngay tên sản phẩm khỏi syncedSlots.
      await tester.tap(detailTile);
      await tester.pumpAndSettle();

      expect((await state.dayTimesSettings()).reminderShowDetails, isFalse);
      expect(scheduler.syncedSlots.single.entries.single.name, isNull);
      expect(scheduler.syncedSlots.single.toMap().toString(), isNot(contains('name')));
      coordinator.dispose(); // hủy hẹn giờ 0 giờ trước khi testWidgets kiểm Timer còn chờ
    });
  });
}
