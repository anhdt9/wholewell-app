// Thẻ EPA + DHA trong lượng dầu ở Chi tiết sản phẩm (docs/specs/omega3-purity.md, phương án A): chỉ phần trăm và cách
// tính, không đánh giá.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _fishOil = Product(4, 'Omega-3 Fish Oil', CountUnit.softgel, 1);

var _id = 0;

ProductIngredient _line(String name, double amount, String unit, {String? nutrientId}) => ProductIngredient(
  id: ++_id,
  productId: 4,
  nutrientId: nutrientId,
  freeName: nutrientId == null ? name : null,
  form: 'unknown',
  amountPerServing: amount,
  unit: unit,
  labelAmount: amount,
  labelUnit: unit,
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

Future<void> _open(WidgetTester tester, List<ProductIngredient> ingredients) async {
  usePhoneViewport(tester, size: const Size(400, 1600));
  final supplements = FakeSupplementRepository()
    ..setDetail(ProductDetail(product: _fishOil, ingredients: ingredients, boxes: const []));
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
}

void _expectNoVerdict() {
  for (final word in ['nên chọn', 'Nên chọn', 'nên cân nhắc', 'đạt chuẩn', 'tinh khiết cao', 'dầu thô', '50%+']) {
    expect(find.textContaining(word), findsNothing, reason: 'không đánh giá: "$word"');
  }
}

void main() {
  testWidgets('đủ số liệu: phần trăm, lượng EPA + DHA trong lượng dầu, Cách tính; không đánh giá', (tester) async {
    await _open(tester, [
      _line('EPA', 360, 'mg'),
      _line('DHA', 240, 'mg'),
      _line('Fish Oil', 1000, 'mg'),
      _line('Total Fat', 1.2, 'g'),
    ]);
    expect(find.text('EPA + DHA trong lượng dầu'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('600 mg trong 1.200 mg'), findsOneWidget);
    expect(find.textContaining('Chỉ có'), findsNothing);
    _expectNoVerdict();

    await tester.tap(find.text('Cách tính'));
    await tester.pumpAndSettle();
    expect(find.textContaining('chia cho số lớn hơn giữa Dầu cá và Tổng chất béo'), findsOneWidget);
    expect(find.textContaining('không phải chuẩn của cơ quan nào'), findsOneWidget);
  });

  testWidgets('nhãn thật: dòng chỉ có số trên nhãn, tên hóa học đầy đủ, vẫn tính được (58%)', (tester) async {
    ProductIngredient fromLabel(String name, double amount, String unit) => ProductIngredient(
      id: ++_id,
      productId: 4,
      nutrientId: null,
      freeName: name,
      form: 'unknown',
      amountPerServing: null,
      unit: null,
      labelAmount: amount,
      labelUnit: unit,
      isCompound: false,
      origin: IngredientOrigin.barcode,
      confirmed: true,
    );
    await _open(tester, [
      fromLabel('Total Fat', 1.5, 'g'),
      fromLabel('Polysaturated Fat', 1.5, 'g'),
      fromLabel('Fish Oil', 1360, 'mg'),
      fromLabel('Eicosapentaenoic Acid', 625, 'mg'),
      fromLabel('Docosahexaenoic Acid', 245, 'mg'),
      fromLabel('Other Omega-3 Fatty Acids', 82, 'mg'),
      fromLabel('Total Omega-3 Fatty Acids', 952, 'mg'),
    ]);
    expect(find.text('58%'), findsOneWidget);
    expect(find.text('870 mg trong 1.500 mg'), findsOneWidget);
    expect(find.text('Chưa đủ số liệu trên nhãn để tính'), findsNothing);
  });

  testWidgets('chỉ có EPA và thiếu dòng dầu: chưa đủ số liệu, nói thiếu gì', (tester) async {
    await _open(tester, [_line('EPA', 360, 'mg')]);
    expect(find.text('Chưa đủ số liệu trên nhãn để tính'), findsOneWidget);
    expect(find.text('Thiếu dòng Dầu cá hoặc Tổng chất béo'), findsOneWidget);
    expect(find.text('Chỉ có EPA trên nhãn'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    _expectNoVerdict();
  });

  testWidgets('EPA + DHA lớn hơn lượng dầu: số trên nhãn chưa khớp', (tester) async {
    await _open(tester, [_line('EPA', 900, 'mg'), _line('DHA', 600, 'mg'), _line('Dầu cá', 1000, 'mg')]);
    expect(find.text('Số trên nhãn chưa khớp, kiểm lại thành phần'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('sản phẩm không có dòng EPA hay DHA thì không có thẻ', (tester) async {
    await _open(tester, [_line('Kẽm', 15, 'mg', nutrientId: 'zinc'), _line('Fish Oil', 1000, 'mg')]);
    expect(find.text('EPA + DHA trong lượng dầu'), findsNothing);
  });

  testWidgets('chữ 200% ở 360 dp không tràn', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester, [_line('EPA', 360, 'mg'), _line('DHA', 240, 'mg'), _line('Fish Oil', 1000, 'mg')]);
    usePhoneViewport(tester, size: const Size(360, 2400));
    await tester.pumpAndSettle();
    expect(find.text('60%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
