// Chi tiết sản phẩm, khối "Theo nhãn": số chính là số in trên nhãn; "App tính …" chỉ hiện khi app dùng số khác để so với
// chuẩn (chủ dự án hỏi 07/12/2026 vì hai số trùng nhau trông như nhãn ghi khác hàm lượng; đổi số chính 01/01/2027).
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
  if (find.textContaining('Xem thêm').evaluate().isEmpty) return;
  await tester.tap(find.textContaining('Xem thêm'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('app dùng đúng số trên nhãn thì không có dòng phụ; khác thì ghi "App tính", vitamin E kèm lý do', (
    tester,
  ) async {
    await _open(tester, [
      _line('vitA', amount: 860, unit: 'ug_RAE', labelAmount: 860, labelUnit: 'ugRae'),
      _line('vitC', amount: 100, unit: 'mg', labelAmount: 100, labelUnit: 'mg'),
      // Cùng số, chỉ khác cách gọi đơn vị.
      _line('niacin', amount: 20, unit: 'mg_NE', labelAmount: 20, labelUnit: 'mg'),
      _line('vitD', amount: 10, unit: 'ug', labelAmount: 400, labelUnit: 'iu'),
      _line('vitE', amount: 10, unit: 'mg', labelAmount: 20, labelUnit: 'mg'),
    ]);
    expect(find.text('860\u00a0µg\u00a0RAE'), findsOneWidget);
    expect(find.text('100\u00a0mg'), findsOneWidget);
    expect(find.text('20\u00a0mg'), findsNWidgets(2));
    expect(find.text('400\u00a0IU'), findsOneWidget);
    expect(find.text('App tính: 10\u00a0µg'), findsOneWidget);
    // Vitamin E nhãn không ghi tự nhiên hay tổng hợp: app tính như dạng tổng hợp.
    expect(find.text('App tính: 10\u00a0mg · dạng chưa rõ, tính như dạng tổng hợp'), findsOneWidget);
    expect(find.textContaining('App tính'), findsNWidgets(2));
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
    expect(find.text('Beta-caroten\nApp tính: 7500\u00a0µg\u00a0RAE'), findsOneWidget);
    expect(find.text('Beta-caroten\nApp tính: 3000\u00a0µg\u00a0RAE'), findsOneWidget);
    expect(find.text('Retinol'), findsOneWidget);
    expect(find.text('Tự nhiên (d-alpha)\nApp tính: 268\u00a0mg'), findsOneWidget);
    expect(find.text('Tổng hợp (dl-alpha)'), findsOneWidget);
    expect(find.text('Axit folic\nApp tính: 680\u00a0µg\u00a0DFE'), findsOneWidget);
    expect(find.text('Folate tự nhiên, methylfolate'), findsOneWidget);
    expect(find.text('Axit folic'), findsNothing);
    expect(find.textContaining('_'), findsNothing);
  });

  testWidgets('đúng thứ tự của nhãn, kể cả chất không có mức tham chiếu; dầu cá có dòng EPA + DHA', (tester) async {
    await _open(tester, [
      _free('Total Fat', 1, 'g'),
      _line('vitC', amount: 100, unit: 'mg', labelAmount: 100, labelUnit: 'mg'),
      _free('Fish Oil Concentrate', 1286, 'mg'),
      _free('Eicosapentaenoic Acid', 643, 'mg'),
      _free('Docosahexaenoic Acid', 257, 'mg'),
    ]);
    const names = ['Total Fat', 'Vitamin C', 'Fish Oil Concentrate', 'Eicosapentaenoic Acid', 'Docosahexaenoic Acid'];
    final rows = tester.widgetList<ListSubRow>(find.byType(ListSubRow)).where((r) => names.contains(r.title)).toList();
    expect([for (final r in rows) r.title], names);
    expect([for (final r in rows) r.subtitle], everyElement(isEmpty), reason: 'mỗi dòng không có dòng phụ');
    expect(find.text('EPA + DHA: 70% (900/1.286 mg)'), findsOneWidget);
  });
}
