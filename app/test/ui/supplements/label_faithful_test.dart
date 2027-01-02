// Thông tin sản phẩm đúng như nhãn (docs/specs/dung-nhu-nhan.md, docs/design/dung-nhu-nhan.md): khối "Theo nhãn", "Bạn
// uống" ở Chi tiết sản phẩm; màn "Sửa sản phẩm" gộp thông tin và thành phần. Hàng của nhãn ở label_panel_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show LabelUnit;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/edit_ingredient_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../../testing/label_serving_samples.dart';
import '../../helpers/pump_app.dart';

DsldFact _fact(String name, String amount, String unit, {String form = '', String category = 'other', int level = 0}) =>
    DsldFact(ingredient: name, category: category, amount: amount, unit: unit, dvGroup: '', form: form, level: level);

DsldProductDetail _label(List<DsldFact> facts) => DsldProductDetail(
  dsldId: 9,
  barcode: calciumBarcode,
  productName: 'Multi',
  brandName: 'Test',
  servingSize: '1 Capsule(s)',
  supplementForm: 'Capsule',
  suggestedUse: 'Take one (1) capsule daily with food.',
  otherIngredients: 'Cellulose',
  facts: facts,
);

Future<int> _add(AppBootstrap app, DsldProductDetail label, {double units = 1}) async {
  final id = await app.journal.addProduct('Canxi', CountUnit.capsule, units, barcode: calciumBarcode);
  await app.journal.saveProductIngredients(id, draftsOf(label, testPack));
  return id;
}

