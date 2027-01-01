// Tab Bổ sung và Tìm trong thư viện DSLD (PR 6.7b): ViewModel và màn, dùng bản giả repository.
import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppCard, AppIcons;
import 'package:wholewell/ui/supplements/view_models/dsld_search_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/dsld_search_results.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);
const _vitC = Product(5, 'Vitamin C', CountUnit.tablet, 1);
const _iron = Product(6, 'Sắt 10', CountUnit.tablet, 1);

ProductSummary _summary(Product p, {double remaining = 30, String? expiry, bool low = false, bool noBoxes = false}) =>
    ProductSummary(
      product: p,
      validRemaining: remaining,
      expiredRemaining: 0,
      nearestExpiryMonth: expiry,
      estimatedDaysLeft: null,
      isLowStock: low,
      boxes: noBoxes ? const [] : [StockBox(p.id, p.id, remaining, expiry)],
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
        journalDay: FakeJournalDayRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      expect(vm.loaded, isFalse);
      expect(vm.products, isEmpty);

      vm.activate();
      expect(vm.loaded, isTrue);
      expect(vm.products.map((p) => p.product.id), [4, 5]);
      expect(vm.schedules.map(vm.statusOf), [OccurrenceStatus.taken, null]);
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
        journalDay: FakeJournalDayRepository(),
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
        _summary(_iron, remaining: 0, noBoxes: true),
      ],
      ingredients: const {},
    ));
    final vm = SupplementsViewModel(
      supplements: repo,
      schedules: FakeScheduleRepository(),
      settings: FakeSettingsRepository(SettingsData.empty),
      journalDay: FakeJournalDayRepository(),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
    expect(find.text('Lần uống hôm nay'), findsOneWidget);
    expect(find.text('Chưa có lịch uống. Mở một sản phẩm để đặt lịch.'), findsOneWidget);
    expect(find.text('Kẽm 15'), findsOneWidget);
    expect(find.text('Kho đã hết'), findsOneWidget);
    // Chưa thêm hộp nào: chưa phải là hết.
    expect(find.text('Chưa có hộp'), findsOneWidget);
    expect(find.text('Còn 30\u00a0viên'), findsWidgets);
    expect(find.text('Sắp hết'), findsOneWidget);
    expect(find.text('HSD 05/2027'), findsOneWidget);

    final empty = SupplementsViewModel(
      supplements: FakeSupplementRepository(),
      schedules: FakeScheduleRepository(),
      settings: FakeSettingsRepository(SettingsData.empty),
      journalDay: FakeJournalDayRepository(),
      pack: testPack,
    );
    addTearDown(empty.dispose);
    await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: empty)));
    expect(find.text('Chưa có sản phẩm bổ sung nào.'), findsOneWidget);
  });

  test(
    'thẻ lịch uống: số lần và hai dòng xem trước (giờ đã uống gần nhất, giờ chưa uống kế tiếp) kèm tên sản phẩm',
    () {
      withClock(Clock.fixed(DateTime(2026, 11, 29, 10)), () {
        Schedule at(int id, int product, int minutes, {bool anytime = false}) =>
            Schedule(id, product, minutes, 1, '2026-11-01', null, anytime: anytime);
        final schedules = FakeScheduleRepository()
          ..setDay('2026-11-29', (
            schedules: [
              at(1, 4, 5 * 60), // đã uống
              at(2, 5, 5 * 60),
              at(3, 4, 6 * 60), // bỏ qua
              at(4, 4, 7 * 60), // đã uống
              at(5, 5, 7 * 60), // cùng giờ, chưa uống
              at(6, 4, 9 * 60), // chưa uống, đã quá giờ
              at(7, 5, 21 * 60), // chưa uống
              at(8, 4, 12 * 60, anytime: true), // không giờ cố định, chưa uống
            ],
            occurrences: [
              const Occurrence(1, '2026-11-29', OccurrenceStatus.taken, 1),
              const Occurrence(2, '2026-11-29', OccurrenceStatus.taken, 2),
              const Occurrence(3, '2026-11-29', OccurrenceStatus.skipped, null),
              const Occurrence(4, '2026-11-29', OccurrenceStatus.taken, 3),
            ],
          ));
        final vm = SupplementsViewModel(
          supplements: FakeSupplementRepository((products: [_summary(_zinc), _summary(_vitC)], ingredients: const {})),
          schedules: schedules,
          settings: FakeSettingsRepository(SettingsData.empty),
          journalDay: FakeJournalDayRepository(),
          pack: testPack,
        );
        addTearDown(vm.dispose);
        vm.activate();
        // Đã uống gần nhất là 07:00 (chỉ sản phẩm đã uống); chưa uống kế tiếp cũng ở 07:00 (chỉ sản phẩm còn lại).
        expect(vm.todayPreview.taken, (timeOfDay: 420, names: 'Kẽm 15'));
        expect(vm.todayPreview.next, (timeOfDay: 420, names: 'Vitamin C'));
        // 3 lần đã uống; lần bỏ qua (3) không tính vào số lần theo lịch.
        expect((vm.takenToday, vm.plannedToday), (3, 7));
      });
    },
  );

  test('thẻ lịch uống: xem trước nhiều sản phẩm cùng giờ, lịch không giờ xếp cuối, dòng nào không có thì null', () {
    withClock(Clock.fixed(DateTime(2026, 11, 29, 10)), () {
      ({TodayPreviewLine? taken, TodayPreviewLine? next}) previewOf(
        List<Schedule> schedules,
        List<Occurrence> occurrences,
      ) {
        final vm = SupplementsViewModel(
          supplements: FakeSupplementRepository((products: [_summary(_zinc), _summary(_vitC)], ingredients: const {})),
          schedules: FakeScheduleRepository()..setDay('2026-11-29', (schedules: schedules, occurrences: occurrences)),
          settings: FakeSettingsRepository(SettingsData.empty),
          journalDay: FakeJournalDayRepository(),
          pack: testPack,
        );
        addTearDown(vm.dispose);
        vm.activate();
        return vm.todayPreview;
      }

      Schedule at(int id, int product, int minutes, {bool anytime = false}) =>
          Schedule(id, product, minutes, 1, '2026-11-01', null, anytime: anytime);
      const taken = Occurrence(1, '2026-11-29', OccurrenceStatus.taken, 1);

      // Hai sản phẩm cùng giờ chưa uống: một dòng, tên cách nhau dấu phẩy.
      final both = previewOf([at(1, 4, 540), at(2, 5, 540)], const []);
      expect(both.taken, isNull);
      expect(both.next, (timeOfDay: 540, names: 'Kẽm 15, Vitamin C'));

      // Giờ đã uống rồi, còn lịch không giờ: dòng sau là "Trong ngày" (giờ null).
      final anytime = previewOf([at(1, 4, 540), at(2, 5, 720, anytime: true)], const [taken]);
      expect(anytime.taken, (timeOfDay: 540, names: 'Kẽm 15'));
      expect(anytime.next, (timeOfDay: null, names: 'Vitamin C'));

      // Uống hết: không còn dòng chưa uống.
      final done = previewOf([at(1, 4, 540)], const [taken]);
      expect(done.taken, (timeOfDay: 540, names: 'Kẽm 15'));
      expect(done.next, isNull);

      // Chỉ có lần bỏ qua: không dòng nào.
      final skipped = previewOf([at(1, 4, 540)], const [Occurrence(1, '2026-11-29', OccurrenceStatus.skipped, null)]);
      expect((skipped.taken, skipped.next), (null, null));
    });
  });

  for (final scale in const [1.0, 2.0]) {
    testWidgets(
      'tab Bổ sung, chữ ${(scale * 100).round()}%: lịch vượt giới hạn là dòng đầu thẻ Lần uống hôm nay, không cắt tên chất; thẻ sản phẩm không có nhãn',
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
            journalDay: FakeJournalDayRepository(),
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
          // Chật thì xuống dòng, không cắt "…" mất tên chất (rà soát UX 09/12/2026, U3).
          final text = tester.widget<Text>(find.text(line));
          expect((text.maxLines, text.overflow), (null, null));
          // Tiêu đề một dòng "Hôm nay (đã uống 0/1)", rồi dòng cảnh báo, rồi dòng xem trước giờ chưa uống kế tiếp.
          expect(find.text('Hôm nay (đã uống 0/1)'), findsOneWidget);
          expect(find.text('Lần uống hôm nay'), findsNothing);
          expect(
            tester.getTopLeft(find.text('Hôm nay (đã uống 0/1)')).dy,
            lessThan(tester.getTopLeft(find.text(line)).dy),
          );
          expect(tester.getTopLeft(find.text(line)).dy, lessThan(tester.getTopLeft(find.text('08:00 Kẽm 15')).dy));
        });
      },
    );
  }

  testWidgets('thẻ lịch uống: hai dòng xem trước, ô tích cho giờ đã uống, ô trống cho giờ chưa uống, tên dài cắt "…"', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await withClock(Clock.fixed(DateTime(2026, 11, 29, 10)), () async {
      const longName = 'Bluebonnet Chelated Mineral Complex Vitamin D3 K2 Magnesium Zinc';
      final vm = SupplementsViewModel(
        supplements: FakeSupplementRepository((
          products: [_summary(_zinc), _summary(const Product(5, longName, CountUnit.tablet, 1))],
          ingredients: const {},
        )),
        schedules: FakeScheduleRepository()
          ..setDay('2026-11-29', (
            schedules: const [Schedule(1, 4, 420, 1, '2026-11-01', null), Schedule(2, 5, 540, 1, '2026-11-01', null)],
            occurrences: const [Occurrence(1, '2026-11-29', OccurrenceStatus.taken, 1)],
          )),
        settings: FakeSettingsRepository(SettingsData.empty),
        journalDay: FakeJournalDayRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));

      expect(find.text('Hôm nay (đã uống 1/2)'), findsOneWidget);
      const next = '09:00 $longName';
      expect(find.text('07:00 Kẽm 15'), findsOneWidget);
      expect(find.text(next), findsOneWidget);
      expect(find.byIcon(AppIcons.checkbox), findsOneWidget);
      expect(find.byIcon(AppIcons.checkboxEmpty), findsOneWidget);
      // Dòng đầu (đã uống) ở trên dòng sau (chưa uống); mỗi dòng một dòng chữ, dài thì cắt.
      expect(tester.getTopLeft(find.text('07:00 Kẽm 15')).dy, lessThan(tester.getTopLeft(find.text(next)).dy));
      expect(tester.renderObject<RenderParagraph>(find.text(next)).didExceedMaxLines, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets(
    'thẻ sản phẩm: tên và nhãn cùng hàng; dưới là "Còn … · đến … · HSD …", rồi thanh kho; không hàng nhãn riêng '
    '(rà mật độ 09/12/2026, D7)',
    (tester) async {
      Future<void> pumpAt(double width) async {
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
          journalDay: FakeJournalDayRepository(),
          pack: testPack,
        );
        addTearDown(vm.dispose);
        // Ngày cố định: "đến 10/12" không kèm năm khi cùng năm với hôm nay.
        await withClock(
          Clock.fixed(DateTime(2026, 12, 6, 10)),
          () => pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm))),
        );
      }

      addTearDown(tester.view.reset);
      // Phông thử rộng gấp rưỡi chữ thật: dùng khung rộng để "Còn … · đến … · HSD …" vừa một dòng.
      await pumpAt(900);
      Rect r(Finder f) => tester.getRect(f);
      final name = r(find.text('Kẽm 15'));
      final stock = r(find.text('Còn 4\u00a0viên'));
      final forecast = r(find.text('đến 10/12'));
      final expiry = r(find.text('HSD 03/2028'));
      final bar = r(find.byType(LinearProgressIndicator));
      final tag = r(find.text('Sắp hết'));
      expect(tag.left, greaterThan(name.right), reason: 'nhãn bên phải tên');
      expect(tag.center.dy, moreOrLessEquals(name.center.dy, epsilon: 1), reason: 'nhãn cùng hàng tên');
      expect(stock.top, greaterThanOrEqualTo(name.bottom), reason: 'dòng số còn dưới hàng tên');
      expect(forecast.top, lessThan(stock.bottom), reason: 'số còn, dự báo, HSD cùng dòng');
      expect(expiry.top, lessThan(stock.bottom));
      expect(forecast.left, greaterThan(stock.right));
      expect(expiry.left, greaterThan(forecast.right));
      expect(bar.top, greaterThanOrEqualTo(stock.bottom), reason: 'thanh kho dưới dòng số còn');
      final card = r(find.ancestor(of: find.text('Kẽm 15'), matching: find.byType(AppCard)));
      expect(card.bottom - bar.bottom, lessThan(24), reason: 'không còn hàng nhãn dưới thanh kho');

      // Chữ 200%, 360 dp: dự báo xuống dòng cả cụm, không tràn.
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpAt(360);
      expect(tester.takeException(), isNull);
      expect(find.text('đến 10/12'), findsOneWidget);
      // Dấu · dính vào cụm trước: không dòng nào mở đầu bằng dấu ·.
      final lineStart = tester.getRect(find.text('Còn 4\u00a0viên')).left;
      final dots = find.text('·');
      expect(dots, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        expect(tester.getRect(dots.at(i)).left, greaterThan(lineStart + 1));
      }
    },
  );

  testWidgets('thẻ sản phẩm 360 dp: tên ngắn thì nhãn cùng hàng bên phải; tên dài, chữ 200% thì nhãn xuống dưới tên, '
      'tên không bị bẻ giữa từ', (tester) async {
    Future<void> pumpProduct(String name, double scale, {double expired = 3}) async {
      tester.view.physicalSize = const Size(360, 1400);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      final repo = FakeSupplementRepository((
        products: [
          ProductSummary(
            product: Product(5, name, CountUnit.tablet, 1),
            validRemaining: 2,
            expiredRemaining: expired,
            nearestExpiryMonth: '2028-03',
            estimatedDaysLeft: null,
            isLowStock: true,
            forecast: const StockForecast(StockForecastKind.until, lastDay: '2026-12-10', daysAhead: 4),
          ),
        ],
        ingredients: const {},
      ));
      final vm = SupplementsViewModel(
        supplements: repo,
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(SettingsData.empty),
        journalDay: FakeJournalDayRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: vm)));
    }

    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // Phông thử rộng gấp rưỡi chữ thật: "Kẽm" và nhãn "Sắp hết" vừa một hàng ở 360 dp.
    await pumpProduct('Kẽm', 1, expired: 0);
    var name = tester.getRect(find.text('Kẽm'));
    var low = tester.getRect(find.text('Sắp hết'));
    expect(low.left, greaterThan(name.right), reason: 'nhãn bên phải tên');
    expect(low.center.dy, moreOrLessEquals(name.center.dy, epsilon: 1), reason: 'cùng hàng');
    final tile = tester.getRect(find.ancestor(of: find.text('Kẽm'), matching: find.byType(AppCard)));
    expect(low.right, greaterThan(tile.right - 80), reason: 'nhãn sát lề phải (trước mũi tên)');

    const longName = 'Canxi Carbonat và Vitamin D3 600 mg';
    await pumpProduct(longName, 2);
    expect(tester.takeException(), isNull);
    name = tester.getRect(find.text(longName));
    low = tester.getRect(find.text('Sắp hết'));
    final expired = tester.getRect(find.text('Đã hết hạn: 3\u00a0viên'));
    expect(low.top, greaterThanOrEqualTo(name.bottom), reason: 'thiếu chỗ: nhãn xuống dưới tên');
    expect(expired.top, greaterThanOrEqualTo(name.bottom));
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
