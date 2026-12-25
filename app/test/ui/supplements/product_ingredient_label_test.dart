// Chi tiết sản phẩm, danh sách thành phần: dòng "nhãn …" chỉ hiện khi số trên nhãn khác số app dùng để so với chuẩn
// (chủ dự án hỏi 07/12/2026 vì hai số trùng nhau trông như nhãn ghi khác hàm lượng thực tế).
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _multi = Product(4, 'Multi Vitamin', CountUnit.tablet, 1);

var _id = 0;

ProductIngredient _line(
  String nutrientId, {
  required double amount,
  required String unit,
  required double labelAmount,
  required String labelUnit,
  String form = 'unknown',
}) => ProductIngredient(
  id: ++_id,
  productId: 4,
  nutrientId: nutrientId,
  freeName: null,
  form: form,
  amountPerServing: amount,
  unit: unit,
  labelAmount: labelAmount,
  labelUnit: labelUnit,
  isCompound: false,
  origin: IngredientOrigin.barcode,
  confirmed: true,
);

ProductIngredient _free(String name, double amount, String labelUnit) => ProductIngredient(
  id: ++_id,
  productId: 4,
  nutrientId: null,
  freeName: name,
  form: 'unknown',
  amountPerServing: null,
  unit: null,
  labelAmount: amount,
  labelUnit: labelUnit,
  isCompound: false,
  origin: IngredientOrigin.barcode,
  confirmed: true,
);

Future<void> _open(WidgetTester tester, List<ProductIngredient> ingredients) async {
  usePhoneViewport(tester, size: const Size(400, 1600));
  final supplements = FakeSupplementRepository()
    ..setDetail(ProductDetail(product: _multi, ingredients: ingredients, boxes: const []));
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
}

