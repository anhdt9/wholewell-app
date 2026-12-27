// Màn Nhập theo nhãn: hộp nhắc khi các số mâu thuẫn, câu đỏ dưới ô, ghi chú của niacin và vitamin E (thiết kế
// kiem-toan-dinh-duong-quyet-dinh, mục 4).
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/food/view_models/label_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/label_food_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

Future<FakeFoodRepository> _open(WidgetTester tester, {double height = 3200}) async {
  usePhoneViewport(tester, size: Size(400, height));
  final food = FakeFoodRepository();
  final vm = LabelFoodViewModel(
    food: food,
    settings: FakeSettingsRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 27)),
    pack: testPack,
    initialMeal: Meal.lunch,
    initialName: 'Bánh',
  );
  addTearDown(vm.dispose);
  await pumpScreen(tester, LabelFoodScreen(viewModel: vm));
  return food;
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  await tester.enterText(find.widgetWithText(TextFormField, label), value);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _addMicro(WidgetTester tester, String name) async {
  await _tap(tester, find.text('Thêm vi chất'));
  await tester.enterText(find.widgetWithText(TextField, 'Tìm vitamin, khoáng chất...'), name);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: find.byType(ListRow), matching: find.textContaining(name)).last);
  await tester.pumpAndSettle();
}

Finder get _save => find.widgetWithText(TextButton, 'Lưu');

/// Số và đơn vị nối bằng dấu cách không ngắt: so như dấu cách thường.
Finder _inDialog(String text) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.textContaining(RegExp('^${RegExp.escape(text).replaceAll(' ', '[ \u00a0]')}\$')),
);

void main() {
  testWidgets(
    'đường bổ sung hơn đường tổng: hộp nhắc ghi hai số; "Kiểm tra lại" thì chưa lưu, có câu đỏ, sửa ô thì mất',
    (tester) async {
      final food = await _open(tester);
      await _enter(tester, 'Carb', '20');
      await _enter(tester, 'Đường tổng', '2');
      await _enter(tester, 'Đường bổ sung', '12');
      await _tap(tester, _save);
      expect(_inDialog('Kiểm tra lại nhãn'), findsOneWidget);
      expect(_inDialog('Đường bổ sung 12 g lớn hơn đường tổng 2 g.'), findsOneWidget);
      expect(_inDialog('Số liệu cao bất thường, kiểm tra lại mg và µg.'), findsNothing);
      await expectA11yGuidelines(tester);

      await tester.tap(_inDialog('Kiểm tra lại'));
      await tester.pumpAndSettle();
      expect(food.calls, isEmpty);
      expect(find.text('Lớn hơn đường tổng. Kiểm tra lại nhãn.'), findsOneWidget);

      // Sửa ô nào trong cặp cũng bỏ câu đỏ; hết mâu thuẫn thì lưu thẳng.
      await _enter(tester, 'Đường tổng', '12');
      expect(find.text('Lớn hơn đường tổng. Kiểm tra lại nhãn.'), findsNothing);
      await _tap(tester, _save);
      expect(food.calls.single, startsWith('recordLabel:Bánh'));
    },
  );

  testWidgets('"Kiểm tra lại": bàn phím không mở lại, câu đỏ nằm trong màn (thử trên S24 27/12/2026)', (tester) async {
    await _open(tester, height: 800);
    await _enter(tester, 'Đường tổng', '2');
    await _enter(tester, 'Đường bổ sung', '12');
    await _enter(tester, 'Carb', '20');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Kiểm tra lại'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    final error = tester.getRect(find.text('Lớn hơn đường tổng. Kiểm tra lại nhãn.'));
    expect(error.top, greaterThan(0));
    expect(error.bottom, lessThan(800));
  });

  testWidgets('đường hơn carb: câu đỏ ở ô đường tổng; trống đường tổng thì ở ô đường bổ sung; "Vẫn lưu" thì lưu', (
    tester,
  ) async {
    final food = await _open(tester);
    await _enter(tester, 'Carb', '8');
    await _enter(tester, 'Đường tổng', '12');
    await _tap(tester, _save);
    expect(_inDialog('Đường tổng 12 g lớn hơn carb 8 g.'), findsOneWidget);
    await tester.tap(_inDialog('Kiểm tra lại'));
    await tester.pumpAndSettle();
    expect(find.text('Lớn hơn carb. Kiểm tra lại nhãn.'), findsOneWidget);

    await _enter(tester, 'Đường tổng', '');
    expect(find.text('Lớn hơn carb. Kiểm tra lại nhãn.'), findsNothing);
    await _enter(tester, 'Đường bổ sung', '12');
    await _tap(tester, _save);
    expect(_inDialog('Đường bổ sung 12 g lớn hơn carb 8 g.'), findsOneWidget);
    await tester.tap(_inDialog('Vẫn lưu'));
    await tester.pumpAndSettle();
    expect(food.calls.single, startsWith('recordLabel:Bánh'));
  });

  testWidgets('đường lệch 1 g do nhãn làm tròn: lưu thẳng', (tester) async {
    final food = await _open(tester);
    await _enter(tester, 'Carb', '8');
    await _enter(tester, 'Đường tổng', '9');
    await _enter(tester, 'Đường bổ sung', '10');
    await _tap(tester, _save);
    expect(find.byType(AlertDialog), findsNothing);
    expect(food.calls, hasLength(1));
  });

  testWidgets('folate: axit folic nhiều hơn tổng, kèm nghi nhầm mg và µg: một hộp nhắc cho cả hai', (tester) async {
    final food = await _open(tester);
    await _addMicro(tester, 'Folate');
    await _tap(tester, find.text('Folate').last);
    await tester.tap(find.text('Folate tổng (có tách axit folic)').last);
    await tester.pumpAndSettle();
    await _enter(tester, 'Lượng trên nhãn', '400');
    await _enter(tester, 'Trong đó axit folic (µg)', '4000');
    await _tap(tester, _save);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_inDialog('Kiểm tra lại nhãn'), findsOneWidget);
    expect(_inDialog('Axit folic 4000 µg nhiều hơn tổng folate 400 µg DFE.'), findsOneWidget);
    expect(_inDialog('Số liệu cao bất thường, kiểm tra lại mg và µg.'), findsOneWidget);
    await tester.tap(_inDialog('Kiểm tra lại'));
    await tester.pumpAndSettle();
    expect(find.text('Nhiều hơn tổng folate. Kiểm tra lại nhãn.'), findsOneWidget);
    await _enter(tester, 'Trong đó axit folic (µg)', '100');
    expect(find.text('Nhiều hơn tổng folate. Kiểm tra lại nhãn.'), findsNothing);
    await _tap(tester, _save);
    expect(food.calls, hasLength(1));
  });

  testWidgets('niacin và vitamin E có ghi chú tính cả lượng vào giới hạn; vitamin C không có', (tester) async {
    const note = 'Tính cả lượng này vào giới hạn an toàn, vì nhãn không tách phần thêm vào.';
    await _open(tester);
    await _addMicro(tester, 'Vitamin C');
    expect(find.text(note), findsNothing);
    await _addMicro(tester, 'Vitamin E');
    expect(find.text(note), findsOneWidget);
    await _addMicro(tester, 'niacin');
    expect(find.text(note), findsNWidgets(2));
  });
}
