// Sản phẩm đã lưu trữ (docs/specs/archived-products.md, thiết kế archived-products): dòng ở cuối tab Bổ sung, màn danh
// sách, chi tiết chỉ xem lại và "Dùng lại", màn trống khi đã lưu trữ hết, quét mã của sản phẩm đã lưu trữ.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/ui/supplements/view_models/archived_products_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/archived_products_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../testing/fakes/fake_dsld_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

/// 12:05 ngày 10/12/2026.
final _noon = DateTime(2026, 12, 10, 12, 5);

Future<AppBootstrap> _ready(DriftJournalRepository journal, {BarcodeService? scanner}) async {
  final state = testApp(repo: journal, barcodeService: scanner);
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Lần uống ghi như app ghi: kèm tên sản phẩm lúc uống.
Future<void> _dose(JournalRepository journal, int productId, DateTime at) => journal.recordDose(
  DoseInput(
    at: at,
    productId: productId,
    name: 'Vitamin D3',
    kind: DoseKind.extra,
    servings: 1,
    packVersion: testPack.version,
    lines: const [],
    deductStock: false,
  ),
);

Future<void> _openSupplementsTab(WidgetTester tester) async {
  await tester.tap(tabItem('Bổ sung'));
  await tester.pumpAndSettle();
}

const _archivedD3 = Product(7, 'Vitamin D3 1.000 IU', CountUnit.softgel, 1, barcode: '8935001', archived: true);

ProductDetailViewModel _detailVm(FakeSupplementRepository supplements, int productId) {
  final vm = ProductDetailViewModel(
    productId: productId,
    supplements: supplements,
    schedules: FakeScheduleRepository(),
    settings: FakeSettingsRepository(SettingsData.empty),
    dsld: FakeDsldRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

FakeSupplementRepository _archivedRepo() => FakeSupplementRepository()
  ..setDetail(const ProductDetail(product: _archivedD3, ingredients: [], boxes: [StockBox(1, 7, 0, null)]))
  ..setArchived(const [
    ArchivedProduct(
      product: _archivedD3,
      validRemaining: 0,
      doseCount: 1,
      firstDay: '2026-11-28',
      lastDay: '2026-11-28',
    ),
  ]);

void main() {
  testWidgets(
    'lưu trữ rồi xem lại, dùng lại: dòng "Đã lưu trữ (1)", danh sách có ngày uống lần cuối và số còn lại, chi tiết chỉ '
    'xem lại; dùng lại thì về danh sách chính, lịch cũ không chạy lại; nhật ký vẫn đúng tên',
    (tester) async {
      await withClock(Clock.fixed(_noon), () async {
        final journal = memoryJournalRepository();
        final zinc = await journal.addProduct('Kẽm 15', CountUnit.tablet, 1);
        await journal.addBox(zinc, 30, expiryMonth: '2027-08');
        final d3 = await journal.addProduct('Vitamin D3', CountUnit.tablet, 1);
        await journal.addBox(d3, 20, expiryMonth: '2027-08');
        await journal.addSchedule(d3, 480, 1, validFrom: '2026-12-01');
        for (final day in [7, 8, 9, 10]) {
          await _dose(journal, d3, DateTime(2026, 12, day, 8));
        }
        final state = await _ready(journal);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await _openSupplementsTab(tester);
        expect(find.textContaining('Đã lưu trữ ('), findsNothing, reason: 'chưa có sản phẩm lưu trữ');

        // Lưu trữ từ Chi tiết sản phẩm: hộp thoại chỉ chỗ xem lại.
        await tester.tap(find.text('Vitamin D3'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Lưu trữ sản phẩm'), 200, scrollable: find.byType(Scrollable).last);
        await tester.ensureVisible(find.text('Lưu trữ sản phẩm'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lưu trữ sản phẩm'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Xem lại hay dùng lại ở mục Đã lưu trữ, cuối tab Bổ sung.'), findsOneWidget);
        await tester.tap(find.text('Lưu trữ'));
        await tester.pumpAndSettle();
        expect(find.text('Vitamin D3'), findsNothing);
        expect(find.text('Đã lưu trữ (1)'), findsOneWidget);

        // Nhật ký vẫn hiện đúng tên sản phẩm đã lưu trữ.
        await openDiaryDay(tester);
        expect(find.textContaining('Vitamin D3'), findsWidgets);
        await pageBack(tester);
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Đã lưu trữ (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Đã lưu trữ (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Sản phẩm đã lưu trữ'), findsOneWidget);
        expect(find.text('Uống lần cuối 10/12 · còn 20 viên'), findsOneWidget);

        await tester.tap(find.text('Vitamin D3'));
        await tester.pumpAndSettle();
        expect(find.text('Đã lưu trữ'), findsOneWidget, reason: 'nhãn cạnh tên');
        expect(find.text('Đã uống 4 lần'), findsOneWidget);
        expect(find.text('Từ 07/12 đến 10/12'), findsOneWidget);
        for (final gone in ['Lịch', 'Đặt lịch', 'Lưu trữ sản phẩm', 'Ghi lần uống']) {
          expect(find.text(gone), findsNothing, reason: gone);
        }

        await tester.tap(find.widgetWithText(FilledButton, 'Dùng lại'));
        await tester.pumpAndSettle();
        expect(find.text('Đã đưa Vitamin D3 về danh sách'), findsOneWidget);
        expect(find.text('Đã lưu trữ'), findsNothing);
        expect(find.text('Đặt lịch'), findsNWidgets(2), reason: 'lịch đã dừng lúc lưu trữ không tự chạy lại');
        // Chưa có lịch: nút chính là "Đặt lịch", "Ghi lần uống" là nút phụ (đặc tả ux-thao-tac-2026-12-18, mục 3).
        expect(find.widgetWithText(FilledButton, 'Đặt lịch'), findsOneWidget);
        expect(find.widgetWithText(TextButton, 'Ghi lần uống'), findsOneWidget);
        expect(await journal.schedulesOn('2026-12-11'), isEmpty);

        await pageBack(tester);
        await tester.pumpAndSettle();
        expect(find.text('Không còn sản phẩm nào đã lưu trữ.'), findsOneWidget);
        await pageBack(tester);
        await tester.pumpAndSettle();
        expect(find.text('Vitamin D3'), findsOneWidget);
        expect(find.textContaining('Đã lưu trữ ('), findsNothing);
      });
    },
  );

  testWidgets(
    'lưu trữ hết: màn trống có lối vào danh sách đã lưu trữ; quét mã của sản phẩm đã lưu trữ mở chi tiết của nó, có '
    'sản phẩm đang dùng cùng mã thì mở sản phẩm đang dùng',
    (tester) async {
      await withClock(Clock.fixed(_noon), () async {
        final journal = memoryJournalRepository();
        final d3 = await journal.addProduct('Vitamin D3', CountUnit.tablet, 1, barcode: '8935001');
        await journal.archiveProduct(d3);
        final state = await _ready(journal, scanner: FakeBarcodeService(nextBarcode: '8935001'));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await _openSupplementsTab(tester);

        expect(find.text('Không có sản phẩm nào đang dùng.'), findsOneWidget);
        await tester.tap(find.text('Xem 1 sản phẩm đã lưu trữ'));
        await tester.pumpAndSettle();
        expect(find.text('Vitamin D3'), findsOneWidget);
        expect(find.text('Chưa uống lần nào'), findsOneWidget);
        await pageBack(tester);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Thêm sản phẩm'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Quét mã vạch'));
        await tester.pumpAndSettle();
        expect(find.text('Sản phẩm này đã lưu trữ.'), findsOneWidget);
        expect(find.text('Vitamin D3'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Dùng lại'), findsOneWidget);
        await pageBack(tester);
        await tester.pumpAndSettle();

        // Mua lại mà nhập thành sản phẩm mới cùng mã: quét thì mở sản phẩm đang dùng.
        await journal.addProduct('Vitamin D3 mới', CountUnit.tablet, 1, barcode: '8935001');
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Thêm sản phẩm'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Quét mã vạch'));
        await tester.pumpAndSettle();
        expect(find.text('Đã tìm thấy sản phẩm đã lưu.'), findsOneWidget);
        expect(find.text('Vitamin D3 mới'), findsOneWidget);
        expect(find.text('Ghi lần uống'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'xóa hẳn sản phẩm đã lưu trữ (đặc tả product-delete): chỉ sản phẩm đã lưu trữ có dòng; hỏi kèm số lần uống ở lại; '
    'Hủy thì giữ; xóa xong về danh sách đã lưu trữ, báo nhỏ; nhật ký vẫn có lần uống mang tên sản phẩm',
    (tester) async {
      await withClock(Clock.fixed(_noon), () async {
        final journal = memoryJournalRepository();
        final zinc = await journal.addProduct('Kẽm 15', CountUnit.tablet, 1);
        final d3 = await journal.addProduct('Vitamin D3', CountUnit.tablet, 1);
        await journal.addBox(d3, 20, expiryMonth: '2027-08');
        await journal.addSchedule(d3, 480, 1, validFrom: '2026-12-01');
        for (final day in [9, 10]) {
          await _dose(journal, d3, DateTime(2026, 12, day, 8));
        }
        await journal.archiveProduct(d3);
        final state = await _ready(journal);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        await _openSupplementsTab(tester);

        // Sản phẩm đang dùng: chỉ có "Lưu trữ sản phẩm".
        await tester.tap(find.text('Kẽm 15'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Lưu trữ sản phẩm'), 200, scrollable: find.byType(Scrollable).last);
        expect(find.text('Xóa hẳn sản phẩm'), findsNothing);
        await pageBack(tester);
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Đã lưu trữ (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Đã lưu trữ (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Vitamin D3'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Xóa hẳn sản phẩm'), 200, scrollable: find.byType(Scrollable).last);
        await tester.tap(find.text('Xóa hẳn sản phẩm'));
        await tester.pumpAndSettle();
        expect(find.text('Xóa hẳn sản phẩm?'), findsOneWidget);
        expect(
          find.text(
            'Xóa Vitamin D3 cùng thành phần, các hộp trong kho và lịch uống. Không hoàn tác được.\n\n'
            '2 lần uống đã ghi vẫn ở lại nhật ký với tên Vitamin D3, lượng chất không đổi.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Hủy'));
        await tester.pumpAndSettle();
        expect((await journal.productById(d3)).name, 'Vitamin D3', reason: 'Hủy thì không xóa');

        await tester.tap(find.text('Xóa hẳn sản phẩm'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xóa hẳn'));
        await tester.pumpAndSettle();
        expect(find.text('Đã xóa hẳn Vitamin D3'), findsOneWidget);
        expect(find.text('Sản phẩm đã lưu trữ'), findsOneWidget, reason: 'về màn danh sách đã lưu trữ');
        expect(find.text('Không còn sản phẩm nào đã lưu trữ.'), findsOneWidget);
        await expectLater(journal.productById(d3), throwsStateError);
        expect(await journal.boxesOf(d3), isEmpty);
        expect(await journal.schedulesFrom('2026-12-01'), isEmpty);
        final doses = await journal.dosesBetween('2026-12-09', '2026-12-10');
        expect([for (final d in doses) (d.productId, d.name)], [(null, 'Vitamin D3'), (null, 'Vitamin D3')]);

        await pageBack(tester);
        await tester.pumpAndSettle();
        expect(find.textContaining('Đã lưu trữ ('), findsNothing);
        expect(find.text('Kẽm 15'), findsOneWidget);
        expect(zinc, isNot(d3));
        await openDiaryDay(tester);
        expect(find.textContaining('Vitamin D3'), findsWidgets, reason: 'lần uống hôm nay vẫn trong nhật ký');
      });
    },
  );

  testWidgets('xóa hẳn lỗi: báo lỗi, giữ màn', (tester) async {
    final supplements = _archivedRepo();
    final vm = _detailVm(supplements, 7);
    await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
    // Kéo hết cỡ để dòng cuối không nằm dưới nút ghim đáy.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa hẳn sản phẩm'));
    await tester.pumpAndSettle();
    supplements.nextWriteError = const StorageException('đầy');
    expect(find.textContaining('1 lần uống đã ghi vẫn ở lại nhật ký'), findsOneWidget);
    await tester.tap(find.text('Xóa hẳn'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    expect(supplements.calls, isNot(contains('deleteProduct:7')));
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa hẳn sản phẩm'), findsOneWidget, reason: 'màn vẫn còn sản phẩm');
    expect(vm.detail?.product.name, 'Vitamin D3 1.000 IU');
  });

  testWidgets('chi tiết đã lưu trữ: một ngày uống ghi "Ngày …"; "Dùng lại" lưu lỗi thì báo, chạm khi đang lưu bỏ qua', (
    tester,
  ) async {
    await withClock(Clock.fixed(_noon), () async {
      final repo = _archivedRepo();
      final vm = _detailVm(repo, 7);
      await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
      expect(find.text('Đã uống 1 lần'), findsOneWidget);
      expect(find.text('Ngày 28/11'), findsOneWidget);

      repo.nextWriteError = const StorageException('đầy');
      await tester.tap(find.widgetWithText(FilledButton, 'Dùng lại'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
      expect(repo.calls, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'Dùng lại'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['unarchive:7']);
    });
  });

  for (final (width, scale) in [(320.0, 1.0), (360.0, 2.0)]) {
    testWidgets('danh sách và chi tiết đã lưu trữ ở $width dp, chữ ${(scale * 100).round()}%: không tràn', (
      tester,
    ) async {
      await withClock(Clock.fixed(_noon), () async {
        usePhoneViewport(tester, size: Size(width, 800));
        final repo = _archivedRepo()
          ..setArchived(const [
            ArchivedProduct(
              product: _archivedD3,
              validRemaining: 0,
              doseCount: 88,
              firstDay: '2026-09-01',
              lastDay: '2026-11-28',
            ),
            ArchivedProduct(
              product: Product(8, 'Dầu cá Omega-3 1.000 mg tinh khiết cao', CountUnit.softgel, 2),
              validRemaining: 90,
            ),
          ]);
        final list = ArchivedProductsViewModel(supplements: repo);
        addTearDown(list.dispose);
        Widget sized(Widget child) => MediaQuery(
          data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale)),
          child: child,
        );
        await pumpScreen(tester, sized(ArchivedProductsScreen(viewModel: list)));
        expect(tester.takeException(), isNull);
        expect(find.text('Chưa uống lần nào · còn 90 viên nang mềm'), findsOneWidget);

        await pumpScreen(tester, sized(ProductDetailScreen(viewModel: _detailVm(repo, 7))));
        expect(tester.takeException(), isNull);
        expect(find.text('Từ 01/09 đến 28/11'), findsOneWidget);
      });
    });
  }
}
