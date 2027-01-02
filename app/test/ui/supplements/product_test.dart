// Chi tiết sản phẩm, Quản lý hộp, Thông tin sản phẩm (PR 6.7a): ViewModel và màn, dùng bản giả repository. Luồng thật
// (thêm sản phẩm, đặt lịch, lưu trữ) nằm ở test/schedule_reminders_test.dart, test/label_scan_inventory_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/supplements/view_models/product_boxes_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_boxes_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 29, 10);
final _today = dayKey(_now);

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1, barcode: '0123');

const _ingredient = ProductIngredient(
  id: 1,
  productId: 4,
  nutrientId: 'zinc',
  freeName: null,
  form: 'unknown',
  amountPerServing: 15,
  unit: 'mg',
  labelAmount: 15,
  labelUnit: 'mg',
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

ProductDetail _detail({List<StockBox> boxes = const []}) =>
    ProductDetail(product: _zinc, ingredients: const [_ingredient], boxes: boxes);

const _label = DsldProductDetail(
  dsldId: 1,
  barcode: '0123',
  productName: 'Zinc 15',
  brandName: 'Test',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
  suggestedUse: 'Uống 1 viên mỗi ngày.',
  otherIngredients: '',
  facts: [],
);

ProductDetailViewModel _detailVm(FakeSupplementRepository supplements, FakeScheduleRepository schedules) {
  final vm = ProductDetailViewModel(
    productId: 4,
    supplements: supplements,
    schedules: schedules,
    settings: FakeSettingsRepository(SettingsData.empty),
    dsld: FakeDsldRepository({'0123': _label}),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

ProductInfoInput _input({
  String name = 'Kẽm',
  String ups = '1',
  String usual = '',
  String box = '',
  String expiry = '',
  String barcode = '',
}) => (
  name: name,
  barcode: barcode,
  countUnit: CountUnit.tablet,
  unitsPerServing: ups,
  usualUnits: usual,
  boxRemaining: box,
  boxExpiry: expiry,
);

void main() {
  test('Thông tin sản phẩm: kiểm ô nhập; thêm mới trả mã; sửa không kiểm hộp; lỗi ghi trả lỗi', () async {
    final repo = FakeSupplementRepository();
    final create = ProductInfoViewModel(supplements: repo, ingredients: const []);
    addTearDown(create.dispose);
    expect(create.validate(_input(name: ' ')), ProductInfoError.nameRequired);
    expect(create.validate(_input(ups: '0')), ProductInfoError.servingsInvalid);
    expect(create.validate(_input(usual: '0')), ProductInfoError.usualInvalid);
    expect(create.validate(_input(box: '-1')), ProductInfoError.boxRemainingNegative);
    expect(create.validate(_input(box: '30', expiry: '13/2027')), ProductInfoError.expiryInvalid);
    expect(create.validate(_input(box: '30', expiry: '05/2027')), isNull);

    await create.save.execute(_input(name: ' Kẽm ', ups: '1,5', box: '30', expiry: '05/2027', barcode: ' 0123 '));
    expect((create.save.result! as Ok<int?>).value, 100);
    expect(repo.calls, ['addProduct:Kẽm:tablet:1.5:0123:0:30.0:2027-05']);

    final edit = ProductInfoViewModel(supplements: repo, editing: _zinc);
    addTearDown(edit.dispose);
    expect(edit.validate(_input(box: '-1')), isNull);
    await edit.save.execute(_input(name: 'Kẽm mới'));
    expect((edit.save.result! as Ok<int?>).value, isNull);
    expect(repo.calls.last, 'updateProduct:4:Kẽm mới:tablet:1.0:null');

    repo.nextWriteError = const StorageException('đầy');
    await edit.save.execute(_input());
    expect(edit.save.error, isTrue);
  });

  test('Quản lý hộp: chia còn hạn và hết hạn theo tháng hiện tại; thêm, sửa, xóa hộp', () async {
    await withClock(Clock.fixed(_now), () async {
      final repo = FakeSupplementRepository()
        ..setDetail(
          _detail(boxes: const [StockBox(1, 4, 10, null), StockBox(2, 4, 5, '2026-10'), StockBox(3, 4, 20, '2026-11')]),
        );
      final vm = ProductBoxesViewModel(supplements: repo, productId: 4);
      addTearDown(vm.dispose);
      expect(vm.validBoxes.map((b) => b.id), [1, 3]);
      expect(vm.expiredBoxes.map((b) => b.id), [2]);

      await vm.saveBox.execute((box: null, remaining: 30, expiryMonth: '2027-01'));
      await vm.saveBox.execute((box: const StockBox(1, 4, 10, null), remaining: 8, expiryMonth: null));
      await vm.deleteBox.execute(2);
      expect(repo.calls, ['addBox:4:30.0:2027-01', 'updateBox:1:8.0:null', 'deleteBox:2']);
    });
  });

  test(
    'Chi tiết sản phẩm: kho tính từ hộp khi chưa có trong danh sách, lịch hôm nay của sản phẩm, nhãn DSLD',
    () async {
      await withClock(Clock.fixed(_now), () async {
        final supplements = FakeSupplementRepository()..setDetail(_detail(boxes: const [StockBox(1, 4, 12, null)]));
        final schedules = FakeScheduleRepository()
          ..setDay(_today, (
            schedules: const [Schedule(1, 4, 480, 1, '2026-11-01', null), Schedule(2, 5, 480, 1, '2026-11-01', null)],
            occurrences: const [],
          ));
        final vm = _detailVm(supplements, schedules);
        await pumpEventQueue();
        expect(vm.summary!.validRemaining, 12);
        expect(vm.schedules.map((r) => r.schedule.id), [1]);
        expect(vm.label?.suggestedUse, 'Uống 1 viên mỗi ngày.');
        expect(vm.dayTimesConfirmed, isFalse);
        expect(vm.createEditInfo()..dispose(), isA<ProductInfoViewModel>());

        await vm.archive.execute();
        await vm.saveIngredients.execute(const []);
        expect(supplements.calls, ['archive:4', 'saveIngredients:4:0']);
      });
    },
  );

  test(
    'Chi tiết sản phẩm: mục Lịch có lịch còn đến hết hôm nay và lịch từ ngày mai, bỏ lịch xóa trước khi bắt đầu',
    () {
      withClock(Clock.fixed(_now), () {
        final tomorrow = nextDay(_today);
        final ending = Schedule(1, 4, 480, 1, '2026-11-01', tomorrow);
        final schedules = FakeScheduleRepository()
          ..setDay(_today, (schedules: [ending], occurrences: const []))
          ..setFrom(_today, [
            ending,
            const Schedule(2, 5, 480, 1, '2026-11-01', null), // sản phẩm khác
            Schedule(3, 4, 540, 1, tomorrow, null),
            Schedule(4, 4, 600, 1, tomorrow, tomorrow), // xóa trước khi bắt đầu
            const Schedule(5, 4, 720, 1, '2026-11-01', null),
          ]);
        final vm = _detailVm(FakeSupplementRepository()..setDetail(_detail()), schedules);
        expect(
          [for (final r in vm.schedules) (r.schedule.id, r.state)],
          [(1, ScheduleRowState.untilToday), (3, ScheduleRowState.fromTomorrow), (5, ScheduleRowState.current)],
        );
      });
    },
  );

  testWidgets('màn Chi tiết sản phẩm: lịch còn đến hết hôm nay không mở sửa; lịch từ ngày mai sửa được', (
    tester,
  ) async {
    final today = dayKey(clock.now());
    final tomorrow = nextDay(today);
    final ending = Schedule(1, 4, 480, 1, '2026-11-01', tomorrow);
    final schedules = FakeScheduleRepository()
      ..setDay(today, (schedules: [ending], occurrences: const []))
      ..setFrom(today, [ending, Schedule(3, 4, 540, 1, tomorrow, null)]);
    final vm = _detailVm(FakeSupplementRepository()..setDetail(_detail()), schedules);
    usePhoneViewport(tester, size: const Size(400, 1600));
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));

    final old = find.widgetWithText(ListTile, 'Mỗi ngày 1 viên lúc 08:00');
    expect(find.descendant(of: old, matching: find.text('Còn đến hết hôm nay')), findsOneWidget);
    expect(find.descendant(of: old, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
    expect(tester.widget<ListTile>(old).onTap, isNull);

    final next = find.widgetWithText(ListTile, 'Mỗi ngày 1 viên lúc 09:00');
    expect(find.descendant(of: next, matching: find.text('Từ ngày mai')), findsOneWidget);
    expect(find.descendant(of: next, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    expect(tester.widget<ListTile>(next).onTap, isNotNull);
    expect(find.text('Thêm lịch'), findsOneWidget);
  });

  testWidgets('màn Chi tiết sản phẩm: kho, thành phần, lịch, cách dùng trên nhãn; lưu trữ lỗi báo snack', (
    tester,
  ) async {
    final supplements = FakeSupplementRepository()..setDetail(_detail(boxes: const [StockBox(1, 4, 12, null)]));
    final schedules = FakeScheduleRepository()
      ..setDay(dayKey(clock.now()), (
        schedules: const [Schedule(1, 4, 480, 1, '2026-11-01', null)],
        occurrences: const [],
      ));
    final vm = _detailVm(supplements, schedules);
    usePhoneViewport(tester, size: const Size(400, 1600));
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
    expect(find.text('Kẽm 15'), findsOneWidget);
    expect(find.text('Còn 12\u00a0viên'), findsOneWidget);
    expect(find.text('Thành phần trong 1 viên (1)'), findsOneWidget);
    expect(find.text('Mỗi ngày 1 viên lúc 08:00'), findsOneWidget);
    expect(find.text('Thêm lịch'), findsOneWidget);
    expect(find.text('Cách dùng trên nhãn'), findsOneWidget);

    // "Sửa thành phần" là dòng bấm được có biểu tượng và mũi tên, không là nút chữ trông giống tiêu đề nhóm.
    final edit = find.widgetWithText(ListTile, 'Sửa thành phần');
    expect(find.descendant(of: edit, matching: find.byIcon(AppDuotone.edit.secondary)), findsOneWidget);
    expect(find.descendant(of: edit, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmIngredientsScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(ConfirmIngredientsScreen))).pop();
    await tester.pumpAndSettle();

    supplements.nextWriteError = const StorageException('lỗi');
    await tester.tap(find.text('Lưu trữ sản phẩm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu trữ'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
    expect(find.text('Kẽm 15'), findsOneWidget);
  });

  testWidgets('màn Chi tiết sản phẩm: mục Thành phần cùng kiểu mục nhãn, thu gọn sẵn, chạm để mở', (tester) async {
    final supplements = FakeSupplementRepository()..setDetail(_detail());
    final vm = _detailVm(supplements, FakeScheduleRepository());
    usePhoneViewport(tester, size: const Size(400, 1600));
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));

    final section = find.widgetWithText(ExpansionTile, 'Thành phần trong 1 viên (1)');
    final label = find.widgetWithText(ExpansionTile, 'Cách dùng trên nhãn');
    expect(section, findsOneWidget);
    expect(label, findsOneWidget);
    // Không còn là tiêu đề nhóm trơn: có mũi tên thu gọn như mục nhãn.
    expect(find.descendant(of: section, matching: find.byIcon(AppIcons.chevronDown)), findsOneWidget);
    expect(find.descendant(of: label, matching: find.byIcon(AppIcons.chevronDown)), findsOneWidget);
    // Không kẻ đường trên, dưới khi mở (như hai mục nhãn lúc thu gọn).
    for (final tile in [section, label]) {
      expect(tester.widget<ExpansionTile>(tile).shape, const Border());
      expect(tester.widget<ExpansionTile>(tile).collapsedShape, const Border());
    }
    // Lịch cần để ý nhất nên nằm trên Kho.
    expect(tester.getTopLeft(find.text('Lịch')).dy, lessThan(tester.getTopLeft(find.text('Kho')).dy));
    // Thu gọn sẵn như hai mục nhãn: chạm tiêu đề thì mở, chạm lại thì thu gọn.
    expect(find.text('Kẽm'), findsNothing);
    await tester.tap(find.text('Thành phần trong 1 viên (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm'), findsOneWidget);
    await tester.tap(find.text('Thành phần trong 1 viên (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Kẽm'), findsNothing);
  });

  testWidgets('màn Hộp: số còn lại âm báo lỗi dưới ô; lưu lỗi mở hộp thoại; lưu hộp mới', (tester) async {
    final repo = FakeSupplementRepository()..setDetail(_detail());
    final vm = ProductBoxesViewModel(supplements: repo, productId: 4);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductBoxesScreen(viewModel: vm));
    expect(find.text('Hộp'), findsOneWidget);
    expect(find.text('Kẽm 15'), findsOneWidget);
    expect(find.text('Chưa có hộp nào.'), findsOneWidget);

    await tester.tap(find.text('Thêm hộp'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '-2');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Số còn lại không được âm.'), findsOneWidget);

    repo.nextWriteError = const StorageException('lỗi');
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['addBox:4:30.0:null']);
    expect(find.text('Sửa hộp'), findsNothing);
  });

  testWidgets('màn Hộp: xóa hộp ngay, không hỏi; hiện "Đã xóa hộp" kèm Hoàn tác (rà soát UX 04/12, mục 4)', (
    tester,
  ) async {
    final repo = FakeSupplementRepository()..setDetail(_detail(boxes: const [StockBox(1, 4, 12, null)]));
    final vm = ProductBoxesViewModel(supplements: repo, productId: 4);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductBoxesScreen(viewModel: vm));

    await tester.tap(find.text('Còn 12\u00a0viên'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa hộp'), findsNothing);
    expect(find.text('Đã xóa hộp'), findsOneWidget);
    expect(repo.calls, ['deleteBox:1']);

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['deleteBox:1', 'restoreBox:1']);
  });

  testWidgets('màn Thông tin sản phẩm: có hạn dùng mà thiếu số còn lại thì báo, không lưu; mã vạch gõ bằng số '
      '(rà soát UX 04/12, mục 6 và 27)', (tester) async {
    final repo = FakeSupplementRepository();
    final vm = ProductInfoViewModel(supplements: repo);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
    expect(
      tester.widget<TextField>(find.widgetWithText(TextField, 'Mã vạch (tùy chọn)')).keyboardType,
      TextInputType.number,
    );

    await tester.enterText(find.widgetWithText(TextField, 'Tên sản phẩm'), 'Kẽm mới');
    await tester.enterText(find.widgetWithText(TextField, 'Lượng trên nhãn tính cho mấy viên?'), '1');
    final expiry = find.widgetWithText(TextField, 'Hạn dùng');
    await tester.ensureVisible(expiry);
    await tester.pumpAndSettle();
    await tester.enterText(expiry, '122027');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập số còn lại để lưu hạn dùng.'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('màn Thông tin sản phẩm: thiếu tên báo lỗi; sửa lỗi ghi thì ở lại và báo', (tester) async {
    final repo = FakeSupplementRepository();
    final vm = ProductInfoViewModel(supplements: repo, editing: _zinc);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
    expect(find.text('Sửa sản phẩm'), findsOneWidget);
    expect(find.text('Hộp đang mở (tùy chọn)'), findsNothing);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập tên sản phẩm.'), findsOneWidget);

    repo.nextWriteError = const StorageException('lỗi');
    await tester.enterText(find.byType(TextField).first, 'Kẽm mới');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });
}
