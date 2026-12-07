// Chi tiết sản phẩm, danh sách thành phần: dòng "nhãn …" chỉ hiện khi số trên nhãn khác số app dùng để so với chuẩn
// (chủ dự án hỏi 07/12/2026 vì hai số trùng nhau trông như nhãn ghi khác hàm lượng thực tế).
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

const _multi = Product(4, 'Multi Vitamin', CountUnit.tablet, 1);

var _id = 0;

ProductIngredient _line(
  String nutrientId, {
  required double amount,
  required String unit,
  required double labelAmount,
  required String labelUnit,
}) => ProductIngredient(
  id: ++_id,
  productId: 4,
  nutrientId: nutrientId,
  freeName: null,
  form: 'unknown',
  amountPerServing: amount,
  unit: unit,
  labelAmount: labelAmount,
  labelUnit: labelUnit,
  isCompound: false,
  origin: IngredientOrigin.barcode,
  confirmed: true,
);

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
}
