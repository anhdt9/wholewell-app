// Ghi món (PR 6.5a): AddFoodViewModel và màn, dùng bản giả repository.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:food_library/food_library.dart' show FoodKind, FoodSummary;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';
import 'package:wholewell/ui/food/widgets/home_recipe_screen.dart';
import 'package:wholewell/ui/food/widgets/label_food_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _noon = DateTime(2026, 11, 29, 12, 10);

class _PendingRecents extends FakeFoodRepository {
  final pending = Completer<Result<List<FoodEntry>>>();

  @override
  Future<Result<List<FoodEntry>>> recentFoods({int limit = 10}) => pending.future;
}

FoodEntry _recent(int id, String name, {List<IntakeLine> lines = const []}) => FoodEntry(
  id: id,
  at: _noon,
  day: dayKey(_noon),
  meal: Meal.lunch,
  name: name,
  foodRef: 'fdc:1',
  portionUnit: 'bát',
  portionQty: 1,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: 'test',
  lines: lines,
);

CustomFood _custom(int id, String name) => CustomFood(
  id: id,
  name: name,
  portionUnit: 'gói',
  labelBasisQty: 100,
  labelBasisUnit: 'g',
  createdAt: _noon,
  archived: false,
  lines: const [],
);

AddFoodViewModel _vm(
  FakeFoodRepository food, {
  DateTime? day,
  SettingsData settings = SettingsData.empty,
  FakeJournalDayRepository? journalDay,
}) {
  final vm = AddFoodViewModel(
    food: food,
    settings: FakeSettingsRepository(settings),
    viewedDay: InMemoryViewedDayRepository(initialDay: day ?? _noon),
    journalDay: journalDay ?? FakeJournalDayRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  group('AddFoodViewModel', () {
    test('rà soát P1-1: Hoàn tác và Sửa từ phản hồi chạy được sau khi ViewModel đã hủy', () async {
      final food = FakeFoodRepository();
      final vm = AddFoodViewModel(
        food: food,
        settings: FakeSettingsRepository(SettingsData.empty),
        viewedDay: InMemoryViewedDayRepository(initialDay: _noon),
        journalDay: FakeJournalDayRepository(),
        pack: testPack,
      );
      final followUp = vm.followUpOf(const FoodLogFeedback(savedFoodId: 42, summary: TextSummary('Đã ghi.')))!;
      vm.dispose(); // như `nav.pop` hủy ViewModel của route
      await followUp.undo();
      expect(food.calls, contains('delete:42'));
      expect(await followUp.load(), isNull);
    });

    test('bữa mặc định theo giờ đặt; người dùng chọn bữa thì giữ; giờ ghi của ngày cũ là giờ của bữa', () {
      withClock(Clock.fixed(_noon), () {
        final vm = _vm(FakeFoodRepository());
        expect(vm.meal, Meal.lunch);
        vm.setMeal(Meal.snack);
        expect(vm.meal, Meal.snack);

        const late = SettingsData(dayTimes: DayTimesSettings(lunch: 9 * 60));
        final yesterday = _noon.subtract(const Duration(days: 1));
        final old = _vm(FakeFoodRepository(), day: yesterday, settings: late);
        expect(old.isToday, isFalse);
        expect(old.meal, Meal.snack);
        old.setMeal(Meal.lunch);
        expect(old.defaultAt(), DateTime(yesterday.year, yesterday.month, yesterday.day, 9));
      });
    });

    test('ô tìm trống: món gần đây và món đã lưu; có chữ: món đã lưu và thư viện', () async {
      final food = FakeFoodRepository()
        ..recents = [_recent(1, 'Phở')]
        ..customs = [_custom(7, 'Bánh tự nhập')];
      final vm = _vm(food);
      await pumpEventQueue();
      expect(vm.recents.single.name, 'Phở');
      expect(vm.customs.single.name, 'Bánh tự nhập');

      await vm.refresh('cơm');
      expect(vm.query, 'cơm');
      expect(vm.recents.single.name, 'Phở');
      expect(food.calls, containsAll(['custom:cơm', 'library:cơm']));
    });

    test('gõ tìm: chỉ báo dựng lại khi ô chuyển trống/có chữ và khi kết quả về (PR 7b)', () {
      fakeAsync((async) {
        final food = FakeFoodRepository();
        final vm = _vm(food);
        async.flushMicrotasks();
        var notified = 0;
        vm.addListener(() => notified++);

        vm.search('c');
        expect(notified, 1, reason: 'trống → có chữ: đổi bố cục, hiện nút xóa');
        vm
          ..search('co')
          ..search('com')
          ..search('com ');
        expect(notified, 1, reason: 'gõ tiếp: đợi kết quả, không dựng lại màn');
        expect(vm.query, 'com');

        async
          ..elapse(const Duration(milliseconds: 120))
          ..flushMicrotasks();
        expect(notified, 2, reason: 'kết quả về: dựng lại một lần');
        expect(food.calls.where((c) => c.startsWith('library:')), ['library:com']);

        vm.search('');
        expect(notified, 3, reason: 'có chữ → trống');
      });
    });

    test('Gần đây đọc một lần mỗi lần mở màn: đóng màn tìm, bỏ lưu không đọc lại (thiết kế food-multi-log)', () async {
      final food = FakeFoodRepository()..recents = [_recent(1, 'Phở')];
      final vm = _vm(food);
      await pumpEventQueue();
      food.recents = [_recent(2, 'Cơm'), _recent(1, 'Phở')];
      await vm.refresh('cơm');
      await vm.clearSearch();
      await vm.archiveCustom.execute(7);
      expect(food.calls.where((c) => c == 'recent'), hasLength(1));
      expect(vm.recents.map((e) => e.name), ['Phở'], reason: 'thứ tự lúc mở màn');
      expect(food.calls.where((c) => c == 'custom:'), hasLength(3), reason: 'món đã lưu vẫn đọc lại');
    });

    test('"Vừa ghi": món mới nhất ở đầu; món không còn trong ngày thì rời mục; ghi hỏng thì không thêm', () async {
      final journal = FakeJournalDayRepository();
      final vm = _vm(FakeFoodRepository(), journalDay: journal);
      DayJournalData dayWith(List<FoodEntry> foods) =>
          DayJournalData(foods: foods, doses: const [], workouts: const [], last7: const [], workouts7: const []);
      expect(vm.sessionLogged, isEmpty);

      journal.setDay(_noon, dayWith([_recent(5, 'Cơm')]));
      await vm.addLogged(const FoodLogFeedback(summary: TextSummary('Đã ghi.'), savedFoodId: 5));
      journal.setDay(_noon, dayWith([_recent(5, 'Cơm'), _recent(6, 'Canh')]));
      await vm.addLogged(const FoodLogFeedback(summary: TextSummary('Đã ghi.'), savedFoodId: 6));
      await vm.addLogged(const FoodLogFeedback(summary: TextSummary('Lỗi'), failed: true));
      expect(vm.sessionLogged.map((f) => f.name), ['Canh', 'Cơm']);

      var notified = 0;
      vm.addListener(() => notified++);
      journal.setDay(_noon, dayWith([_recent(6, 'Canh')]));
      expect(notified, 1, reason: 'cache đổi thì màn dựng lại');
      expect(vm.sessionLogged.map((f) => f.name), ['Canh'], reason: 'món đã xóa ở nơi khác rời mục');
      journal.setDay(_noon, dayWith([_recent(5, 'Cơm'), _recent(6, 'Canh')]));
      expect(vm.sessionLogged.map((f) => f.name), ['Canh', 'Cơm'], reason: 'hoàn tác xóa (cùng mã) thì trở lại');
    });

    test('bỏ lưu: xong thì tải lại; lỗi thì Command báo lỗi', () async {
      final food = FakeFoodRepository();
      final vm = _vm(food);
      await vm.archiveCustom.execute(7);
      expect(food.calls, contains('archive:7'));
      food.nextWriteError = const StorageException('đầy');
      await vm.archiveCustom.execute(8);
      expect(vm.archiveCustom.error, isTrue);
    });
  });

  group('AddFoodScreen', () {
    testWidgets('đổi từ khóa: chạm cùng vị trí phải mở đúng món mới, không giữ nhãn cũ', (tester) async {
      FoodSummary hit(String id, String name, {required bool estimate}) => FoodSummary(
        id: id,
        kind: estimate ? FoodKind.recipe : FoodKind.usdaSr,
        nameVi: name,
        isEstimate: estimate,
        addedSugarKnown: true,
        energyKcalPer100g: 100,
      );
      final food = FakeFoodRepository()..libraryHits = [hit('recipe:1', 'Cá kho', estimate: true)];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await searchFor(tester, 'ca');
      expect(find.text('ước tính'), findsOneWidget);
      food.libraryHits = [hit('usda:2', 'Gạo', estimate: false)];
      await searchFor(tester, 'gao');
      expect(find.text('ước tính'), findsNothing);
      expect(find.text('Cá kho'), findsNothing);
      await tester.tap(find.text('Gạo'));
      await tester.pumpAndSettle();
      expect(food.calls.where((call) => call.startsWith('detail:')), ['detail:usda:2']);
    });

    testWidgets('360 × 800: chạm cả hai lối tạo món và món gần đây đầu tiên dù lịch sử đầy, không cuộn', (
      tester,
    ) async {
      usePhoneViewport(tester);
      final food = FakeFoodRepository()
        ..previousMeals[Meal.lunch] = (day: _noon.subtract(const Duration(days: 1)), foods: [_recent(1, 'Cơm')])
        ..recents = [for (var i = 1; i <= 8; i++) _recent(i, 'Món $i')]
        ..customs = [for (var i = 1; i <= 20; i++) _custom(i, 'Nhãn $i')]
        ..homes = [
          for (var i = 1; i <= 20; i++)
            HomeRecipe(
              id: i,
              name: 'Công thức $i',
              servings: 2,
              createdAt: _noon,
              updatedAt: _noon,
              archived: false,
              items: const [HomeRecipeItem(foodRef: 'usda:rice', nameSnapshot: 'Gạo', grams: 200)],
            ),
        ];
      final vm = _vm(food)..setMeal(Meal.lunch);
      await pumpScreen(tester, AddFoodScreen(viewModel: vm));
      final home = find.text('Tạo món nhà nấu').hitTestable();
      final label = find.text('Nhập theo nhãn').hitTestable();
      final recent = find.text('Món 1 · 1 bát').hitTestable();
      final repeat = find.textContaining('Ghi lại bữa trưa');
      expect(tester.getBottomLeft(repeat).dy, lessThan(tester.getTopLeft(home).dy));
      expect(tester.getBottomLeft(home).dy, lessThan(tester.getTopLeft(label).dy));
      expect(tester.getBottomLeft(label).dy, lessThan(tester.getTopLeft(recent).dy));
      await tester.tap(home);
      await tester.pumpAndSettle();
      expect(find.byType(HomeRecipeScreen), findsOneWidget);
      await closeDialog(tester);
      await tester.pumpAndSettle();
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(find.byType(LabelFoodScreen), findsOneWidget);
      await closeDialog(tester);
      await tester.pumpAndSettle();
      await tester.tap(recent);
      await tester.pumpAndSettle();
      expect(food.calls.where((c) => c.startsWith('log:')), ['log:1:lunch']);
      expect(food.savedHomes, isEmpty);
      expect(food.calls.where((c) => c.startsWith('record')), isEmpty);
    });

    testWidgets('màn tìm: hai dòng trước lịch sử khi trống, sau kết quả khi gõ, trở về trên khi xóa', (tester) async {
      usePhoneViewport(tester);
      final food = FakeFoodRepository()
        ..recents = [_recent(1, 'Cơm')]
        ..customs = [_custom(2, 'Bánh')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      // Màn tìm phủ lên Ghi món. Chỉ xét danh sách của màn đang mở.
      Finder row(String name) => find.descendant(of: find.byType(ListView).last, matching: find.text(name));
      final home = row('Tạo món nhà nấu');
      final label = row('Nhập theo nhãn');
      void checkEmpty() {
        expect(home, findsOneWidget);
        expect(label, findsOneWidget);
        expect(tester.getTopLeft(home).dy, lessThan(tester.getTopLeft(label).dy));
        expect(tester.getTopLeft(label).dy, lessThan(tester.getTopLeft(row('Gần đây')).dy));
      }

      checkEmpty();
      await searchFor(tester, '   ');
      checkEmpty();
      await searchFor(tester, 'Bánh');
      expect(tester.getTopLeft(row('Bánh (100 g)')).dy, lessThan(tester.getTopLeft(home).dy));
      expect(tester.getTopLeft(home).dy, lessThan(tester.getTopLeft(label).dy));
      await tester.tap(find.byTooltip('Xóa tìm kiếm'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      checkEmpty();
      food.customs = const [];
      await searchFor(tester, '  Sữa hạt  ');
      final noMatch = row('Không thấy “Sữa hạt”. Thử tên khác hoặc nhập theo nhãn.');
      expect(tester.getTopLeft(noMatch).dy, lessThan(tester.getTopLeft(home).dy));
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(tester.widget<LabelFoodScreen>(find.byType(LabelFoodScreen)).viewModel.initialName, 'Sữa hạt');
      await closeDialog(tester);
      await tester.pumpAndSettle();
      expect(noMatch, findsOneWidget);
      expect(food.calls.where((c) => c.startsWith('record')), isEmpty);
    });

    testWidgets('xóa từ khóa sau khi cuộn xa trong kết quả: chạm được cả hai lối ngay', (tester) async {
      usePhoneViewport(tester);
      final food = FakeFoodRepository()
        ..recents = [for (var i = 1; i <= 8; i++) _recent(i, 'Cơm $i')]
        ..customs = [for (var i = 1; i <= 20; i++) _custom(i, 'Bánh $i')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await searchFor(tester, 'Bánh');
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Bánh 1 (100 g)').hitTestable(), findsNothing);
      await tester.tap(find.byTooltip('Xóa tìm kiếm'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Tạo món nhà nấu').hitTestable(), findsOneWidget);
      expect(find.text('Nhập theo nhãn').hitTestable(), findsOneWidget);
    });

    testWidgets('đang đọc hoặc lỗi lịch sử: cả hai lối tạo món vẫn dùng được', (tester) async {
      final food = _PendingRecents();
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      void checkEntries() {
        expect(find.text('Tạo món nhà nấu').hitTestable(), findsOneWidget);
        expect(find.text('Nhập theo nhãn').hitTestable(), findsOneWidget);
      }

      checkEntries();
      food.pending.complete(const Result.error(StorageException('lỗi đọc')));
      await tester.pumpAndSettle();
      expect(find.text('Thử lại'), findsOneWidget);
      checkEntries();
    });

    testWidgets('món gần đây có năng lượng ghi kèm đơn vị kcal (rà soát UX 04/12, mục 22)', (tester) async {
      final food = FakeFoodRepository()
        ..recents = [
          _recent(
            1,
            'Phở',
            lines: const [
              IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': 400}),
            ],
          ),
        ];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      expect(find.text('400 kcal'), findsOneWidget);
    });

    testWidgets('món gần đây, món đã lưu; tìm không thấy; bỏ lưu lỗi báo snack', (tester) async {
      final food = FakeFoodRepository()
        ..recents = [_recent(1, 'Phở')]
        ..customs = [_custom(7, 'Bánh tự nhập')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      expect(find.text('Gần đây'), findsOneWidget);
      expect(find.text('Phở · 1 bát'), findsOneWidget);
      expect(find.text('Bánh tự nhập (100 g)'), findsOneWidget);

      food.nextWriteError = const StorageException('đầy');
      await tester.tap(find.byTooltip('Tùy chọn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ lưu món này'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);

      food.customs = const [];
      await searchFor(tester, 'xyz');
      expect(find.text('Không thấy “xyz”. Thử tên khác hoặc nhập theo nhãn.'), findsOneWidget);

      // Đóng màn tìm: về món gần đây.
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(find.text('Không thấy “xyz”. Thử tên khác hoặc nhập theo nhãn.'), findsNothing);
      expect(find.text('Gần đây'), findsOneWidget);
    });

    testWidgets('thư viện hỏng: món gần đây và Nhập theo nhãn vẫn dùng được; tìm thì có dải báo lỗi', (tester) async {
      // Đặc tả audit-ux-2026-12, mục D (trước đây cả màn thành màn lỗi).
      const broken = 'Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng.';
      final food = FakeFoodRepository()
        ..libraryBroken = true
        ..recents = [_recent(1, 'Phở bò')];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      expect(find.text(broken), findsOneWidget, reason: 'cảnh báo trên ô tìm');
      expect(find.textContaining('Phở bò'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Nhập theo nhãn'), findsOneWidget);

      // Màn tìm phủ lên màn Ghi món: dải báo và Nhập theo nhãn có ở cả hai.
      await searchFor(tester, 'phở');
      expect(find.text(broken), findsNWidgets(2));
      expect(find.widgetWithText(ListTile, 'Nhập theo nhãn'), findsNWidgets(2));
    });

    testWidgets('chọn món gần đây trong màn tìm: đóng màn tìm, ghi ngay, ở lại Ghi món (đặc tả food-multi-log)', (
      tester,
    ) async {
      final food = FakeFoodRepository()..recents = [_recent(1, 'Phở')];
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  Navigator.of(context)
                      .push<void>(MaterialPageRoute(builder: (_) => AddFoodScreen(viewModel: _vm(food)))),
              child: const Text('Mở'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phở · 1 bát').last);
      await tester.pumpAndSettle();
      expect(food.calls.where((c) => c.startsWith('log:1:')), hasLength(1));
      expect(find.byType(AddFoodScreen), findsOneWidget);
      expect(find.byType(SearchBar).hitTestable(), findsOneWidget, reason: 'màn tìm đã đóng');
      expect(find.text('Đã ghi.'), findsOneWidget);
    });

    testWidgets('tên khẩu phần đã có số gam thì kết quả tìm không ghi số gam lần nữa (U4)', (tester) async {
      final food = FakeFoodRepository()
        ..libraryHits = const [
          FoodSummary(
            id: 'usda:1',
            kind: FoodKind.usdaSr,
            nameVi: 'Trứng gà luộc chín',
            nameEn: 'Egg, whole, cooked, hard-boiled',
            isEstimate: false,
            addedSugarKnown: true,
            defaultPortionId: 'usda:1:p0',
            defaultPortionLabel: '1 cỡ lớn (50 g)',
            defaultPortionGrams: 50,
            energyKcalPer100g: 155,
          ),
          FoodSummary(
            id: 'vn:1',
            kind: FoodKind.recipe,
            nameVi: 'Trứng rán',
            isEstimate: true,
            addedSugarKnown: true,
            defaultPortionId: 'vn:1:p0',
            defaultPortionLabel: 'Phần (2 quả)',
            defaultPortionGrams: 110,
            energyKcalPer100g: 190,
          ),
        ];
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'trung');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 cỡ lớn (50 g)'), findsOneWidget);
      expect(find.textContaining('(50 g) (50 g)'), findsNothing);
      expect(find.textContaining('Phần (2 quả) (110 g)'), findsOneWidget);
    });

    testWidgets('gõ dấu cách cuối trùng từ khóa đã tìm không gọi lại truy vấn', (tester) async {
      final food = FakeFoodRepository();
      final vm = _vm(food);
      await pumpScreen(tester, AddFoodScreen(viewModel: vm));
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'ca');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      final callsAfterCa = food.calls.where((c) => c.startsWith('library:')).length;
      await tester.enterText(find.byType(TextField).last, 'ca ');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(food.calls.where((c) => c.startsWith('library:')).length, callsAfterCa);
    });
  });
}
