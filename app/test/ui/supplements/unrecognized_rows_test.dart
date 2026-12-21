// Mục "Chưa nhận ra" (đặc tả label-reading-accuracy mục 5; thiết kế: mục sau danh sách dòng, mỗi hàng một nút "Thêm"
// mở bảng Thêm dòng điền sẵn; xác nhận thì dòng vào danh sách chưa đánh dấu, hủy thì hàng giữ nguyên).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('bộ đọc', () {
    test('hàng có lượng mà không đọc ra tên vào "Chưa nhận ra"; hàng chữ ngay trên làm tên', () {
      final pkg = SupplementLabelParser.parsePackage(const [
        'Supplement Facts',
        'Vitamin C 90 mg 100%',
        'Coenzyme Q10',
        '100 mg',
        '50 mcg 13%',
      ]);
      expect(pkg.ingredients.map((l) => l.nutrientId), ['vitC']);
      expect(
        [for (final u in pkg.unrecognized) (u.text, u.name, u.amount, u.unit)],
        [('Coenzyme Q10 100 mg', 'Coenzyme Q10', 100.0, LabelUnit.mg), ('50 mcg 13%', '', 50.0, LabelUnit.ug)],
      );
    });

    test('phần ngoặc nêu lại lượng của dòng vừa đọc không vào "Chưa nhận ra"', () {
      final pkg = SupplementLabelParser.parsePackage(const ['Calcium 500 mg 38%', '(1,250 mg)']);
      expect(pkg.ingredients.map((l) => l.nutrientId), ['calcium']);
      expect(pkg.unrecognized, isEmpty);
    });
  });

  group('màn Xác nhận', () {
    const named = UnrecognizedRow(text: 'Coenzyme Q10 100 mg', name: 'Coenzyme Q10', amount: 100, unit: LabelUnit.mg);
    const bare = UnrecognizedRow(text: '50 mcg 13%', name: '', amount: 50, unit: LabelUnit.ug);

    Future<ConfirmIngredientsViewModel> open(WidgetTester tester, List<UnrecognizedRow> rows) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      final vm = ConfirmIngredientsViewModel(
        settings: state.settingsRepository,
        pack: state.pack,
        initialLines: [EditableIngredient(nutrientId: 'vitC', labelAmount: 90, labelUnit: LabelUnit.mg)],
        rawOcrLines: const ['Vitamin C 90 mg 100%', 'Coenzyme Q10', '100 mg', '50 mcg 13%'],
        unrecognized: rows,
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
      return vm;
    }

    testWidgets('mục hiện sau danh sách dòng, trước chữ đã đọc; không tính vào số đã xác nhận', (tester) async {
      await open(tester, const [named, bare]);
      expect(find.text('Chưa nhận ra (2)'), findsOneWidget);
      expect(find.text('Hàng có số trên nhãn nhưng app chưa biết là chất gì. Thêm nếu cần.'), findsOneWidget);
      final header = tester.getRect(find.text('Chưa nhận ra (2)'));
      expect(tester.getRect(find.text('Thêm dòng thành phần')).top, lessThan(header.top));
      expect(tester.getRect(find.textContaining('Chữ đã đọc từ ảnh')).top, greaterThan(header.top));
      expect(find.text('Đã xác nhận 0/1 dòng'), findsOneWidget);
      expect(find.bySemanticsLabel('Thêm Coenzyme Q10 100 mg'), findsOneWidget);
    });

    testWidgets('Thêm: bảng Thêm dòng điền sẵn tên, lượng, đơn vị; xác nhận thì dòng vào danh sách, đã đánh dấu', (
      tester,
    ) async {
      final vm = await open(tester, const [named, bare]);
      await tester.tap(find.bySemanticsLabel('Thêm Coenzyme Q10 100 mg'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm dòng'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Coenzyme Q10'), findsOneWidget);
      expect(find.widgetWithText(TextField, '100'), findsOneWidget);

      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa nhận ra (1)'), findsOneWidget);
      final added = vm.lines.last;
      expect(
        (added.freeName, added.labelAmount, added.labelUnit, added.confirmed),
        ('Coenzyme Q10', 100.0, LabelUnit.mg, true),
      );
      expect(vm.unrecognized, [bare]);
    });

    testWidgets('hủy bảng Thêm dòng thì hàng giữ nguyên; hết hàng thì mục ẩn', (tester) async {
      final vm = await open(tester, const [named]);
      await tester.tap(find.bySemanticsLabel('Thêm Coenzyme Q10 100 mg'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa nhận ra (1)'), findsOneWidget);
      expect(vm.lines, hasLength(1));

      await tester.tap(find.bySemanticsLabel('Thêm Coenzyme Q10 100 mg'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa nhận ra'), findsNothing);
    });
  });

  group('dòng "Còn {n} dòng chưa nhận ra" dưới bộ đếm (thiết kế ux-ra-soat-21-12, mục B)', () {
    const rows = [
      UnrecognizedRow(text: 'Coenzyme Q10 100 mg', name: 'Coenzyme Q10', amount: 100, unit: LabelUnit.mg),
      UnrecognizedRow(text: '50 mcg 13%', name: '', amount: 50, unit: LabelUnit.ug),
    ];

    Future<void> open(WidgetTester tester, List<UnrecognizedRow> unrecognized) async {
      usePhoneViewport(tester);
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      // Nhiều dòng để mục "Chưa nhận ra" nằm ngoài màn lúc mở.
      final vm = ConfirmIngredientsViewModel(
        settings: state.settingsRepository,
        pack: state.pack,
        initialLines: [
          for (final id in [
            'vitC',
            'vitD',
            'vitE',
            'vitK',
            'thiamin',
            'riboflavin',
            'niacin',
            'vitB6',
            'folate',
            'vitB12',
          ])
            EditableIngredient(nutrientId: id, labelAmount: 1, labelUnit: LabelUnit.mg),
        ],
        rawOcrLines: const ['Coenzyme Q10', '100 mg', '50 mcg 13%'],
        unrecognized: unrecognized,
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
    }

    testWidgets('có hàng chưa nhận ra: dòng dưới bộ đếm, chạm thì cuộn tới mục; không có thì không hiện', (
      tester,
    ) async {
      await open(tester, rows);
      final jump = find.byKey(const ValueKey('confirm-unrecognized-jump'));
      expect(find.descendant(of: jump, matching: find.text('Còn 2 dòng chưa nhận ra')), findsOneWidget);
      final header = find.text('Chưa nhận ra (2)');
      expect(header.hitTestable(), findsNothing, reason: 'lúc mở mục nằm ngoài màn');

      await tester.tap(jump);
      await tester.pumpAndSettle();
      expect(header.hitTestable(), findsOneWidget);
      await expectA11yGuidelines(tester);
    });

    testWidgets('không có hàng chưa nhận ra thì không có dòng', (tester) async {
      await open(tester, const []);
      expect(find.byKey(const ValueKey('confirm-unrecognized-jump')), findsNothing);
    });

    testWidgets('chữ 200% ở 360 dp: dòng không tràn', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, rows);
      expect(find.byKey(const ValueKey('confirm-unrecognized-jump')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
