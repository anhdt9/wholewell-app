// Tab Bổ sung và Tìm trong thư viện DSLD (PR 6.7b): ViewModel và màn, dùng bản giả repository.
import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/supplements/view_models/dsld_search_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/dsld_search_results.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);
const _vitC = Product(5, 'Vitamin C', CountUnit.tablet, 1);

ProductSummary _summary(Product p, {double remaining = 30, String? expiry, bool low = false}) => ProductSummary(
  product: p,
  validRemaining: remaining,
  expiredRemaining: 0,
  nearestExpiryMonth: expiry,
  estimatedDaysLeft: null,
  isLowStock: low,
);

const _summaryC = DsldProductSummary(
  dsldId: 7,
  barcode: '111',
  productName: 'Vitamin C 500',
  brandName: 'Hãng A',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
);

const _detailC = DsldProductDetail(
  dsldId: 7,
  barcode: '111',
  productName: 'Vitamin C 500',
  brandName: 'Hãng A',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
  netContents: '',
  suggestedUse: '',
  otherIngredients: '',
  facts: [],
);

void main() {
  test('tab Bổ sung: chỉ nghe khi mở; lịch hôm nay và trạng thái từng lần; tên sản phẩm', () {
    withClock(Clock.fixed(DateTime(2026, 11, 29, 10)), () {
      final schedules = FakeScheduleRepository()
        ..setDay('2026-11-29', (
          schedules: const [Schedule(1, 4, 480, 1, '2026-11-01', null), Schedule(2, 5, 1200, 1, '2026-11-01', null)],
          occurrences: const [Occurrence(1, '2026-11-29', OccurrenceStatus.taken, 3)],
        ));
      final vm = SupplementsViewModel(
        supplements: FakeSupplementRepository((products: [_summary(_zinc), _summary(_vitC)], ingredients: const {})),
        schedules: schedules,
        settings: FakeSettingsRepository(SettingsData.empty),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      expect(vm.loaded, isFalse);
      expect(vm.products, isEmpty);

      vm.activate();
      expect(vm.loaded, isTrue);
      expect(vm.products.map((p) => p.product.id), [4, 5]);
      expect(vm.schedules.map(vm.statusOf), [OccurrenceStatus.taken, null]);
      expect(vm.productName(5), 'Vitamin C');
      expect(vm.overLimitNutrients, isEmpty, reason: 'chưa có hồ sơ thì không tính giới hạn');
    });
  });

  test('rà soát P0-1: chỉ chất vượt mới được báo; vitamin C 100 mg không vượt nên không có trong danh sách', () {
    withClock(Clock.fixed(DateTime(2026, 11, 29, 10)), () {
      ProductIngredient ing(int id, int productId, String nutrient, double mg) => ProductIngredient(
        id: id,
        productId: productId,
        nutrientId: nutrient,
        freeName: null,
        form: 'unknown',
        amountPerServing: mg,
        unit: 'mg',
        labelAmount: mg,
        labelUnit: 'mg',
        isCompound: false,
        origin: IngredientOrigin.manual,
        confirmed: true,
      );
      final schedules = FakeScheduleRepository()
        ..setDay('2026-11-29', (
          schedules: const [Schedule(1, 4, 480, 1, '2026-11-01', null), Schedule(2, 5, 1200, 1, '2026-11-01', null)],
          occurrences: const [],
        ));
      final vm = SupplementsViewModel(
        supplements: FakeSupplementRepository((
          products: [_summary(_zinc), _summary(_vitC)],
          ingredients: {
            4: [ing(1, 4, 'zinc', 60)],
            5: [ing(2, 5, 'vitC', 100)],
          },
        )),
        schedules: schedules,
        settings: FakeSettingsRepository(
          const SettingsData(
            profile: Profile(
              ageYears: 30,
              sex: Sex.female,
              heightCm: 160,
              weightKg: 55,
              activityLevel: ActivityLevel.active,
            ),
          ),
        ),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      vm.activate();
      expect(vm.overLimitNutrients, ['Kẽm'], reason: 'kẽm 60 mg vượt 40 mg; vitamin C 100 mg không vượt');
    });
  });

  testWidgets('màn tab Bổ sung: thẻ Lần uống hôm nay, kho và nhãn trạng thái; chưa có sản phẩm', (tester) async {
    final repo = FakeSupplementRepository((
      products: [
        _summary(_zinc, remaining: 0),
        _summary(_vitC, expiry: '2027-05', low: true),
      ],
      ingredients: const {},
    ));
    final vm = SupplementsViewModel(
      supplements: repo,
      schedules: FakeScheduleRepository(),
      settings: FakeSettingsRepository(SettingsData.empty),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
    expect(find.text('Lần uống hôm nay'), findsOneWidget);
    expect(find.text('Chưa có lịch uống. Mở một sản phẩm để đặt lịch.'), findsOneWidget);
    expect(find.text('Kẽm 15'), findsOneWidget);
    expect(find.text('Kho đã hết'), findsWidgets);
    expect(find.text('Còn 30 viên'), findsWidgets);
    expect(find.text('Sắp hết'), findsOneWidget);
    expect(find.text('HSD 05/2027'), findsOneWidget);

    final empty = SupplementsViewModel(
      supplements: FakeSupplementRepository(),
      schedules: FakeScheduleRepository(),
      settings: FakeSettingsRepository(SettingsData.empty),
      pack: testPack,
    );
    addTearDown(empty.dispose);
    await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: empty)));
    expect(find.text('Chưa có sản phẩm bổ sung nào.'), findsOneWidget);
  });

  for (final scale in const [1.0, 2.0]) {
    testWidgets(
      'tab Bổ sung, chữ ${(scale * 100).round()}%: lịch vượt giới hạn là dòng đầu thẻ Lần uống hôm nay, một dòng; thẻ sản phẩm không có nhãn',
      (tester) async {
        tester.view.physicalSize = const Size(360, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await withClock(Clock.fixed(DateTime(2026, 11, 29, 10)), () async {
          const zinc = ProductIngredient(
            id: 1,
            productId: 4,
            nutrientId: 'zinc',
            freeName: null,
            form: 'unknown',
            amountPerServing: 60,
            unit: 'mg',
            labelAmount: 60,
            labelUnit: 'mg',
            isCompound: false,
            origin: IngredientOrigin.manual,
            confirmed: true,
          );
          final schedules = FakeScheduleRepository()
            ..setDay('2026-11-29', (
              schedules: const [Schedule(1, 4, 480, 1, '2026-11-01', null)],
              occurrences: const [],
            ));
          final vm = SupplementsViewModel(
            supplements: FakeSupplementRepository((
              products: [_summary(_zinc)],
              ingredients: {
                4: [zinc],
              },
            )),
            schedules: schedules,
            settings: FakeSettingsRepository(
              const SettingsData(
                profile: Profile(
                  ageYears: 30,
                  sex: Sex.female,
                  heightCm: 160,
                  weightKg: 55,
                  activityLevel: ActivityLevel.active,
                ),
              ),
            ),
            pack: testPack,
          );
          addTearDown(vm.dispose);
          await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)), settle: false);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          const line = 'Lịch vượt giới hạn: Kẽm';
          expect(find.text(line), findsOneWidget);
          expect(find.textContaining('Lịch vượt giới hạn'), findsOneWidget, reason: 'không còn nhãn ở thẻ sản phẩm');
          final paragraph = tester.renderObject<RenderParagraph>(find.text(line));
          final boxes = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: line.length));
          expect({for (final b in boxes) b.top.round()}, hasLength(1), reason: 'một dòng, cắt ... khi dài');
          // Dòng cảnh báo nằm trên các dòng xem trước của thẻ.
          expect(tester.getTopLeft(find.text(line)).dy, lessThan(tester.getTopLeft(find.text('○ 08:00 Kẽm 15')).dy));
        });
      },
    );
  }

  testWidgets('thẻ sản phẩm: nhãn Sắp hết và HSD cùng dòng với dòng "Đủ đến hết" khi đủ chỗ, không đủ thì xuống dòng', (
    tester,
  ) async {
    Future<(Rect, Rect)> rects(double width) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      final repo = FakeSupplementRepository((
        products: [
          const ProductSummary(
            product: Product(4, 'Kẽm 15', CountUnit.tablet, 1),
            validRemaining: 4,
            expiredRemaining: 0,
            nearestExpiryMonth: '2028-03',
            estimatedDaysLeft: null,
            isLowStock: true,
            forecast: StockForecast(StockForecastKind.until, lastDay: '2026-12-10', daysAhead: 4),
          ),
        ],
        ingredients: const {},
      ));
      final vm = SupplementsViewModel(
        supplements: repo,
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(SettingsData.empty),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
      return (tester.getRect(find.textContaining('Đủ')), tester.getRect(find.text('Sắp hết')));
    }

    addTearDown(tester.view.reset);
    // Phông thử rộng gấp rưỡi chữ thật: dùng khung rộng để đủ chỗ cho dòng dự báo và hai nhãn.
    final (forecast, tag) = await rects(900);
    expect(tag.top, lessThan(forecast.bottom), reason: 'đủ chỗ: nhãn nằm cùng dòng với dòng dự báo');
    expect(tag.left, greaterThan(forecast.right));
    expect(find.text('HSD 03/2028'), findsOneWidget);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final (forecast2, tag2) = await rects(360);
    expect(tag2.top, greaterThanOrEqualTo(forecast2.bottom), reason: 'chữ 200%: không đủ chỗ thì nhãn xuống dòng dưới');
  });

  test(
    'Tìm DSLD: dưới 2 ký tự thì xóa kết quả; chỉ giữ kết quả câu tìm mới nhất; thư viện chưa mở thì không tìm',
    () async {
      final dsld = FakeDsldRepository()..searchResults = const [_summaryC];
      final vm = DsldSearchViewModel(dsld: dsld);
      addTearDown(vm.dispose);

      await vm.search('v');
      expect(vm.searched, isFalse);
      expect(dsld.queries, isEmpty);

      final first = vm.search('vit');
      final second = vm.search('vitamin c');
      await (first, second).wait;
      expect(dsld.queries, ['vit', 'vitamin c']);
      expect(vm.searched, isTrue);
      expect(vm.results.single.productName, 'Vitamin C 500');

      dsld.available = false;
      await vm.search('kẽm');
      expect(vm.results, isEmpty);
      expect(dsld.queries, hasLength(2));
    },
  );

  test('Tìm DSLD khi gõ: gõ nhanh chỉ gửi câu cuối sang thư viện; xóa còn 1 ký tự thì xóa kết quả ngay (PR 7)', () {
    fakeAsync((async) {
      final dsld = FakeDsldRepository()..searchResults = const [_summaryC];
      final vm = DsldSearchViewModel(dsld: dsld);
      for (final q in ['vi', 'vit', 'vita', 'vitamin c']) {
        vm.searchAsTyped(q);
        async.elapse(const Duration(milliseconds: 50));
      }
      expect(dsld.queries, isEmpty, reason: 'chưa hết thời gian chờ sau lần gõ cuối');
      async.elapse(DsldSearchViewModel.typingDelay);
      expect(dsld.queries, ['vitamin c']);
      expect(vm.results.single.productName, 'Vitamin C 500');

      vm.searchAsTyped('v');
      async.flushMicrotasks();
      expect(vm.results, isEmpty);
      expect(vm.searched, isFalse);
      vm.dispose();
    });
  });

  test('Tìm DSLD: gõ mã vạch (có khoảng trắng) thì tra theo mã, không tìm theo tên', () async {
    final dsld = FakeDsldRepository({'023249010111': _detailC});
    final vm = DsldSearchViewModel(dsld: dsld);
    addTearDown(vm.dispose);

    await vm.search('0 23249 01011 1');
    expect(dsld.queries, isEmpty);
    expect(vm.results.single.dsldId, 7);

    await vm.search('vitamin d3 5000');
    expect(dsld.queries, ['vitamin d3 5000']);
  });

  testWidgets('màn tìm thư viện: chưa gõ thì gợi ý, chọn sản phẩm; không có kết quả thì gợi ý chụp nhãn', (
    tester,
  ) async {
    final dsld = FakeDsldRepository()..searchResults = const [_summaryC];
    final vm = DsldSearchViewModel(dsld: dsld);
    addTearDown(vm.dispose);
    DsldProductSummary? picked;
    var scans = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: DsldSearchResults(viewModel: vm, onPick: (p) => picked = p, onScanLabel: () => scans++),
      ),
    );
    expect(find.text('Nhập tên sản phẩm hoặc tên hãng (tiếng Anh trên nhãn).'), findsOneWidget);

    vm.searchAsTyped('vitamin');
    await tester.pump(DsldSearchViewModel.typingDelay);
    await tester.pumpAndSettle();
    expect(find.text('Hãng A · 1 Tablet(s)'), findsOneWidget);
    await tester.tap(find.text('Vitamin C 500'));
    expect(picked?.dsldId, 7);
    await tester.tap(find.text('Không thấy sản phẩm? Chụp ảnh bảng thành phần'));
    expect(scans, 1);

    dsld.searchResults = const [];
    vm.searchAsTyped('không có');
    await tester.pump(DsldSearchViewModel.typingDelay);
    await tester.pumpAndSettle();
    expect(find.text('Không thấy kết quả phù hợp.'), findsOneWidget);
    await tester.tap(find.text('Chụp ảnh nhãn'));
    expect(scans, 2);
  });
}
