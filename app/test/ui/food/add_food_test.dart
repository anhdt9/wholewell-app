// Ghi món (PR 6.5a): AddFoodViewModel và màn, dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _noon = DateTime(2026, 11, 29, 12, 10);

FoodEntry _recent(int id, String name) => FoodEntry(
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
  lines: const [],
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

AddFoodViewModel _vm(FakeFoodRepository food, {DateTime? day, SettingsData settings = SettingsData.empty}) {
  final vm = AddFoodViewModel(
    food: food,
    settings: FakeSettingsRepository(settings),
    viewedDay: InMemoryViewedDayRepository(initialDay: day ?? _noon),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  group('AddFoodViewModel', () {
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
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('Không thấy “xyz”. Thử tên khác hoặc nhập theo nhãn.'), findsOneWidget);
    });

    testWidgets('thư viện hỏng: chỉ còn nhập theo nhãn', (tester) async {
      final food = FakeFoodRepository()..libraryBroken = true;
      await pumpScreen(tester, AddFoodScreen(viewModel: _vm(food)));
      expect(find.text('Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Nhập theo nhãn'), findsOneWidget);
    });
  });
}
