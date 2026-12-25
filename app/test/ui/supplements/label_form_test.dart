// Dạng trên nhãn (đặc tả label-reading-accuracy mục 3; thiết kế: dòng phụ có dạng, ô chữ "Dạng trên nhãn" trong bảng
// Sửa dòng, chi tiết sản phẩm): bộ đọc lấy đúng chữ trên nhãn, chữ dạng chỉ để xem, không đổi cách tính.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

Map<String?, String?> _forms(List<String> rows) => {
  for (final l in SupplementLabelParser.parseLines(rows)) l.nutrientId ?? l.freeName: l.labelForm,
};

void main() {
  group('bộ đọc lấy dạng trên nhãn', () {
    test('trong ngoặc sau "as"/"from", "as" ngoài ngoặc, tên hợp chất trần', () {
      expect(
        _forms(const [
          'Thiamin (as thiamine HCl) 1.2 mg 100%',
          'Vitamin D3 (from cholecalciferol) 25 mcg (1,000 IU) 125%',
          'Zinc as zinc picolinate 8 mg 73%',
          'Calcium Carbonate 500 mg 38%',
        ]),
        {
          'thiamin': 'thiamine HCl',
          'vitD': 'cholecalciferol',
          'zinc': 'zinc picolinate',
          'calcium': 'Calcium Carbonate',
        },
      );
    });

    test('nhãn Việt: tên hợp chất viết kiểu Việt ("lactat", "clorid", "oxyd") là dạng', () {
      expect(
        _forms(const [
          'Magnesi lactat dihydrat 470 mg',
          'Pyridoxin hydroclorid 5 mg',
          'Calci carbonat 1250 mg',
          'Kẽm oxyd 10 mg',
          'Kali clorid 99 mg',
        ]),
        {
          'magnesium': 'Magnesi lactat dihydrat',
          'vitB6': 'Pyridoxin hydroclorid',
          'calcium': 'Calci carbonat',
          'zinc': 'Kẽm oxyd',
          'potassium': 'Kali clorid',
        },
      );
    });

    test('chữ dẫn, dấu đầu dòng trước tên không lẫn vào dạng', () {
      expect(
        _forms(const [
          'Thành phần (1 viên): Vitamin C 60 mg',
          'Thành phần: Magnesi lactat dihydrat 470 mg',
          'Mỗi viên chứa Pyridoxin hydroclorid 5 mg',
          '• Kẽm oxyd 10 mg',
          '- dl-alpha-tocopherol 450 mg', // nhãn DSLD 311347
          '1. Calci carbonat 1250 mg',
        ]),
        {
          'vitC': null,
          'magnesium': 'Magnesi lactat dihydrat',
          'vitB6': 'Pyridoxin hydroclorid',
          'zinc': 'Kẽm oxyd',
          'vitE': 'dl-alpha-tocopherol',
          'calcium': 'Calci carbonat',
        },
      );
    });

    test('không lấy số quy đổi, % hay tên vitamin trong ngoặc làm dạng', () {
      expect(
        _forms(const [
          'Vitamin D 25 mcg (1,000 IU) 125%',
          'Vitamin B12 (Cobalamin) 6 mcg 250%',
          'Vitamin C 90 mg (100%)',
        ]),
        {'vitD': null, 'vitB12': null, 'vitC': null},
      );
    });

    test('dạng ở hàng kế tiếp thì gắn vào dòng vừa đọc', () {
      expect(_forms(const ['Calcium 500 mg 38%', '(as calcium citrate)']), {'calcium': 'calcium citrate'});
    });
  });

  group('màn Xác nhận và bảng Sửa dòng', () {
    Future<List<IngredientDraft>?> open(WidgetTester tester, List<EditableIngredient> lines) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      List<IngredientDraft>? sent;
      await pumpApp(tester, state, testConfirmIngredientsScreen(state, lines, onConfirmed: (_, d) async => sent = d));
      return sent;
    }

    testWidgets('dòng phụ: dạng sau lượng; hợp chất thế chỗ tên tiếng Việt; chưa rõ cách tính thì "tính thận trọng"', (
      tester,
    ) async {
      await open(tester, [
        EditableIngredient(nutrientId: 'thiamin', labelAmount: 6, labelUnit: LabelUnit.mg, labelForm: 'thiamine HCl'),
        EditableIngredient(
          nutrientId: 'calcium',
          form: 'calcium_carbonate',
          isCompound: true,
          labelAmount: 500,
          labelUnit: LabelUnit.mg,
          labelForm: 'calcium carbonate',
        ),
        EditableIngredient(
          nutrientId: 'vitE',
          labelAmount: 15,
          labelUnit: LabelUnit.mg,
          labelForm: 'dl-alpha tocopheryl acetate',
        ),
        EditableIngredient(nutrientId: 'vitC', labelAmount: 90, labelUnit: LabelUnit.mg),
      ]);
      expect(find.text('6 mg · thiamine HCl'), findsOneWidget);
      expect(find.text('calcium carbonate · nhãn 500 → nguyên tố 200 mg'), findsOneWidget);
      expect(find.text('15 mg · dl-alpha tocopheryl acetate · tính thận trọng'), findsOneWidget);
      expect(find.text('90 mg'), findsOneWidget);
    });

    testWidgets('ô "Dạng trên nhãn" điền sẵn, xóa được, gõ mới; không đổi ô cách tính; Xác nhận gửi chữ dạng', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      List<IngredientDraft>? sent;
      await pumpApp(
        tester,
        state,
        testConfirmIngredientsScreen(state, [
          EditableIngredient(
            nutrientId: 'calcium',
            form: 'calcium_citrate',
            isCompound: true,
            labelAmount: 500,
            labelUnit: LabelUnit.mg,
            labelForm: 'calcium citrate',
          ),
        ], onConfirmed: (_, d) async => sent = d),
      );
      await tester.tap(find.byTooltip('Sửa'));
      await tester.pumpAndSettle();
      expect(find.text('Dạng trên nhãn (không bắt buộc)'), findsOneWidget);
      expect(find.text('Số trên nhãn tính theo'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'calcium citrate'), findsOneWidget);

      await tester.tap(find.byTooltip('Xóa dạng trên nhãn'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Xóa dạng trên nhãn'), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, 'Dạng trên nhãn (không bắt buộc)'),
        '  Calcium Citrate Malate ',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Calcium Citrate Malate · nhãn 500'), findsOneWidget);
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      final d = sent!.single;
      expect((d.labelForm, d.form, d.isCompound), ('Calcium Citrate Malate', 'calcium_citrate', true));
    });

    testWidgets(
      'dạng folate chọn được (chủ dự án duyệt 17/12/2026): chọn folate tự nhiên thì gửi dạng đó, bỏ lượng axit '
      'folic của nhãn',
      (tester) async {
        usePhoneViewport(tester, size: const Size(400, 1600));
        final state = testApp();
        addTearDown(state.dispose);
        await state.start();
        List<IngredientDraft>? sent;
        await pumpApp(
          tester,
          state,
          testConfirmIngredientsScreen(state, [
            EditableIngredient(nutrientId: 'folate', labelAmount: 400, labelUnit: LabelUnit.ugDfe, folicAcidUg: 240),
          ], onConfirmed: (_, d) async => sent = d),
        );
        await tester.tap(find.byTooltip('Sửa'));
        await tester.pumpAndSettle();
        expect(find.text('Folate tính theo'), findsOneWidget);
        await tester.tap(find.text('Chưa rõ dạng (tính thận trọng)').last);
        await tester.pumpAndSettle();
        expect(find.text('Axit folic (tính giới hạn)'), findsWidgets);
        await tester.tap(find.text('Folate tự nhiên, methylfolate (không tính giới hạn)').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xác nhận'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tiếp tục'));
        await tester.pumpAndSettle();
        final d = sent!.single;
        expect((d.nutrientId, d.form, d.folicAcidUg), ('folate', NutrientForm.naturalFolate, null));
      },
    );

    testWidgets('xóa hết chữ dạng thì gửi null', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      List<IngredientDraft>? sent;
      await pumpApp(
        tester,
        state,
        testConfirmIngredientsScreen(state, [
          EditableIngredient(nutrientId: 'vitC', labelAmount: 90, labelUnit: LabelUnit.mg, labelForm: 'ascorbic acid'),
        ], onConfirmed: (_, d) async => sent = d),
      );
      await tester.tap(find.byTooltip('Sửa'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Xóa dạng trên nhãn'));
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(sent!.single.labelForm, isNull);
    });
  });

  testWidgets('chi tiết sản phẩm: dạng trên nhãn đứng đầu dòng phụ; chất không mức tham chiếu chỉ ghi dạng', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    const product = Product(4, 'Multi', CountUnit.tablet, 1);
    final supplements = FakeSupplementRepository()
      ..setDetail(
        const ProductDetail(
          product: product,
          ingredients: [
            ProductIngredient(
              id: 1,
              productId: 4,
              nutrientId: 'vitD',
              freeName: null,
              form: 'unknown',
              amountPerServing: 25,
              unit: 'ug',
              labelAmount: 1000,
              labelUnit: 'iu',
              isCompound: false,
              origin: IngredientOrigin.ocr,
              confirmed: true,
              labelForm: 'cholecalciferol',
            ),
            ProductIngredient(
              id: 2,
              productId: 4,
              nutrientId: null,
              freeName: 'Fish Oil',
              form: 'unknown',
              amountPerServing: null,
              unit: null,
              labelAmount: 1000,
              labelUnit: 'mg',
              isCompound: false,
              origin: IngredientOrigin.ocr,
              confirmed: true,
              labelForm: 'triglyceride form',
            ),
          ],
          boxes: [],
        ),
      );
    final vm = ProductDetailViewModel(
      productId: 4,
      supplements: supplements,
      schedules: FakeScheduleRepository(),
      settings: FakeSettingsRepository(SettingsData.empty),
      dsld: FakeDsldRepository(const {}),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
    await tester.tap(find.textContaining('Thành phần'));
    await tester.pumpAndSettle();
    expect(find.text('cholecalciferol · nhãn 1000 IU'), findsOneWidget);
    expect(find.text('triglyceride form'), findsOneWidget);
  });
}
