// Tính theo số viên người dùng thực uống (docs/specs/so-vien-thuc-uong.md, docs/design/so-vien-thuc-uong.md): hai số ở
// Thông tin sản phẩm, điền sẵn "Mỗi lần uống", thẻ nhắc số viên khác nhãn. Phép so ở test/domain/label_serving_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/use_cases/schedule_totals_use_case.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplement_dose_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../../testing/label_serving_samples.dart';
import '../../helpers/pump_app.dart';

const _pillQuestion = 'Lượng trên nhãn tính cho mấy viên?';
const _card = ValueKey('serving-mismatch');

Finder _field(String label) => find.widgetWithText(TextField, label);
String _text(WidgetTester tester, String label) => tester.widget<TextField>(_field(label)).controller!.text;

/// Màn Sản phẩm mới từ nhãn [serving]; `null`: app chưa biết số trên nhãn.
ProductInfoViewModel _newProduct(FakeSupplementRepository repo, {double? serving = 1}) {
  final vm = ProductInfoViewModel(
    supplements: repo,
    ingredients: draftsOf(calciumLabel(), testPack),
    pack: testPack,
    initialName: 'Canxi',
    initialUnitsPerServing: serving,
    initialCountUnit: CountUnit.capsule,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Lưu'));
  await tester.pumpAndSettle();
}

/// Sản phẩm canxi trong nhật ký thật, lưu [units] viên cho lượng trên nhãn.
Future<int> _calcium(AppBootstrap app, double units, {double? usual}) async {
  final id = await app.journal.addProduct(
    'Canxi',
    CountUnit.capsule,
    units,
    barcode: calciumBarcode,
    usualUnits: usual,
  );
  await app.journal.saveProductIngredients(id, draftsOf(calciumLabel(), testPack));
  return id;
}

/// Lượng mỗi ngày theo lịch: (canxi mg, vitamin D µg).
Future<(double, double)> _perDay(AppBootstrap app) async {
  final today = dayKey(clock.now());
  final totals = ScheduleTotalsUseCase(testPack)(
    subject: null,
    schedules: await app.journal.schedulesOn(today),
    products: await app.journal.listProducts(),
    ingredients: await app.journal.allProductIngredients(),
    today: today,
  );
  double of(String id) => totals.nutrients.whereType<NutrientTotal>().singleWhere((t) => t.nutrientId == id).amount;
  double rounded(String id) => double.parse(of(id).toStringAsFixed(6));
  return (rounded('calcium'), rounded('vitD'));
}

ProductDetailViewModel _detail(AppBootstrap app, int id, {FakeDsldRepository? dsld}) {
  final vm = ProductDetailViewModel(
    productId: id,
    supplements: app.supplementRepository,
    schedules: app.scheduleRepository,
    settings: app.settingsRepository,
    dsld: dsld ?? FakeDsldRepository({calciumBarcode: calciumLabel()}),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  group('Thông tin sản phẩm', () {
    testWidgets('biết số trên nhãn: chỉ hỏi "Mỗi lần uống"; dòng kết quả đổi theo số đang gõ; lưu cả hai số', (
      tester,
    ) async {
      final repo = FakeSupplementRepository();
      await pumpScreen(tester, ProductInfoScreen(viewModel: _newProduct(repo)));
      expect(find.text('Nhãn ghi lượng cho 1 viên nang'), findsOneWidget);
      expect(_field(_pillQuestion), findsNothing);
      expect(_text(tester, 'Mỗi lần uống'), '1');
      expect(find.text('1 viên nang = 200\u00a0mg canxi, 2,5\u00a0µg vitamin D'), findsOneWidget);

      await tester.enterText(_field('Mỗi lần uống'), '2');
      await tester.pump();
      expect(find.text('2 viên nang = 400\u00a0mg canxi, 5\u00a0µg vitamin D'), findsOneWidget);
      await tester.enterText(_field('Mỗi lần uống'), '0,5');
      await tester.pump();
      expect(find.textContaining('100\u00a0mg canxi'), findsOneWidget);

      await tester.enterText(_field('Mỗi lần uống'), '0');
      await tester.pump();
      expect(find.textContaining('canxi'), findsNothing, reason: 'số sai thì không có dòng kết quả');
      await _save(tester);
      expect(find.text('Nhập số lớn hơn 0.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    test('lưu: để trống là theo nhãn; nhập 2 thì lưu riêng, số trên nhãn không đổi', () async {
      final repo = FakeSupplementRepository();
      final vm = _newProduct(repo);
      ProductInfoInput input(String usual) => (
        name: 'Canxi',
        barcode: '',
        countUnit: CountUnit.capsule,
        unitsPerServing: '1',
        usualUnits: usual,
        boxRemaining: '',
        boxExpiry: '',
      );
      await vm.save.execute(input(''));
      await vm.save.execute(input('2'));
      expect(repo.calls, [
        'addProduct:Canxi:capsule:1.0:null:2:null:null',
        'addProduct:Canxi:capsule:1.0:null:2:null:null:usual2.0',
      ]);
    });

    testWidgets('chưa biết số trên nhãn: hỏi thẳng, bắt buộc; "Mỗi lần uống" đi theo tới khi người dùng tự gõ', (
      tester,
    ) async {
      final repo = FakeSupplementRepository();
      await pumpScreen(tester, ProductInfoScreen(viewModel: _newProduct(repo, serving: null)));
      expect((_text(tester, _pillQuestion), _text(tester, 'Mỗi lần uống')), ('', ''));
      expect(find.text('Xem dòng "Serving Size" trên nhãn. Không phải số viên bạn uống.'), findsOneWidget);
      await _save(tester);
      expect(find.text('Nhập số lớn hơn 0.'), findsOneWidget);
      expect(repo.calls, isEmpty);

      await tester.enterText(_field(_pillQuestion), '2');
      await tester.pump();
      expect(_text(tester, 'Mỗi lần uống'), '2');
      await tester.enterText(_field('Mỗi lần uống'), '1');
      await tester.enterText(_field(_pillQuestion), '4');
      await tester.pump();
      expect(_text(tester, 'Mỗi lần uống'), '1');
      expect(find.textContaining('1 viên nang = 50\u00a0mg canxi'), findsOneWidget);
    });

    testWidgets('sửa sản phẩm: không hỏi "Mỗi lần uống", số đang lưu giữ nguyên', (tester) async {
      final repo = FakeSupplementRepository();
      for (final usual in [null, 3.0]) {
        final vm = ProductInfoViewModel(
          supplements: repo,
          editing: Product(7, 'Canxi', CountUnit.capsule, 2, usualUnits: usual),
          pack: testPack,
        );
        await pumpScreen(tester, ProductInfoScreen(key: ValueKey(usual), viewModel: vm));
        expect(_field('Mỗi lần uống'), findsNothing);
        expect(find.text('Bạn uống'), findsNothing);
        await _save(tester);
        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      }
      expect(repo.calls, ['updateProduct:7:Canxi:capsule:2.0:null', 'updateProduct:7:Canxi:capsule:2.0:null:usual3.0']);
    });

    test('sửa đơn vị đếm: viên sang viên giữ "Mỗi lần uống", viên sang gam thì bỏ', () async {
      final repo = FakeSupplementRepository();
      final vm = ProductInfoViewModel(
        supplements: repo,
        editing: const Product(7, 'Canxi', CountUnit.capsule, 2, usualUnits: 3),
      );
      addTearDown(vm.dispose);
      for (final unit in [CountUnit.tablet, CountUnit.g]) {
        await vm.save.execute((
          name: 'Canxi',
          barcode: '',
          countUnit: unit,
          unitsPerServing: '2',
          usualUnits: '',
          boxRemaining: '',
          boxExpiry: '',
        ));
      }
      expect(repo.calls, ['updateProduct:7:Canxi:tablet:2.0:null:usual3.0', 'updateProduct:7:Canxi:g:2.0:null']);
    });

    testWidgets('chữ 200% ở 360 dp: câu hỏi, chữ phụ, dòng kết quả không bị cắt', (tester) async {
      usePhoneViewport(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpScreen(tester, ProductInfoScreen(viewModel: _newProduct(FakeSupplementRepository())));
      final edit = find.text('Sửa');
      await tester.ensureVisible(edit);
      expect(
        tester.getTopLeft(edit).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('Nhãn ghi lượng cho 1 viên nang')).dy),
      );
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final t in [_pillQuestion, 'Xem dòng "Serving Size" trên nhãn. Không phải số viên bạn uống.']) {
        expect(tester.renderObject<RenderParagraph>(find.text(t)).didExceedMaxLines, isFalse, reason: t);
      }
      final result = find.textContaining('viên nang = ');
      expect(tester.renderObject<RenderParagraph>(result).didExceedMaxLines, isFalse);
    });
  });

  group('điền sẵn và lượng', () {
    test('nhãn 1 viên 200 mg; 2 viên × 2 lần mỗi ngày là 800 mg, 10 µg, dù "Mỗi lần uống" là 1, 2 hay 4', () async {
      for (final usual in [1.0, 2.0, 4.0]) {
        final app = testApp();
        final id = await _calcium(app, 1, usual: usual);
        for (final hour in [8, 20]) {
          await app.journal.addSchedule(id, hour * 60, 2, validFrom: dayKey(clock.now()));
        }
        expect(await _perDay(app), (800.0, 10.0), reason: 'mỗi lần $usual');
      }
    });

    testWidgets('lịch mới điền sẵn "Mỗi lần uống" kèm lượng chất; lịch đã có giữ số của nó', (tester) async {
      const product = Product(1, 'Canxi', CountUnit.capsule, 1, usualUnits: 2);
      final ingredients = savedIngredientsOf(calciumLabel(), testPack);
      for (final existing in [null, const Schedule(9, 1, 480, 3, '2026-12-01', null)]) {
        final vm = EditScheduleViewModel(
          schedules: FakeScheduleRepository(),
          supplements: FakeSupplementRepository((products: const [], ingredients: {1: ingredients})),
          settings: FakeSettingsRepository(SettingsData.empty),
          pack: testPack,
          product: product,
          existing: existing,
        );
        await pumpScreen(tester, EditScheduleScreen(key: ValueKey(existing), viewModel: vm));
        expect(_text(tester, 'Lượng mỗi lần'), existing == null ? '2' : '3');
        expect(
          find.text(
            existing == null
                ? '= 400\u00a0mg canxi, 5\u00a0µg vitamin D'
                : '= 600\u00a0mg canxi, 7,5\u00a0µg vitamin D',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      }
    });

    testWidgets('Ghi bổ sung: thấy số viên trước khi ghi; nhãn 2 viên 200 mg, mỗi lần 1 viên thì ghi 100 mg', (
      tester,
    ) async {
      final app = testApp();
      final id = await _calcium(app, 2, usual: 1);
      final vm = SupplementDoseViewModel(
        supplements: app.supplementRepository,
        doses: app.supplementDoseRepository,
        journalDay: app.journalDayRepository,
        viewedDay: InMemoryViewedDayRepository(initialDay: clock.now()),
        schedules: app.scheduleRepository,
        settings: app.settingsRepository,
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
      expect(find.textContaining('Mỗi lần 1 viên nang · '), findsOneWidget);
      await vm.quickLog.execute((productId: id, expired: ExpiredBoxChoice.ask));
      await tester.pumpAndSettle();
      final dose = (await app.dayData()).doses.single;
      expect(dose.servings, 0.5);
      expect(dose.lines.singleWhere((l) => l.nutrientId == 'calcium').amounts['calcium'], 100);
    });
  });

  group('số viên đang lưu khác nhãn', () {
    testWidgets('thẻ nhắc; "Sửa thành 1": lịch vẫn 2 viên mỗi lần, tổng từ 200 thành 800 mg; Hoàn tác trả lại', (
      tester,
    ) async {
      final app = testApp();
      final id = await _calcium(app, 4);
      for (final hour in [8, 20]) {
        await app.journal.addSchedule(id, hour * 60, 0.5, validFrom: dayKey(clock.now()));
      }
      expect((await _perDay(app)).$1, 200);
      usePhoneViewport(tester, size: const Size(400, 1600));
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id)));
      expect(find.text('Số viên đang lưu khác nhãn'), findsOneWidget);
      expect(
        find.text(
          'Thư viện nhãn: 200\u00a0mg canxi cho 1 viên nang. Đang lưu: cho 4 viên nang, nên app tính thấp hơn nhãn. '
          'Xem lại nhãn trên hộp.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Sửa thành 1'));
      await tester.pumpAndSettle();
      expect(find.byKey(_card), findsNothing);
      expect(find.text('Đã sửa theo nhãn'), findsOneWidget);
      expect(find.text('Mỗi ngày 2 viên nang lúc 08:00'), findsOneWidget);
      expect(await _perDay(app), (800.0, 10.0));

      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect((await _perDay(app)).$1, 200);
      expect(find.byKey(_card), findsOneWidget);
    });

    testWidgets('"Giữ 4": thẻ đóng, mở lại màn không nhắc nữa; sửa thành phần thì so lại', (tester) async {
      final app = testApp();
      final id = await _calcium(app, 4);
      usePhoneViewport(tester, size: const Size(400, 1600));
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id)));
      await tester.tap(find.text('Giữ 4'));
      await tester.pumpAndSettle();
      expect(find.byKey(_card), findsNothing);

      final again = _detail(app, id);
      await tester.pumpAndSettle();
      expect(again.servingMismatch, isNull);
      await app.journal.saveProductIngredients(id, draftsOf(calciumLabel(), testPack));
      await tester.pumpAndSettle();
      expect(again.servingMismatch?.labelUnits, 1);
    });

    testWidgets('sửa không ghi được: hộp thoại lưu lỗi, thẻ còn nguyên', (tester) async {
      const p = Product(1, 'Canxi', CountUnit.capsule, 4, barcode: calciumBarcode);
      final repo = FakeSupplementRepository()
        ..setDetail(
          ProductDetail(product: p, boxes: const [], ingredients: savedIngredientsOf(calciumLabel(), testPack)),
        );
      final vm = ProductDetailViewModel(
        productId: 1,
        supplements: repo,
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(SettingsData.empty),
        dsld: FakeDsldRepository({calciumBarcode: calciumLabel()}),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      usePhoneViewport(tester, size: const Size(400, 1600));
      await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
      for (final button in ['Sửa thành 1', 'Giữ 4']) {
        repo.nextWriteError = const StorageException('đầy');
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        expect(find.text('Chưa lưu được'), findsOneWidget, reason: button);
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byKey(_card), findsOneWidget, reason: button);
      }
      expect(repo.calls, isEmpty);
    });

    testWidgets('tab Bổ sung: nhãn "Kiểm lại" hiện cả khi thư viện mở sau; sửa xong thì hết', (tester) async {
      final app = testApp();
      final id = await _calcium(app, 4);
      final dsld = FakeDsldRepository({calciumBarcode: calciumLabel()})..available = false;
      final vm = SupplementsViewModel(
        supplements: app.supplementRepository,
        schedules: app.scheduleRepository,
        settings: app.settingsRepository,
        journalDay: app.journalDayRepository,
        pack: testPack,
        dsld: dsld,
      );
      await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
      expect(find.text('Canxi'), findsOneWidget);
      expect(find.text('Kiểm lại'), findsNothing);
      dsld.finishPreparing();
      await tester.pumpAndSettle();
      expect(find.text('Kiểm lại'), findsOneWidget);

      final detail = _detail(app, id);
      await tester.pumpAndSettle();
      await detail.fixServing.execute();
      await tester.pumpAndSettle();
      expect(find.text('Kiểm lại'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets('chữ 200% ở 360 dp: thẻ nhắc không tràn', (tester) async {
      usePhoneViewport(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = testApp();
      final id = await _calcium(app, 4);
      await pumpScreen(tester, ProductDetailScreen(viewModel: _detail(app, id)));
      await tester.ensureVisible(find.text('Giữ 4'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Sửa thành 1'), findsOneWidget);
    });
  });
}