ProductDetailViewModel _detail(AppBootstrap app, int id, DsldProductDetail label) {
  final vm = ProductDetailViewModel(
    productId: id,
    supplements: app.supplementRepository,
    schedules: app.scheduleRepository,
    settings: app.settingsRepository,
    dsld: FakeDsldRepository({calciumBarcode: label}),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Dòng [title] trong khối có tiền tố khóa [block] ("label", "usage"): (giá trị, dòng phụ).
(String?, String?) _row(WidgetTester tester, String block, String title) {
  final rows = find.descendant(
    of: find.byWidgetPredicate((w) => '${w.key}'.contains("'$block-")),
    matching: find.byType(ListSubRow),
  );
  final row = tester.widgetList<ListSubRow>(rows).singleWhere((r) => r.title == title);
  final sub = row.subtitle;
  return (row.value, sub == null || sub.isEmpty ? null : sub);
}

String? _firstRow(WidgetTester tester, String title) =>
    tester.widgetList<ListSubRow>(find.byType(ListSubRow)).firstWhere((r) => r.title == title).value;

Finder _field(String label) => find.widgetWithText(TextField, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  void tall(WidgetTester tester) => usePhoneViewport(tester, size: const Size(400, 2000));

  group('Theo nhãn', () {
    testWidgets('số chính là số in trên nhãn; "App tính" chỉ hiện khi app dùng số khác', (tester) async {
      tall(tester);
      final app = testApp();
      final label = _label([
        _fact('Vitamin D', '400', 'IU', category: 'vitamin'),
        _fact('Calcium Carbonate', '30.25', 'mg', category: 'mineral'),
        _fact('Zinc', '15', 'mg', category: 'mineral', form: 'Zinc Citrate'),
        _fact('Copper', '1', 'mg', category: 'mineral'),
      ]);
      final id = await _add(app, label);
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, label)));
      expect(_row(tester, 'label', 'Vitamin D'), ('400\u00a0IU', 'App tính: 10\u00a0µg'));
      final (amount, sub) = _row(tester, 'label', 'Canxi');
      expect(amount, '30,25\u00a0mg', reason: 'không làm tròn số trên nhãn');
      expect(sub, contains('App tính: 12,1\u00a0mg canxi'));
      expect(_row(tester, 'label', 'Kẽm'), ('15\u00a0mg', 'Zinc Citrate'));
      await _tap(tester, find.text('Xem thêm 1 chất'));
      expect(_row(tester, 'label', 'Đồng'), ('1\u00a0mg', null), reason: '1000 µg là cùng lượng');
    });

    testWidgets('nhãn ghi 2,5 µg: không có dòng phụ', (tester) async {
      tall(tester);
      final app = testApp();
      final id = await _add(app, calciumLabel());
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, calciumLabel())));
      expect(_row(tester, 'label', 'Vitamin D'), ('2,5\u00a0µg', null));
      expect(find.textContaining('App tính'), findsNothing);
    });

    testWidgets('"Nhãn còn ghi": chỉ các hàng chưa có ở trên, nguyên văn, đúng thứ tự; ẩn calo thì bỏ năng lượng', (
      tester,
    ) async {
      tall(tester);
      final app = testApp();
      final label = _label([
        _fact('Calories', '5', 'Calorie(s)'),
        _fact('Total Carbohydrates', '<1', 'Gram(s)'),
        _fact('Vitamin D', '400', 'IU', category: 'vitamin', form: 'Cholecalciferol'),
        _fact('Herbal Blend', '350', 'mg'),
        _fact('Ginger Root', '', '', level: 1),
      ]);
      final id = await _add(app, label);
      final vm = _detail(app, id, label);
      await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
      expect(find.text('Ginger Root'), findsNothing, reason: 'thu gọn sẵn');
      await _tap(tester, find.text('Nhãn còn ghi'));
      const rows = ['Calories', 'Total Carbohydrates', 'Herbal Blend', 'Ginger Root'];
      final tops = [for (final r in rows) tester.getTopLeft(find.text(r).last).dy];
      expect(tops, [...tops]..sort());
      expect(find.text('1 Capsule(s)'), findsNothing, reason: 'đã có ở dòng Khẩu phần');
      expect(find.text('400\u00a0IU'), findsOneWidget, reason: 'không ghi lại chất đã có ở trên');
      expect(find.text('<1\u00a0g'), findsOneWidget);

      await app.settingsRepository.setHideCalories(true);
      await tester.pumpAndSettle();
      expect(find.text('Calories'), findsNothing);
      expect(find.text('Ginger Root'), findsOneWidget);
    });

    testWidgets('không có trong thư viện: chỉ các dòng đã xác nhận; chưa có thành phần thì nói rõ', (tester) async {
      tall(tester);
      final app = testApp();
      final id = await app.journal.addProduct('Kẽm', CountUnit.tablet, 2);
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, calciumLabel())));
      expect(_firstRow(tester, 'Khẩu phần'), '2\u00a0viên');
      expect(find.text('Chưa có thành phần'), findsOneWidget);
      expect(find.text('Nhãn còn ghi'), findsNothing);
      expect(find.text('Chưa có lịch uống'), findsOneWidget);
      expect(find.text('Mỗi ngày theo lịch'), findsNothing);
    });

    testWidgets('trên 3 chất: 3 chất đầu rồi "Xem thêm 4 chất" mở tại chỗ', (tester) async {
      tall(tester);
      final app = testApp();
      final label = _label([
        for (final (name, amount) in [
          ('Vitamin C', '60'),
          ('Calcium', '200'),
          ('Iron', '8'),
          ('Magnesium', '50'),
          ('Zinc', '5'),
          ('Copper', '1'),
          ('Manganese', '2'),
        ])
          _fact(name, amount, 'mg', category: name == 'Vitamin C' ? 'vitamin' : 'mineral'),
      ]);
      final id = await _add(app, label);
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, label)));
      expect(find.text('Sắt'), findsOneWidget);
      expect(find.text('Magie'), findsNothing);
      await _tap(tester, find.text('Xem thêm 4 chất'));
      expect(find.text('Mangan'), findsOneWidget);
      expect(find.textContaining('Xem thêm'), findsNothing);
    });
  });

  group('Bạn uống', () {
    testWidgets('cũng chỉ 3 chất đầu, mở riêng với khối Theo nhãn (chủ dự án yêu cầu 02/01/2027)', (tester) async {
      tall(tester);
      final app = testApp();
      final label = _label([
        for (final (name, amount) in [('Calcium', '200'), ('Magnesium', '50'), ('Zinc', '5'), ('Copper', '1')])
          _fact(name, amount, 'mg', category: 'mineral'),
      ]);
      final id = await _add(app, label);
      await app.journal.addSchedule(id, 8 * 60, 1, validFrom: dayKey(clock.now()));
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, label)));
      for (final name in ['Magie', 'Kẽm']) {
        expect(find.text(name), findsNWidgets(2), reason: '$name ở cả hai khối');
      }
      expect(find.text('Đồng'), findsNothing);
      expect(find.text('Xem thêm 1 chất'), findsNWidgets(2));
      await _tap(tester, find.text('Xem thêm 1 chất').first);
      expect(find.text('Đồng'), findsOneWidget, reason: 'chỉ khối vừa mở');
      expect(find.text('Xem thêm 1 chất'), findsOneWidget);
    });

    testWidgets('nhãn 1 viên 200 mg, lịch 2 viên × 2 lần: 4 viên, 800 mg; đổi lịch thì Theo nhãn không đổi', (
      tester,
    ) async {
      tall(tester);
      final app = testApp();
      final id = await _add(app, calciumLabel());
      for (final hour in [8, 20]) {
        await app.journal.addSchedule(id, hour * 60, 2, validFrom: dayKey(clock.now()));
      }
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, calciumLabel())));
      expect(_firstRow(tester, 'Khẩu phần'), '1\u00a0viên nang');
      expect(_row(tester, 'label', 'Canxi'), ('200\u00a0mg', null));
      expect(_firstRow(tester, 'Mỗi ngày theo lịch'), '4\u00a0viên nang');
      expect(_row(tester, 'usage', 'Canxi'), ('800\u00a0mg', null));
      expect(_row(tester, 'usage', 'Vitamin D'), ('10\u00a0µg', null));
      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      final tops = [
        for (final t in ['Bạn uống', 'Mỗi ngày theo lịch', 'Thêm lịch', 'Kho', 'Theo nhãn', 'Quản lý']) top(t),
      ];
      expect(tops, [...tops]..sort());
      expect(find.ancestor(of: find.text('Mỗi ngày theo lịch'), matching: find.byType(GroupCard)), findsOneWidget);
      expect(find.text('Nhãn còn ghi'), findsNothing, reason: 'mọi hàng của nhãn đã có ở trên');

      await app.journal.addSchedule(id, 12 * 60, 1, validFrom: dayKey(clock.now()));
      await tester.pumpAndSettle();
      expect(_row(tester, 'usage', 'Canxi'), ('1000\u00a0mg', null));
      expect(_row(tester, 'label', 'Canxi'), ('200\u00a0mg', null));
    });

    testWidgets('ngày khác nhau: "Ngày uống nhiều nhất"', (tester) async {
      tall(tester);
      final app = testApp();
      final id = await _add(app, calciumLabel());
      final today = dayKey(clock.now());
      await app.journal.addSchedule(id, 480, 1, validFrom: today);
      await app.journal.addSchedule(id, 1200, 2, validFrom: today, weekdays: 4);
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, calciumLabel())));
      expect(_firstRow(tester, 'Ngày uống nhiều nhất'), '3\u00a0viên nang');
      expect(find.text('Mỗi ngày theo lịch'), findsNothing);
      expect(_row(tester, 'usage', 'Canxi'), ('600\u00a0mg', null));
    });
  });

  group('Sửa sản phẩm', () {
    testWidgets('sửa tên và lượng một chất, một lần Lưu: cả hai được ghi', (tester) async {
      tall(tester);
      final app = testApp();
      final id = await _add(app, calciumLabel());
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, calciumLabel())));
      await _tap(tester, find.text('Sửa sản phẩm'));
      expect(find.byType(ProductInfoScreen), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);

      await tester.enterText(_field('Tên sản phẩm'), 'Canxi mới');
      await _tap(tester, find.widgetWithText(ListRow, 'Canxi'));
      await tester.enterText(_field('Lượng mỗi khẩu phần'), '250');
      await _tap(tester, find.text('Xác nhận'));
      expect(find.text('250 mg'), findsOneWidget);
      expect(find.text('Mỗi lần uống'), findsNothing, reason: 'màn sửa chỉ đính chính theo sản phẩm thật');

      await _tap(tester, find.text('Lưu'));
      expect(find.byType(ProductInfoScreen), findsNothing);
      final saved = await app.journal.productDetail(id);
      expect(saved.product.name, 'Canxi mới');
      expect([for (final i in saved.ingredients) (i.nutrientId, i.labelAmount)], [('calcium', 250), ('vitD', 2.5)]);
      expect(_row(tester, 'label', 'Canxi'), ('250\u00a0mg', null));
    });

    testWidgets('dòng hợp chất: số và đơn vị của nhãn, lượng nguyên tố đổi đúng đơn vị kể cả khi nhãn ghi gam', (
      tester,
    ) async {
      tall(tester);
      final label = _label([_fact('Calcium Carbonate', '1.25', 'Gram(s)', category: 'mineral')]);
      final vm = _editVm(FakeSupplementRepository(), savedIngredientsOf(label, testPack));
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      expect(find.text('Canxi carbonat (40%) · nhãn 1,25 g → nguyên tố 500 mg'), findsOneWidget);
    });

    testWidgets('xóa một dòng trong màn sửa dòng, thêm một dòng', (tester) async {
      tall(tester);
      final app = testApp();
      final id = await _add(app, calciumLabel());
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id, calciumLabel())));
      await _tap(tester, find.text('Sửa sản phẩm'));
      await _tap(tester, find.widgetWithText(ListRow, 'Vitamin D'));
      await _tap(tester, find.text('Xóa dòng'));
      expect(find.byType(EditIngredientScreen), findsNothing);
      expect(find.widgetWithText(ListRow, 'Vitamin D'), findsNothing);

      await _tap(tester, find.text('Thêm dòng thành phần'));
      expect(find.text('Xóa dòng'), findsNothing);
      await pickFromDropdown(tester, find.byType(DsDropdown<String>).first, 'Kẽm');
      await tester.enterText(_field('Lượng mỗi khẩu phần'), '5');
      await pickFromDropdown(tester, find.byType(DsDropdown<LabelUnit>), 'mg');
      await _tap(tester, find.text('Xác nhận'));
      await _tap(tester, find.text('Lưu'));
      final saved = await app.journal.productDetail(id);
      expect([for (final i in saved.ingredients) (i.nutrientId, i.labelAmount)], [('calcium', 200), ('zinc', 5)]);
    });

    test('ghi thành phần lỗi thì tên, số viên cũng không đổi', () async {
      final app = testApp();
      final id = await _add(app, calciumLabel());
      final r = await app.supplementRepository.updateProduct(
        id,
        name: 'Tên mới',
        countUnit: CountUnit.capsule,
        unitsPerServing: 2,
        // Dòng không có chất lẫn tên: CSDL từ chối.
        ingredients: const [IngredientDraft(amountPerServing: 1)],
      );
      expect(r, isA<Err<void>>());
      final saved = await app.journal.productDetail(id);
      expect((saved.product.name, saved.product.unitsPerServing), ('Canxi', 1));
      expect(saved.ingredients, hasLength(2));
    });

    testWidgets('lưu lỗi: hộp thoại, chữ và dòng đã sửa còn nguyên; lưu lại được', (tester) async {
      tall(tester);
      final repo = FakeSupplementRepository();
      final vm = _editVm(repo, savedIngredientsOf(calciumLabel(), testPack));
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      await _tap(tester, find.widgetWithText(ListRow, 'Vitamin D'));
      await _tap(tester, find.text('Xóa dòng'));
      repo.nextWriteError = const StorageException('đầy');
      await _tap(tester, find.text('Lưu'));
      expect(find.text('Chưa lưu được'), findsOneWidget);
      await _tap(tester, find.text('Đóng'));
      expect(find.widgetWithText(ListRow, 'Vitamin D'), findsNothing);
      expect(repo.calls, isEmpty);
      await vm.save.execute(_input);
      expect(repo.calls, ['updateProduct:1:Canxi:capsule:1.0:null:lines1']);
    });

    testWidgets('không sửa thành phần thì không ghi lại, kể cả khi mở một dòng rồi xác nhận nguyên', (tester) async {
      tall(tester);
      final repo = FakeSupplementRepository();
      final vm = _editVm(repo, savedIngredientsOf(calciumLabel(), testPack));
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      await _tap(tester, find.widgetWithText(ListRow, 'Canxi'));
      await _tap(tester, find.text('Xác nhận'));
      expect(vm.lines!.linesChanged, isFalse);
      await vm.save.execute(_input);
      expect(repo.calls, ['updateProduct:1:Canxi:capsule:1.0:null']);
    });

    testWidgets('dòng cũ cần kiểm: có câu nhắc, chỉ chặn Lưu khi đã sửa thành phần', (tester) async {
      tall(tester);
      final repo = FakeSupplementRepository();
      final lines = savedIngredientsOf(calciumLabel(), testPack);
      // Hai dòng canxi chưa rõ dạng: có thể là một lượng ghi hai lần.
      final vm = _editVm(repo, [...lines, lines.first]);
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      expect(vm.lines!.reviewCount, 2);
      expect(vm.validate(_input), isNull);

      await _tap(tester, find.widgetWithText(ListRow, 'Vitamin D'));
      await _tap(tester, find.text('Xóa dòng'));
      await _tap(tester, find.text('Lưu'));
      expect(find.text('Còn 2 dòng cần kiểm. Chạm từng dòng để sửa.'), findsOneWidget);
      expect(repo.calls, isEmpty);

      await _tap(tester, find.widgetWithText(ListRow, 'Canxi').last);
      await _tap(tester, find.text('Xóa dòng'));
      expect(find.textContaining('dòng cần kiểm'), findsNothing);
      expect(vm.validate(_input), isNull);
    });

    testWidgets('thoát khi đã sửa dòng: hỏi "Bỏ thay đổi?"', (tester) async {
      tall(tester);
      final vm = _editVm(FakeSupplementRepository(), savedIngredientsOf(calciumLabel(), testPack));
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      await _tap(tester, find.widgetWithText(ListRow, 'Vitamin D'));
      await _tap(tester, find.text('Xóa dòng'));
      await closeDialog(tester);
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    });
  });

  testWidgets('chữ 200% ở 360 dp: hai khối và màn sửa không bị cắt', (tester) async {
    usePhoneViewport(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = testApp();
    final label = _label([
      _fact('Vitamin D', '400', 'IU', category: 'vitamin', form: 'Cholecalciferol'),
      _fact('Calcium Carbonate', '30.25', 'mg', category: 'mineral'),
      _fact('Herbal Blend', '350', 'mg', category: 'blend'),
    ]);
    final id = await _add(app, label);
    await app.journal.addSchedule(id, 480, 2, validFrom: dayKey(clock.now()));
    final vm = _detail(app, id, label);
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
    Future<void> check(String text) async {
      final finder = find.textContaining(text).first;
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      expect(tester.renderObject<RenderParagraph>(finder).didExceedMaxLines, isFalse, reason: text);
      expect(tester.takeException(), isNull, reason: text);
    }

    for (final t in ['Mỗi ngày theo lịch', 'App tính: 10', 'Nhãn còn ghi']) {
      await tester.scrollUntilVisible(find.textContaining(t), 200, scrollable: find.byType(Scrollable).first);
      await check(t);
    }
    final edit = vm.createEdit();
    await pumpScreen(tester, ProductInfoScreen(viewModel: edit));
    for (final t in ['nhãn 30,25 mg', 'Thêm dòng thành phần']) {
      await check(t);
    }
    await tester.pumpWidget(const SizedBox());
    edit.dispose();
  });
}

const _input = (
  name: 'Canxi',
  barcode: '',
  countUnit: CountUnit.capsule,
  unitsPerServing: '1',
  usualUnits: '',
  boxRemaining: '',
  boxExpiry: '',
);

ProductInfoViewModel _editVm(FakeSupplementRepository repo, List<ProductIngredient> ingredients) {
  final detail = ProductDetailViewModel(
    productId: 1,
    supplements: repo
      ..setDetail(
        ProductDetail(
          product: const Product(1, 'Canxi', CountUnit.capsule, 1),
          boxes: const [],
          ingredients: ingredients,
        ),
      ),
    schedules: FakeScheduleRepository(),
    settings: FakeSettingsRepository(SettingsData.empty),
    dsld: FakeDsldRepository(),
    pack: testPack,
  );
  final vm = detail.createEdit();
  addTearDown(() {
    vm.dispose();
    detail.dispose();
  });
  return vm;
}
