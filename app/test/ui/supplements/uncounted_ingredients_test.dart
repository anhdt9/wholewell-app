// Mục "Nhãn không ghi lượng" ở màn Xác nhận thành phần (đặc tả, thiết kế dong-nhan-khong-ghi-luong).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';

import '../../helpers/pump_app.dart';

const _calcium = UncountedIngredient(nutrientId: 'calcium', value: 8, labelForm: 'Calcium Carbonate');
const _sodium = UncountedIngredient(nutrientId: 'sodium', sign: '<', value: 40, unit: LabelUnit.mg);
final _jump = find.byKey(const ValueKey('confirm-uncounted-jump'));

void main() {
  late List<IngredientDraft>? saved;

  Future<ConfirmIngredientsViewModel> open(
    WidgetTester tester,
    List<UncountedIngredient> uncounted, {
    List<String> lines = const ['vitC'],
    Size size = const Size(400, 1600),
  }) async {
    saved = null;
    usePhoneViewport(tester, size: size);
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    final vm = ConfirmIngredientsViewModel(
      settings: state.settingsRepository,
      pack: state.pack,
      initialLines: [
        for (final id in lines) EditableIngredient(nutrientId: id, labelAmount: 1, labelUnit: LabelUnit.mg),
      ],
      uncounted: uncounted,
      fromDsld: true,
    );
    addTearDown(vm.dispose);
    await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, d) async => saved = d));
    return vm;
  }

  testWidgets('hiện tên chất và chữ trên nhãn; không tính vào số dòng, không chặn Xác nhận tất cả', (tester) async {
    await open(tester, const [_calcium, _sodium]);
    expect(find.text('Nhãn không ghi lượng (2)'), findsOneWidget);
    expect(find.text('App không tính các chất này vào tổng và cảnh báo. Thêm nếu bạn biết lượng.'), findsOneWidget);
    expect(find.text('Nhãn chỉ ghi 8%'), findsOneWidget);
    expect(find.text('Nhãn chỉ ghi <40\u00a0mg'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Nhãn chỉ ghi dưới 40\u00a0mg')), findsOneWidget);
    expect(find.text('Đã xác nhận 0/1 dòng'), findsOneWidget);
    expect(find.descendant(of: _jump, matching: find.text('2 chất không ghi lượng')), findsOneWidget);

    await tester.tap(find.text('Xác nhận tất cả (1)'));
    await tester.pumpAndSettle();
    expect([for (final d in saved!) d.nutrientId], ['vitC']);
  });

  testWidgets('Thêm: đã chọn chất, lượng trống, có câu nhãn ghi gì; nhập xong thì vào danh sách', (tester) async {
    final vm = await open(tester, const [_calcium, _sodium]);
    await tester.tap(find.bySemanticsLabel('Thêm Canxi'));
    await tester.pumpAndSettle();
    expect(find.text('Nhãn chỉ ghi 8%, không ghi lượng.'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Calcium Carbonate'), findsOneWidget);

    // Lượng để trống thì không xác nhận được.
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm dòng'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Lượng mỗi khẩu phần'), '80');
    await tester.tap(find.widgetWithText(TextField, 'Đơn vị'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mg').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();

    final added = vm.lines.last;
    expect(
      (added.nutrientId, added.labelAmount, added.labelUnit, added.confirmed),
      ('calcium', 80.0, LabelUnit.mg, true),
    );
    expect(vm.uncounted, [_sodium]);
    expect(find.text('Nhãn không ghi lượng (1)'), findsOneWidget);
    expect(vm.hasUnsavedChanges, isTrue);
  });

  testWidgets('đóng bảng Thêm dòng thì chất ở lại mục; nhãn ghi "<" có câu riêng', (tester) async {
    final vm = await open(tester, const [_sodium]);
    await tester.tap(find.bySemanticsLabel('Thêm Natri'));
    await tester.pumpAndSettle();
    expect(find.text('Nhãn chỉ ghi <40\u00a0mg, không ghi lượng chính xác.'), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(vm.uncounted, [_sodium]);
    expect(vm.lines, hasLength(1));
  });

  testWidgets('không có chất nào thì không có mục, không có dòng dưới bộ đếm', (tester) async {
    await open(tester, const []);
    expect(find.textContaining('Nhãn không ghi lượng'), findsNothing);
    expect(_jump, findsNothing);
  });

  testWidgets('sản phẩm chỉ có mục này: chưa có dòng nào, chưa tiếp tục được', (tester) async {
    await open(tester, const [_calcium], lines: const []);
    expect(find.text('Chưa có dòng thành phần nào.'), findsOneWidget);
    expect(find.text('Nhãn không ghi lượng (1)'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Tiếp tục')).onPressed, isNull);
  });

  testWidgets('chạm dòng dưới bộ đếm thì cuộn tới mục', (tester) async {
    await open(
      tester,
      const [_calcium, _sodium],
      lines: const ['vitC', 'vitE', 'thiamin', 'riboflavin', 'niacin', 'vitB6', 'iron', 'zinc', 'copper', 'manganese'],
      size: const Size(400, 800),
    );
    final header = find.text('Nhãn không ghi lượng (2)');
    expect(header.hitTestable(), findsNothing, reason: 'lúc mở mục nằm ngoài màn');
    await tester.tap(_jump);
    await tester.pumpAndSettle();
    expect(header.hitTestable(), findsOneWidget);
    await expectA11yGuidelines(tester);
  });

  testWidgets('chữ 200% ở 360 dp: mục và bảng Thêm dòng không tràn', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, const [_calcium, _sodium], size: const Size(360, 1600));
    await tester.ensureVisible(find.bySemanticsLabel('Thêm Natri'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Thêm Natri'));
    await tester.pumpAndSettle();
    expect(find.textContaining('không ghi lượng chính xác'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
