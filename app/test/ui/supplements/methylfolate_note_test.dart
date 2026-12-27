// Màn sửa thành phần: folate ghi 5-MTHF theo µg có câu vì sao tính như axit folic (đặc tả
// kiem-toan-dinh-duong-quyet-dinh, mục 7).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';

import '../../helpers/pump_app.dart';

const _note = 'Nhãn không ghi µg\u00a0DFE, nên tính như axit folic.';

Future<void> _openEdit(WidgetTester tester, {required String labelForm, required LabelUnit unit, String? form}) async {
  usePhoneViewport(tester, size: const Size(400, 1600));
  final state = testApp();
  addTearDown(state.dispose);
  await state.start();
  await pumpApp(
    tester,
    state,
    testConfirmIngredientsScreen(state, [
      EditableIngredient(
        nutrientId: 'folate',
        form: form ?? NutrientForm.unknown,
        labelAmount: 400,
        labelUnit: unit,
        labelForm: labelForm,
      ),
    ], onConfirmed: (_, _) async {}),
  );
  await tester.tap(find.byTooltip('Sửa'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('5-MTHF theo µg: có câu; đổi chữ dạng thành Folic Acid thì hết', (tester) async {
    await _openEdit(tester, labelForm: 'L-5-Methyltetrahydrofolate', unit: LabelUnit.ug);
    expect(find.text(_note), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'L-5-Methyltetrahydrofolate'), 'Folic Acid');
    await tester.pumpAndSettle();
    expect(find.text(_note), findsNothing);
  });

  testWidgets('5-MTHF theo µg DFE (folate tự nhiên): không có câu', (tester) async {
    await _openEdit(tester, labelForm: 'L-Methylfolate', unit: LabelUnit.ugDfe, form: NutrientForm.naturalFolate);
    expect(find.text(_note), findsNothing);
  });

  testWidgets('axit folic theo µg: không có câu', (tester) async {
    await _openEdit(tester, labelForm: 'Folic Acid', unit: LabelUnit.ug, form: NutrientForm.folicAcid);
    expect(find.text(_note), findsNothing);
  });
}
