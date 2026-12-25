// Dòng beta-caroten ghi theo khối lượng (đặc tả label-scan-inventory, mục B1.8): màn Xác nhận ghi lượng vitamin A được
// tính, bảng Sửa dòng có cách tính riêng với đơn vị mg, µg.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';

import '../../helpers/pump_app.dart';

// Dấu cách không ngắt: số và đơn vị không bị tách dòng.
const _massOption = 'Khối lượng beta-caroten (2\u00a0µg = 1\u00a0µg vitamin\u00a0A)';
const _betaOption = 'Beta-caroten (không tính giới hạn)';

EditableIngredient _beta({String form = NutrientForm.betaCaroteneMass, String? labelForm = 'Beta-Carotene'}) =>
    EditableIngredient(nutrientId: 'vitA', form: form, labelAmount: 6, labelUnit: LabelUnit.mg, labelForm: labelForm);

/// Mở màn Xác nhận với [lines]; trả hàm lấy các dòng đã gửi đi khi bấm "Tiếp tục".
Future<List<IngredientDraft> Function()> _open(WidgetTester tester, List<EditableIngredient> lines) async {
  usePhoneViewport(tester, size: const Size(400, 1600));
  final state = testApp();
  addTearDown(state.dispose);
  await state.start();
  List<IngredientDraft>? sent;
  await pumpApp(tester, state, testConfirmIngredientsScreen(state, lines, onConfirmed: (_, d) async => sent = d));
  return () => sent!;
}

Future<void> _pick(WidgetTester tester, String current, String option) async {
  await tester.tap(find.text(current).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Giá trị đang chọn của ô Đơn vị; null khi trống.
LabelUnit? _unit(WidgetTester tester) => tester.widget<DsDropdown<LabelUnit>>(find.byType(DsDropdown<LabelUnit>)).value;

void main() {
  testWidgets('màn Xác nhận: ghi rõ lượng vitamin A được tính; dòng ghi µg RAE giữ như cũ', (tester) async {
    await _open(tester, [
      _beta(),
      EditableIngredient(
        nutrientId: 'vitA',
        form: NutrientForm.betaCarotene,
        labelAmount: 900,
        labelUnit: LabelUnit.ugRae,
        labelForm: 'beta-carotene',
      ),
    ]);
    expect(find.text('6 mg · Beta-Carotene · tính là 3000\u00a0µg RAE'), findsOneWidget);
    expect(find.text('900 µg RAE · beta-carotene'), findsOneWidget);
  });

  testWidgets('nhãn không ghi chữ dạng (người dùng tự chọn): dùng tên dạng của app', (tester) async {
    await _open(tester, [_beta(labelForm: null)]);
    expect(find.text('6 mg · Beta-caroten · tính là 3000\u00a0µg RAE'), findsOneWidget);
  });

  testWidgets('bảng Sửa dòng giữ đơn vị mg; xác nhận thì lưu 3.000 µg RAE kèm số trên nhãn', (tester) async {
    final sent = await _open(tester, [_beta()]);
    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    expect(find.text(_massOption), findsOneWidget);
    expect(_unit(tester), LabelUnit.mg);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    final d = sent().single;
    expect((d.form, d.labelAmount, d.labelUnit), (NutrientForm.betaCaroteneMass, 6.0, 'mg'));
    expect((d.amountPerServing, d.unit), (3000.0, 'ug_RAE'));
  });

  testWidgets('đổi cách tính thì đơn vị không hợp bị bỏ trống; đổi lại thì về đơn vị trên nhãn', (tester) async {
    await _open(tester, [_beta()]);
    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    await _pick(tester, _massOption, _betaOption);
    expect(_unit(tester), isNull);
    // Không tự đổi 6 mg sang đơn vị khác: phải chọn đơn vị theo nhãn mới xác nhận được.
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn đơn vị theo nhãn.'), findsOneWidget);
    await _pick(tester, _betaOption, _massOption);
    expect(_unit(tester), LabelUnit.mg);
  });

  testWidgets('dòng vitamin A ghi mg chưa rõ dạng: chọn "Khối lượng beta-caroten" là đủ, không phải chọn lại đơn vị', (
    tester,
  ) async {
    final sent = await _open(tester, [_beta(form: NutrientForm.unknown, labelForm: null)]);
    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    await _pick(tester, 'Chưa rõ dạng', _massOption);
    expect(_unit(tester), LabelUnit.mg);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect((sent().single.form, sent().single.amountPerServing), (NutrientForm.betaCaroteneMass, 3000.0));
  });

  testWidgets('dòng chưa biết là chất nào: chọn Vitamin A rồi "Khối lượng beta-caroten" thì về đơn vị trên nhãn', (
    tester,
  ) async {
    await _open(tester, [EditableIngredient(freeName: 'Beta C', labelAmount: 6, labelUnit: LabelUnit.mg)]);
    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    await _pick(tester, 'Chất khác (không tính giới hạn)', 'Vitamin A');
    expect(_unit(tester), isNull);
    await _pick(tester, 'Chưa rõ dạng', _massOption);
    expect(_unit(tester), LabelUnit.mg);
  });

  test('đơn vị chọn được theo cách tính', () {
    final vm = ConfirmIngredientsViewModel(
      settings: testApp().settingsRepository,
      pack: testPack,
      initialLines: const [],
    );
    addTearDown(vm.dispose);
    expect(vm.allowedUnitsFor('vitA', isFree: false, form: NutrientForm.betaCaroteneMass), [
      LabelUnit.mg,
      LabelUnit.ug,
      LabelUnit.g,
    ]);
    for (final form in [NutrientForm.unknown, NutrientForm.retinol, NutrientForm.betaCarotene]) {
      expect(vm.allowedUnitsFor('vitA', isFree: false, form: form), [
        LabelUnit.ugRae,
        LabelUnit.ug,
        LabelUnit.iu,
      ], reason: form);
    }
  });
}
