// Màn Kho, nhắc hạn dùng, lịch sử hộp (docs/specs/stock-overview-expiry.md, thiết kế docs/design/stock-overview-expiry.md).
// Chuông 9 giờ sáng phía Android dùng lại khuôn của "sắp hết" (ReminderLogicTest); ở đây kiểm chia nhóm, kế hoạch nhắc,
// việc đồng bộ khi dữ liệu đổi, chạm thông báo, các màn và chuỗi mới.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/domain/expiry_reminders.dart';
import 'package:wholewell/domain/use_cases/stock_overview_use_case.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/supplements/view_models/finished_boxes_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/stock_overview_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/finished_boxes_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/stock_overview_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../testing/fakes/fake_dsld_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

/// Thứ bảy 05/12/2026 10:00.
final _now = DateTime(2026, 12, 5, 10);

ProductSummary _summary(
  int id,
  String name, {
  List<StockBox> boxes = const [],
  double? valid,
  StockForecast? forecast,
  bool archived = false,
}) => ProductSummary(
  product: Product(id, name, CountUnit.tablet, 1, archived: archived),
  validRemaining: valid ?? boxes.fold(0, (s, b) => s + b.remaining),
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: forecast?.isLow ?? false,
  forecast: forecast,
  boxes: boxes,
);

StockBox _box(int id, int pid, double remaining, String? exp, {DateTime? added, DateTime? finished}) =>
    StockBox(id, pid, remaining, exp, addedAt: added ?? DateTime(2026, 11, 1), finishedAt: finished);

/// Kho mẫu: Magie sắp hết, Omega-3 có hộp hạn tháng này, Vitamin C có hộp đã hết hạn, Canxi đủ dùng, Kẽm chưa có hộp.
final _catalog = <ProductSummary>[
  _summary(
    1,
    'Magie glycinate',
    boxes: [_box(11, 1, 6, '2027-06')],
    forecast: const StockForecast(StockForecastKind.until, lastDay: '2026-12-07', daysAhead: 2),
  ),
  _summary(
    2,
    'Omega-3',
    boxes: [_box(21, 2, 40, '2026-12')],
    forecast: const StockForecast(StockForecastKind.wholeSchedule, expiringUnits: 40),
  ),
  _summary(3, 'Vitamin C', boxes: [_box(31, 3, 12, '2026-10'), _box(32, 3, 30, '2027-05')], valid: 30),
  _summary(
    4,
    'Canxi D3',
    boxes: [_box(41, 4, 80, '2027-06')],
    forecast: const StockForecast(StockForecastKind.until, lastDay: '2027-02-28', daysAhead: 85),
  ),
  _summary(5, 'Kẽm'),
  _summary(6, 'Đã cất', boxes: [_box(61, 6, 5, '2026-12')], archived: true),
];

