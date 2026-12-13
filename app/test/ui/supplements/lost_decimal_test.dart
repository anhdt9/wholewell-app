// Số có thể thiếu dấu thập phân do OCR ("05", "042", ".35"): dòng "cần kiểm", số giữ như đọc được (chủ dự án duyệt
// 13/12/2026; đặc tả label-reading-accuracy, mục 4).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';

import '../../helpers/pump_app.dart';

ParsedIngredientLine _one(String row) => SupplementLabelParser.parsePackage([row]).ingredients.single;

void main() {
  test('bộ đọc: số 0 đầu hay dấu chấm đầu thì có thể thiếu dấu thập phân; số giữ như đọc được', () {
    for (final (row, amount) in const [
      ('Vitamin B6 (pyridoxine hydrochloride) 05 mg', 5.0),
      ('Vitamin B6 (as pyridoxine HCl) 042 mg', 42.0),
      ('Magnesium (from Algas calcareas) .35 mg', 0.35),
    ]) {
      final p = _one(row);
      expect((p.amount, p.lostDecimal), (amount, true), reason: row);
    }
    for (final row in const ['Vitamin B6 0.5 mg', 'Vitamin D 25 mcg', 'Vitamin B12 2.4 mcg 100%']) {
      expect(_one(row).lostDecimal, isFalse, reason: row);
    }
  });

  group('màn Xác nhận', () {
    Future<ConfirmIngredientsViewModel> open(WidgetTester tester, List<String> rows) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      final vm = ConfirmIngredientsViewModel(
        settings: state.settingsRepository,
        pack: state.pack,
        initialLines: [
          for (final p in SupplementLabelParser.parsePackage(rows).ingredients) EditableIngredient.fromParsed(p),
        ],
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
      return vm;
    }

    testWidgets('dòng cần kiểm kèm câu thiếu dấu thập phân; bảng Sửa dòng nhắc lại, xác nhận thì hết', (tester) async {
      final vm = await open(tester, const ['Vitamin B6 (pyridoxine hydrochloride) 05 mg']);
      expect(vm.reviewReason(vm.lines.single), IngredientReviewReason.lostDecimal);
      expect(find.text('Số này có thể thiếu dấu thập phân (vd. 05 là 0,5). Bấm Sửa để so với nhãn.'), findsOneWidget);

      await tester.tap(find.byTooltip('Sửa'));
      await tester.pumpAndSettle();
      expect(
        find.text('Số này có thể thiếu dấu thập phân (vd. 05 là 0,5). So số với nhãn rồi bấm Xác nhận.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(vm.reviewReason(vm.lines.single), isNull);
    });

    testWidgets('số % in trên nhãn khớp lượng đọc được thì không cần kiểm', (tester) async {
      // 0,5 mg vitamin B6 là 29% của 1,7 mg: ".5" đã đọc đúng.
      final vm = await open(tester, const ['Vitamin B6 .5 mg 29%']);
      expect(vm.lines.single.lostDecimal, isTrue);
      expect(vm.reviewReason(vm.lines.single), isNull);
    });
  });
}
