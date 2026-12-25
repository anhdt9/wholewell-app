// Khẩu phần và Sửa món (PR 6.5b): FoodPortionViewModel (món đã lưu), EditFoodViewModel, bước − / +, ghi qua
// Command. Món thư viện đi qua test cũ dựng màn với dữ liệu thật (testPortionScreen).
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/portion_steps.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppIcons;
import 'package:wholewell/ui/food/view_models/edit_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/food_portion_view_model.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _at = DateTime(2026, 11, 29, 12);

CustomFood _custom({String unit = 'gói', double basis = 1}) => CustomFood(
  id: 7,
  name: 'Bánh',
  portionUnit: unit,
  labelBasisQty: basis,
  labelBasisUnit: unit,
  createdAt: _at,
  archived: false,
  lines: const [],
);

FoodEntry _entry({String? foodRef = 'fdc:1', String unit = 'Bát', double qty = 1}) => FoodEntry(
  id: 3,
  at: _at,
  day: dayKey(_at),
  meal: Meal.lunch,
  name: 'Cơm',
  foodRef: foodRef,
  portionUnit: unit,
  portionQty: qty,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: 'test',
  lines: const [],
);

void main() {
  test('bước − / +: gram, khẩu phần, đơn vị trên nhãn; gõ tay sai thành 0', () {
    expect(stepGramQty(90, 1), 100);
    expect(stepGramQty(100, 1), 150);
    expect(stepGramQty(120, -1), 100);
    expect(stepGramQty(15, -1), 10);
    expect(stepServingQty(0.5, -1), 0.5);
    expect(stepLabelQty(2, 1, unit: 'gói', labelBasisQty: 2), 2.5);
    expect(stepLabelQty(10, 1, unit: 'viên', labelBasisQty: 10), 11);
    expect(stepLabelQty(200, -1, unit: 'g', labelBasisQty: 100), 150);
    expect(parseQty('1,5'), 1.5);
    expect(parseQty('abc'), 0);
  });

  test('Khẩu phần món đã lưu: mặc định lượng trên nhãn, bước theo nhãn, lưu đúng lượng và bữa', () async {
    final food = FakeFoodRepository();
    final vm = FoodPortionViewModel.custom(
      food: food,
      settings: FakeSettingsRepository(),
      pack: testPack,
      custom: _custom(basis: 2),
      meal: Meal.snack,
      at: _at,
    );
    addTearDown(vm.dispose);
    expect(vm.qty, 2);
    expect(vm.unitLabel, 'gói');
    final rev = vm.qtyRevision;
    vm.step(1);
    expect(vm.qty, 2.5);
    expect(vm.qtyRevision, rev + 1);
    vm.setQtyText('3');
    expect(vm.qtyRevision, rev + 1);

    await vm.save.execute();
    expect(food.calls.last, 'recordCustom:7:3.0:snack');
    expect(vm.save.completed, isTrue);
  });

  test('Sửa món: món không còn trong thư viện thì báo; đổi khẩu phần, bữa; lưu và xóa', () async {
    final food = FakeFoodRepository();
    final journal = FakeJournalDayRepository();
    final vm = EditFoodViewModel(food: food, settings: FakeSettingsRepository(), journalDay: journal, entry: _entry());
    addTearDown(vm.dispose);
    await pumpEventQueue();
    expect(vm.missingFromLibrary, isTrue);

    vm
      ..step(1)
      ..setMeal(Meal.dinner);
    expect(vm.qty, 1.5);
    await vm.save.execute();
    expect(food.calls.last, 'update:3:1.5:Bát:dinner');

    journal.nextDeleteError = const StorageException('đầy');
    await vm.delete.execute();
    expect(vm.delete.error, isTrue);
    await vm.delete.execute();
    expect(journal.deleted, ['food:3']);
  });

  test('Sửa món đã lưu (custom:), món nhà nấu (home:): không tra thư viện, không báo món không còn', () async {
    for (final ref in ['custom:7', 'home:7']) {
      final food = FakeFoodRepository();
      final vm = EditFoodViewModel(
        food: food,
        settings: FakeSettingsRepository(),
        journalDay: FakeJournalDayRepository(),
        entry: _entry(foodRef: ref, unit: 'g', qty: 100),
      );
      addTearDown(vm.dispose);
      await pumpEventQueue();
      expect(vm.missingFromLibrary, isFalse, reason: ref);
      expect(food.calls, isEmpty, reason: ref);
      vm.step(1);
      expect(vm.qty, 150, reason: ref);
    }
  });

  testWidgets('màn Sửa món: lưu ý món không còn trong thư viện; nút − / + cập nhật ô nhập', (tester) async {
    final vm = EditFoodViewModel(
      food: FakeFoodRepository(),
      settings: FakeSettingsRepository(),
      journalDay: FakeJournalDayRepository(),
      entry: _entry(),
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, EditFoodScreen(viewModel: vm));
    expect(find.text('Món không còn trong thư viện hiện tại; chỉnh số lượng sẽ nhân theo tỷ lệ cũ.'), findsOneWidget);
    await tester.tap(find.byIcon(AppIcons.add));
    await tester.pump();
    expect(find.widgetWithText(TextField, '1,5'), findsOneWidget);
  });

  testWidgets('màn Sửa món: đổi sang giờ chưa tới thì báo dưới ô Giờ và không lưu (rà soát UX 04/12, mục 5)', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 13)), () async {
      final food = FakeFoodRepository();
      final vm = EditFoodViewModel(
        food: food,
        settings: FakeSettingsRepository(),
        journalDay: FakeJournalDayRepository(),
        entry: _entry(),
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, EditFoodScreen(viewModel: vm));
      expect(find.text('Giờ này chưa tới.'), findsNothing);

      await tester.tap(find.text('Giờ'));
      await tester.pumpAndSettle();
      await typePickedTime(tester, 23, 0);
      expect(find.text('Giờ này chưa tới.'), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(food.calls.where((c) => c.startsWith('update:')), isEmpty);
      expect(find.byType(EditFoodScreen), findsOneWidget);
    });
  });

  testWidgets('màn Sửa món là hộp thoại: sai số thì lỗi dưới ô; lưu hỏng giữ màn; ✕ sau khi sửa thì hỏi', (
    tester,
  ) async {
    final food = FakeFoodRepository()..recordResult = const Result.error(StorageException('đầy'));
    final vm = EditFoodViewModel(
      food: food,
      settings: FakeSettingsRepository(),
      journalDay: FakeJournalDayRepository(),
      entry: _entry(),
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, EditFoodScreen(viewModel: vm));

    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập số > 0'), findsOneWidget);
    expect(food.calls.where((c) => c.startsWith('update:')), isEmpty);

    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byType(EditFoodScreen), findsOneWidget);

    await closeDialog(tester);
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '2'), findsOneWidget);
  });
}