void main() {
  group('chia nhóm (miền)', () {
    test('sắp hết, sắp hết hạn (tháng này, tháng sau), đã hết hạn, đủ dùng; bỏ sản phẩm lưu trữ', () {
      final o = stockOverview(_catalog, _now);
      expect([for (final s in o.low) s.product.id], [1]);
      expect(
        [for (final g in o.expiringSoon) (g.summary.product.id, g.expiryMonth, g.count, g.remaining)],
        [(2, '2026-12', 1, 40.0)],
      );
      expect([for (final g in o.expired) (g.summary.product.id, g.expiryMonth)], [(3, '2026-10')]);
      // Có dự kiến trước (gần nhất trước), chưa có dự kiến sau.
      expect([for (final s in o.enough) s.product.id], [4, 2, 5, 3]);
      expect(o.expiringProductCount, 1);
    });

    test('hộp hạn tháng sau vào "Sắp hết hạn"; hạn hai tháng sau thì không; hộp đã dùng hết không tính', () {
      final o = stockOverview([
        _summary(1, 'A', boxes: [_box(1, 1, 5, '2027-01'), _box(2, 1, 5, '2027-02'), _box(3, 1, 0, '2026-12')]),
      ], _now);
      expect([for (final g in o.expiringSoon) g.expiryMonth], ['2027-01']);
    });

    test('đã hết mà còn hộp thì vào "Sắp hết"', () {
      final o = stockOverview([
        _summary(1, 'A', boxes: [_box(1, 1, 0, null)]),
      ], _now);
      expect(o.low.single.product.id, 1);
      expect(o.enough, isEmpty);
    });

    test('lịch sử hộp: mới nhất trước; thêm 01/10, dùng hết 28/11 là 58 ngày; chưa rõ ngày thì không có số ngày', () {
      final a = _box(1, 1, 0, '2027-06', added: DateTime(2026, 10, 1, 20), finished: DateTime(2026, 11, 28, 7));
      final b = _box(2, 1, 0, '2027-01', added: DateTime(2026, 8, 2), finished: DateTime(2026, 9, 30));
      final c = _box(3, 1, 0, '2026-11', added: DateTime(2026, 6, 5));
      final open = _box(4, 1, 10, '2027-08');
      expect(
        [
          for (final x in finishedBoxes([c, open, b, a])) x.id,
        ],
        [1, 2, 3],
      );
      expect(boxDaysUsed(a), 58);
      expect(boxDaysUsed(c), isNull);
    });
  });

  group('kế hoạch nhắc hạn dùng (miền)', () {
    test(
      'ngày 1 của tháng hết hạn; bỏ hộp đã dùng hết, không ghi hạn, đã quá tháng, thêm sau 9 giờ ngày 1, lưu trữ',
      () {
        final plan = planExpiryReminders([
          _summary(
            1,
            'Canxi',
            boxes: [
              _box(1, 1, 30, '2027-03', added: DateTime(2026, 12, 1)),
              _box(2, 1, 0, '2027-03'),
              _box(3, 1, 10, null),
              _box(4, 1, 10, '2026-11'),
            ],
          ),
          _summary(
            2,
            'Omega-3',
            boxes: [
              _box(5, 2, 20, '2026-12', added: DateTime(2026, 11, 20)),
              _box(6, 2, 20, '2026-12', added: DateTime(2026, 12, 1, 9, 30)),
            ],
          ),
          _summary(3, 'Đã cất', boxes: [_box(7, 3, 5, '2027-01')], archived: true),
        ], _now);
        expect(
          [for (final e in plan.entries) (e.boxId, e.day, e.productName, e.expiryMonth)],
          [(5, '2026-12-01', 'Omega-3', '2026-12'), (1, '2027-03-01', 'Canxi', '2027-03')],
        );
        expect(plan.dueBoxIds, [5]);
      },
    );
  });

  group('đồng bộ với phần Android', () {
    test('bật nhắc giờ: hộp hạn 03/2027 nhắc ngày 01/03/2027 kèm tên; dùng hết hay rút đồng ý thì bỏ', () {
      fakeAsync((async) {
        final scheduler = FakeNotificationService();
        late AppBootstrap state;
        unawaited(
          (() async {
            state = testApp(notifications: scheduler);
            await state.start();
            await state.completeFirstConsent(ageYears: 30, caution: false);
            await state.saveOnboardingBodyProfile(
              const Profile(
                ageYears: 30,
                sex: Sex.male,
                heightCm: 170,
                weightKg: 65,
                activityLevel: ActivityLevel.active,
              ),
            );
            await state.grantNotificationConsent('notif-1');
          })(),
        );
        async.flushMicrotasks();
        late int pid;
        late int box;
        unawaited(
          (() async {
            pid = await state.createProductWithIngredientsAndBox(
              name: 'Magie',
              countUnit: CountUnit.tablet,
              unitsPerServing: 1,
              ingredients: const [],
              initialBoxRemaining: 30,
              initialBoxExpiryMonth: '2027-03',
            );
            box = (await state.journal.boxesOf(pid)).single.id;
            // Lịch để nhắc giờ được bật (nhắc hạn dùng đi cùng nhắc giờ).
            await state.addSchedule(pid, 480, 1, validFrom: dayKey(clock.now()));
          })(),
        );
        async.flushMicrotasks();
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();

        final sync = scheduler.expiry!;
        expect(sync.enabled, isTrue);
        expect(sync.entries, [(boxId: box, day: '2027-03-01', text: 'Magie · hạn 03/2027')]);
        expect(sync.dueBoxIds, isEmpty);

        // Hộp dùng hết trước ngày nhắc: không còn mục.
        unawaited(state.journal.updateBox(box, remaining: 0, expiryMonth: '2027-03'));
        async.flushMicrotasks();
        expect(scheduler.expiry!.entries, isEmpty);

        unawaited(state.journal.updateBox(box, remaining: 5, expiryMonth: '2027-03'));
        async.flushMicrotasks();
        expect(scheduler.expiry!.entries, hasLength(1));

        // Rút đồng ý nhắc giờ: hủy.
        unawaited(state.journal.withdrawNotificationConsent());
        async.flushMicrotasks();
        expect(scheduler.expiry!.enabled, isFalse);
        expect(scheduler.expiry!.entries, isEmpty);
        coordinator.dispose();
      }, initialTime: _now);
    });
  });

  group('màn', () {
    Future<StockOverviewViewModel> stockVm(FakeSupplementRepository repo) async {
      final vm = StockOverviewViewModel(supplements: repo);
      addTearDown(vm.dispose);
      return vm;
    }

    testWidgets('Kho: bốn nhóm, mỗi dòng đúng lý do của nhóm; 320 dp, chữ 200%', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        usePhoneViewport(tester, size: const Size(320, 640));
        final state = testApp();
        addTearDown(state.dispose);
        final repo = FakeSupplementRepository((products: _catalog, ingredients: const {}));
        await pumpApp(tester, state, StockOverviewScreen(viewModel: await stockVm(repo)), textScale: 2);
        expect(find.text('Sắp hết (1)'), findsOneWidget);
        expect(find.text('Còn 6\u00a0viên · đến 07/12'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Sắp hết hạn (1)'), 200);
        expect(find.text('1 hộp còn 40 viên · hạn 12/2026\n40 viên sẽ quá hạn trước khi dùng tới'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Đã hết hạn (1)'), 200);
        expect(find.text('1 hộp còn 12 viên · hạn 10/2026'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Đủ dùng (4)'), 200);
        await tester.scrollUntilVisible(find.text('Chưa có hộp'), 200);
        expect(find.text('Còn 30 viên · chưa có lịch'), findsOneWidget);
        expect(find.text('Đã cất'), findsNothing);
      });
    });

    testWidgets('Kho: trống và lỗi đọc', (tester) async {
      final state = testApp();
      addTearDown(state.dispose);
      final repo = FakeSupplementRepository();
      await pumpApp(tester, state, StockOverviewScreen(viewModel: await stockVm(repo)));
      expect(find.text('Chưa có sản phẩm nào trong kho.'), findsOneWidget);
      expect(find.text('Thêm sản phẩm'), findsOneWidget);

      final failing = FakeSupplementRepository()..catalogError = Exception('đọc lỗi');
      await pumpApp(tester, state, StockOverviewScreen(viewModel: await stockVm(failing)));
      expect(find.text('Chưa đọc được kho.'), findsOneWidget);
      failing.catalogError = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có sản phẩm nào trong kho.'), findsOneWidget);
    });

    testWidgets('Chi tiết sản phẩm có "Hộp đã dùng hết (2)"; màn lịch sử ghi ngày thêm, dùng hết, số ngày, hạn', (
      tester,
    ) async {
      await withClock(Clock.fixed(_now), () async {
        final state = testApp();
        addTearDown(state.dispose);
        const product = Product(1, 'Canxi D3', CountUnit.tablet, 1);
        final repo = FakeSupplementRepository()
          ..setDetail(
            ProductDetail(
              product: product,
              ingredients: const [],
              boxes: [
                _box(1, 1, 0, '2027-06', added: DateTime(2026, 10, 1, 20), finished: DateTime(2026, 11, 28, 7)),
                _box(2, 1, 0, '2026-11', added: DateTime(2026, 6, 5)),
                _box(3, 1, 46, '2027-03'),
              ],
            ),
          );
        final detailVm = ProductDetailViewModel(
          productId: 1,
          supplements: repo,
          schedules: FakeScheduleRepository(),
          settings: FakeSettingsRepository(SettingsData.empty),
          dsld: FakeDsldRepository(),
          pack: testPack,
        );
        addTearDown(detailVm.dispose);
        await pumpApp(tester, state, ProductDetailScreen(viewModel: detailVm));
        await tester.scrollUntilVisible(find.text('Hộp đã dùng hết (2)'), 200);
        expect(find.text('Hộp đã dùng hết (2)'), findsOneWidget);

        final vm = FinishedBoxesViewModel(supplements: repo, productId: 1);
        addTearDown(vm.dispose);
        await pumpApp(tester, state, FinishedBoxesScreen(viewModel: vm), textScale: 2);
        expect(find.text('Canxi D3'), findsOneWidget);
        expect(find.text('Thêm 01/10/2026 · dùng hết 28/11'), findsOneWidget);
        expect(find.text('58 ngày · hạn 06/2027'), findsOneWidget);
        expect(find.text('Thêm 05/06/2026 · chưa rõ ngày dùng hết'), findsOneWidget);
        expect(find.text('hạn 11/2026'), findsOneWidget);
        // Mới nhất trên.
        expect(
          tester.getTopLeft(find.text('Thêm 01/10/2026 · dùng hết 28/11')).dy,
          lessThan(tester.getTopLeft(find.text('Thêm 05/06/2026 · chưa rõ ngày dùng hết')).dy),
        );
      });
    });

    testWidgets('chi tiết sản phẩm chưa có hộp dùng hết: không có dòng lịch sử', (tester) async {
      final state = testApp();
      addTearDown(state.dispose);
      const product = Product(1, 'Canxi D3', CountUnit.tablet, 1);
      final repo = FakeSupplementRepository()
        ..setDetail(ProductDetail(product: product, ingredients: const [], boxes: [_box(3, 1, 46, '2027-03')]));
      final vm = ProductDetailViewModel(
        productId: 1,
        supplements: repo,
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(SettingsData.empty),
        dsld: FakeDsldRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, ProductDetailScreen(viewModel: vm));
      expect(find.textContaining('Hộp đã dùng hết'), findsNothing);
    });
  });

  group('lối vào', () {
    testWidgets('tab Bổ sung: dòng "Kho" có số sắp hết, sắp hết hạn, mở màn Kho; thông báo kho mở màn Kho', (
      tester,
    ) async {
      final scheduler = FakeNotificationService();
      final state = testApp(notifications: scheduler);
      addTearDown(state.dispose);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(
        const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
      );
      final month = monthKey(clock.now());
      final low = await state.createProductWithIngredientsAndBox(
        name: 'Magie',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [],
        initialBoxRemaining: 2,
        initialBoxExpiryMonth: month,
      );
      await state.addSchedule(low, 480, 2, validFrom: dayKey(clock.now()));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text('Bổ sung')));
      await tester.pumpAndSettle();
      expect(find.text('Sản phẩm'), findsOneWidget);
      expect(find.text('1 sắp hết · 1 sắp hết hạn'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('stock-overview-row')));
      await tester.pumpAndSettle();
      expect(find.byType(StockOverviewScreen), findsOneWidget);
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(find.byType(StockOverviewScreen), findsNothing);

      scheduler.emitAction(const NotificationAction(kind: NotificationActionKind.openStock));
      await tester.pumpAndSettle();
      expect(find.byType(StockOverviewScreen), findsOneWidget);
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SupplementsScreen), findsOneWidget);
    });
  });

  test('chuỗi mới không gợi ý mua, không nhắc cửa hàng hay giá', () {
    final arb = jsonDecode(File('lib/l10n/app_vi.arb').readAsStringSync()) as Map<String, Object?>;
    final keys = arb.keys.where(
      (k) =>
          !k.startsWith('@') &&
          (k.startsWith('stockOverview') ||
              k.startsWith('stockGroup') ||
              k.startsWith('stockExpiryGroup') ||
              k.startsWith('stockLineWithForecast') ||
              k.startsWith('stockNo') ||
              k.startsWith('finishedBox') ||
              k.startsWith('expiryNotif') ||
              k == 'supplementsProductsHeader'),
    );
    expect(keys.length, greaterThanOrEqualTo(20));
    final banned = RegExp(r'\bmua\b|cửa hàng|nhà thuốc|giá|đặt hàng|shop|khuyến mãi|nhãn hàng', caseSensitive: false);
    for (final k in keys) {
      expect(banned.hasMatch(arb[k]! as String), isFalse, reason: k);
    }
  });
}