void main() {
  testWidgets('số trên nhãn trùng số so chuẩn thì không ghi "nhãn …"; khác thì ghi, vitamin E kèm lý do', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(400, 1600));
    final supplements = FakeSupplementRepository()
      ..setDetail(
        ProductDetail(
          product: _multi,
          ingredients: [
            _line('vitA', amount: 860, unit: 'ug_RAE', labelAmount: 860, labelUnit: 'ugRae'),
            _line('vitC', amount: 100, unit: 'mg', labelAmount: 100, labelUnit: 'mg'),
            _line('vitD', amount: 10, unit: 'ug', labelAmount: 400, labelUnit: 'iu'),
            _line('vitE', amount: 9.9, unit: 'mg', labelAmount: 20, labelUnit: 'mg'),
          ],
          boxes: const [],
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

    // Trùng nhau: chỉ còn số bên phải.
    expect(find.text('860 µg RAE'), findsOneWidget);
    expect(find.text('nhãn 860 µg RAE'), findsNothing);
    expect(find.text('100 mg'), findsOneWidget);
    expect(find.text('nhãn 100 mg'), findsNothing);
    // Đổi đơn vị: ghi số trên nhãn để thấy vì sao khác.
    expect(find.text('10 µg'), findsOneWidget);
    expect(find.text('nhãn 400 IU'), findsOneWidget);
    // Vitamin E nhãn không ghi tự nhiên hay tổng hợp: số so chuẩn tính như dạng tổng hợp.
    expect(find.text('9,9 mg'), findsOneWidget);
    expect(find.text('nhãn 20 mg · dạng chưa rõ, tính như dạng tổng hợp'), findsOneWidget);
    expect(find.textContaining('nhãn'), findsNWidgets(2));
  });

  // Dòng không có chữ nêu dạng (nhãn không ghi, hay người dùng tự chọn dạng): trước đây hiện mã nội bộ "beta_carotene".
  testWidgets('dạng do app xếp hiện bằng tên thường, không hiện mã nội bộ', (tester) async {
    await _open(tester, [
      _line('vitA', amount: 7500, unit: 'ug_RAE', labelAmount: 25000, labelUnit: 'iu', form: 'beta_carotene'),
      _line('vitA', amount: 3000, unit: 'ug_RAE', labelAmount: 6, labelUnit: 'mg', form: 'beta_carotene_mass'),
      _line('vitA', amount: 900, unit: 'ug_RAE', labelAmount: 900, labelUnit: 'ugRae', form: 'retinol'),
      _line('vitE', amount: 268, unit: 'mg', labelAmount: 400, labelUnit: 'iu', form: 'natural_2r'),
      _line('vitE', amount: 15, unit: 'mg', labelAmount: 15, labelUnit: 'mg', form: 'synthetic_2r'),
      _line('folate', amount: 680, unit: 'ug_DFE', labelAmount: 400, labelUnit: 'ug', form: 'folic_acid'),
      _line('folate', amount: 500, unit: 'ug_DFE', labelAmount: 500, labelUnit: 'ugDfe', form: 'natural_folate'),
      // Tên chất đã nói rõ dạng: không lặp lại.
      _line('folicAcid', amount: 300, unit: 'ug', labelAmount: 300, labelUnit: 'ug', form: 'folic_acid'),
      // Mã không có tên: không hiện gì.
      _line('magnesium', amount: 100, unit: 'mg', labelAmount: 100, labelUnit: 'mg', form: 'magnesium_citrate'),
    ]);
    expect(find.text('Beta-caroten · nhãn 25000 IU'), findsOneWidget);
    expect(find.text('Beta-caroten · nhãn 6 mg'), findsOneWidget);
    expect(find.text('Retinol'), findsOneWidget);
    expect(find.text('Tự nhiên (d-alpha) · nhãn 400 IU'), findsOneWidget);
    expect(find.text('Tổng hợp (dl-alpha)'), findsOneWidget);
    expect(find.text('Axit folic · nhãn 400 µg'), findsOneWidget);
    expect(find.text('Folate tự nhiên, methylfolate'), findsOneWidget);
    expect(find.text('Axit folic'), findsNothing);
    expect(find.textContaining('_'), findsNothing);
  });

  testWidgets('chất không có mức tham chiếu gom xuống cuối dưới một tiêu đề, mỗi dòng không còn dòng phụ', (
    tester,
  ) async {
    await _open(tester, [
      _free('Total Fat', 1, 'g'),
      _line('vitC', amount: 100, unit: 'mg', labelAmount: 100, labelUnit: 'mg'),
      _free('Eicosapentaenoic Acid', 643, 'mg'),
      _free('Docosahexaenoic Acid', 257, 'mg'),
    ]);
    expect(find.text('Không có mức tham chiếu'), findsOneWidget, reason: 'một tiêu đề cho cả nhóm');
    final header = tester.getRect(find.text('Không có mức tham chiếu'));
    expect(tester.getRect(find.text('Vitamin C')).top, lessThan(header.top), reason: 'chất có mức tham chiếu trước');
    for (final name in ['Total Fat', 'Eicosapentaenoic Acid', 'Docosahexaenoic Acid']) {
      final tile = find.widgetWithText(ListSubRow, name);
      expect(tester.getRect(tile).top, greaterThan(header.top), reason: '$name dưới tiêu đề');
      expect(tester.widget<ListSubRow>(tile).subtitle, isNull, reason: '$name một dòng');
    }
  });

  testWidgets('sản phẩm chỉ có chất không mức tham chiếu (dầu cá): tiêu đề một lần, dòng EPA + DHA vẫn có', (
    tester,
  ) async {
    await _open(tester, [
      _free('Total Fat', 1, 'g'),
      _free('Fish Oil Concentrate', 1286, 'mg'),
      _free('Eicosapentaenoic Acid', 643, 'mg'),
      _free('Docosahexaenoic Acid', 257, 'mg'),
    ]);
    expect(find.text('Không có mức tham chiếu'), findsOneWidget);
    expect(find.text('EPA + DHA: 70% (900/1.286 mg)'), findsOneWidget);
  });
}
