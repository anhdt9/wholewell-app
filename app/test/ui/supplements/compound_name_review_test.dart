// Nhãn chỉ ghi tên hợp chất khoáng ("Magnesium oxide 400 mg"): dòng cần kiểm, app không tự quy đổi; nhãn ghi kèm lượng
// của chính chất hay số % khớp thì không cần kiểm (kiểm toán 24/12/2026, D04; đặc tả label-scan-inventory, mục B1.8).
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';

import '../../helpers/pump_app.dart';

const _rowNote = 'Nhãn ghi tên hợp chất, số này có thể nhiều hơn lượng magie thật. Bấm Sửa để so với nhãn.';
const _editNote =
    'Số này có thể là của cả hợp chất, nhiều hơn lượng magie thật. Nhãn có ghi riêng lượng magie thì nhập số đó. '
    'Nếu không, bấm Xác nhận: app tính cả số này là magie.';

List<EditableIngredient> _dsld(List<(String ingredient, String amount, String unit, String form)> facts) =>
    DsldIngredientMapper.mapProduct(
      DsldProductDetail(
        dsldId: 1,
        barcode: '000000000000',
        productName: 'Thử',
        brandName: 'Hãng',
        servingSize: '1 Tablet(s)',
        supplementForm: 'Tablet',
        suggestedUse: '',
        otherIngredients: '',
        facts: [
          for (final (ingredient, amount, unit, form) in facts)
            DsldFact(ingredient: ingredient, category: 'mineral', amount: amount, unit: unit, dvGroup: '', form: form),
        ],
      ),
      testPack,
    ).ingredients;

void main() {
  Future<(ConfirmIngredientsViewModel, List<List<IngredientDraft>>)> open(
    WidgetTester tester,
    List<EditableIngredient> lines, {
    bool fromDsld = false,
  }) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    final vm = ConfirmIngredientsViewModel(
      settings: state.settingsRepository,
      pack: state.pack,
      initialLines: lines,
      fromDsld: fromDsld,
    );
    addTearDown(vm.dispose);
    final sent = <List<IngredientDraft>>[];
    await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, d) async => sent.add(d)));
    return (vm, sent);
  }

  List<EditableIngredient> read(List<String> rows) => [
    for (final p in SupplementLabelParser.parsePackage(rows).ingredients) EditableIngredient.fromParsed(p),
  ];

  testWidgets('chỉ ghi tên hợp chất: dòng cần kiểm có câu nhắc; nhập lượng nhãn ghi riêng rồi Xác nhận thì hết', (
    tester,
  ) async {
    final (vm, _) = await open(tester, read(const ['Magnesium oxide 400 mg']));
    expect(vm.reviewReason(vm.lines.single), IngredientReviewReason.compoundName);
    expect(find.text('400 mg · Magnesium oxide'), findsOneWidget);
    expect(find.text(_rowNote), findsOneWidget);
    vm.setAllConfirmed(true);
    expect(vm.allConfirmed, isFalse, reason: 'không duyệt theo loạt');

    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    expect(find.text(_editNote), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '400'), '241');
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.text(_rowNote), findsNothing);
    expect((vm.lines.single.labelAmount, vm.allConfirmed), (241, true));
    expect(vm.lines.single.labelForm, 'Magnesium oxide');
  });

  testWidgets('nhãn không ghi riêng lượng của chất: người dùng xác nhận thì giữ số trên nhãn, không quy đổi', (
    tester,
  ) async {
    final (vm, sent) = await open(tester, read(const ['Kẽm gluconat 70 mg']));
    expect(
      find.text('Nhãn ghi tên hợp chất, số này có thể nhiều hơn lượng kẽm thật. Bấm Sửa để so với nhãn.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect((vm.lines.single.labelAmount, vm.allConfirmed), (70, true));
    final draft = vm.drafts().single;
    expect((draft.nutrientId, draft.labelAmount, draft.isCompound, draft.confirmed), ('zinc', 70, false, true));
    expect(sent, isEmpty);
  });

  testWidgets('nhãn ghi kèm lượng của chính chất: lấy số đó, không cần kiểm', (tester) async {
    final (vm, _) = await open(tester, read(const ['Kẽm gluconat 70 mg (tương đương 10 mg kẽm)']));
    expect(find.text('10 mg · Kẽm gluconat'), findsOneWidget);
    expect(vm.reviewReason(vm.lines.single), isNull);
  });

  testWidgets('số % in cạnh lượng khớp chính lượng đó: là lượng của chất, không cần kiểm, không nhắc khi sửa', (
    tester,
  ) async {
    // 15 mg kẽm là 136% của 11 mg.
    final (vm, _) = await open(tester, read(const ['Zinc (zinc gluconate) 15 mg 136%']));
    expect(vm.lines.single.compoundNameOnly, isTrue);
    expect(vm.reviewReason(vm.lines.single), isNull);
    await tester.tap(find.byTooltip('Sửa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('của cả hợp chất'), findsNothing);
  });

  test('thư viện DSLD: tên dòng là tên hợp chất thì cần kiểm và hiện tên đó; dạng ở trường riêng thì không', () {
    final lines = _dsld(const [
      ('Magnesium Oxide', '500', 'mg', ''),
      ('Zinc Gluconate', '100', 'mg', 'Zinc'),
      ('Potassium', '99', 'mg', 'Potassium Citrate'),
      ('Selenium (as Selenomethionine)', '200', 'mcg', ''),
    ]);
    expect(
      [for (final l in lines) (l.nutrientId, l.labelAmount, l.compoundNameOnly, l.labelForm)],
      [
        ('magnesium', 500, true, 'Magnesium Oxide'),
        ('zinc', 100, true, 'Zinc Gluconate'),
        ('potassium', 99, false, 'Potassium Citrate'),
        ('selenium', 200, false, null),
      ],
    );
  });

  test('dòng đã lưu mở lại để sửa thì không hỏi lại', () {
    const saved = ProductIngredient(
      id: 1,
      productId: 1,
      nutrientId: 'magnesium',
      freeName: null,
      form: NutrientForm.unknown,
      amountPerServing: 400,
      unit: 'mg',
      labelAmount: 400,
      labelUnit: 'mg',
      isCompound: false,
      origin: IngredientOrigin.ocr,
      confirmed: true,
      labelForm: 'Magnesium oxide',
    );
    expect(EditableIngredient.fromSaved(saved).compoundNameOnly, isFalse);
  });
}
