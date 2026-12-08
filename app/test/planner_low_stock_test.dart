// Lịch kế hoạch đợt 2 (docs/specs/planner.md, thiết kế docs/design/planner.md): thông báo chung "Có sản phẩm sắp hết".
// Phần chuông 9 giờ sáng và thông báo ở phía Android kiểm bằng test JVM (ReminderLogicTest); ở đây kiểm kế hoạch tính từ
// dự kiến kho, việc đồng bộ khi dữ liệu đổi và công tắc ở Tôi → Nhắc giờ.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/domain/low_stock.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';
import 'package:wholewell/ui/me/widgets/notification_settings_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _today = '2026-12-05';

/// Thứ bảy 05/12/2026 10:00.
final _now = DateTime(2026, 12, 5, 10);

ProductSummary _summary(int id, StockForecast? forecast) => ProductSummary(
  product: Product(id, 'Sản phẩm $id', CountUnit.tablet, 1),
  validRemaining: 10,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: forecast?.isLow ?? false,
  forecast: forecast,
);

StockForecast _until(String lastDay, int daysAhead) =>
    StockForecast(StockForecastKind.until, lastDay: lastDay, daysAhead: daysAhead);

void main() {
  group('kế hoạch sắp hết (miền)', () {
    test(
      'đã sắp hết thì ngày là hôm nay; còn đủ nhiều thì ngày là lúc còn đủ 7 ngày; không dự kiến thì không có mục',
      () {
        final plan = planLowStock([
          _summary(1, _until('2026-12-09', 4)),
          _summary(2, _until('2026-12-12', 7)),
          _summary(3, _until('2026-12-20', 15)),
          _summary(4, const StockForecast(StockForecastKind.shortToday)),
          _summary(5, const StockForecast(StockForecastKind.wholeSchedule)),
          _summary(6, const StockForecast(StockForecastKind.beyondHorizon)),
          _summary(7, null),
        ], _now);
        expect(
          [for (final e in plan.entries) (e.productId, e.day)],
          [(1, _today), (2, _today), (4, _today), (3, '2026-12-13')],
        );
        expect(plan.lowProductIds, [1, 2, 4]);
      },
    );

    test('còn đủ 8 ngày: sắp hết từ ngày mai', () {
      final plan = planLowStock([_summary(1, _until('2026-12-13', 8))], _now);
      expect(plan.entries.single.day, '2026-12-06');
      expect(plan.lowProductIds, isEmpty);
    });
  });

  group('đồng bộ với phần Android', () {
    Future<int> product(AppBootstrap state, String name, double box) async => state.createProductWithIngredientsAndBox(
      name: name,
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
      initialBoxRemaining: box,
    );

    test('bật nhắc giờ: sản phẩm sắp hết có mục hôm nay; đủ nhiều thì có mục từ lúc còn đủ 7 ngày', () {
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
        late int low;
        late int plenty;
        unawaited(
          (() async {
            low = await product(state, 'Magie', 8);
            plenty = await product(state, 'Kẽm', 100);
            final today = dayKey(clock.now());
            await state.addSchedule(low, 480, 4, validFrom: today);
            await state.addSchedule(plenty, 480, 4, validFrom: today);
          })(),
        );
        async.flushMicrotasks();
        final coordinator = startTestCoordinator(state);
        async.flushMicrotasks();

        // 8 viên, 4 viên mỗi ngày từ hôm nay: đủ đến hết ngày mai, đang sắp hết. 100 viên: đủ 25 ngày (đến hết 29/12), sắp hết từ 22/12.
        final sync = scheduler.lowStock!;
        expect(sync.enabled, isTrue);
        expect(sync.lowProductIds, [low]);
        expect({for (final e in sync.entries) e.productId: e.day}, {low: _today, plenty: '2026-12-22'});
        // Tên và số còn lại dự kiến sáng ngày báo (chủ dự án yêu cầu 08/12/2026): Kẽm dùng 4 viên/ngày từ 05/12 tới
        // 21/12 thì sáng 22/12 còn 32 viên.
        expect(
          {for (final e in sync.entries) e.productId: e.text},
          {low: 'Magie: còn 8 viên', plenty: 'Kẽm: còn 32 viên'},
        );

        // Tắt "Hiện tên sản phẩm trên thông báo": chỉ câu chung, không tên.
        unawaited(
          (() async {
            final dayTimes = (await state.settingsRepository.read()).dayTimes;
            await state.settingsRepository.saveDayTimes(dayTimes.copyWith(reminderShowDetails: false));
          })(),
        );
        async.flushMicrotasks();
        expect([for (final e in scheduler.lowStock!.entries) e.text], [null, null]);

        // Tắt công tắc riêng: hủy.
        unawaited(state.settingsRepository.setLowStockNotice(false));
        async.flushMicrotasks();
        expect(scheduler.lowStock!.enabled, isFalse);
        expect(scheduler.lowStock!.entries, isEmpty);

        // Bật lại.
        unawaited(state.settingsRepository.setLowStockNotice(true));
        async.flushMicrotasks();
        expect(scheduler.lowStock!.enabled, isTrue);
        expect(scheduler.lowStock!.lowProductIds, [low]);

        // Rút đồng ý nhắc giờ: hủy.
        unawaited(state.journal.withdrawNotificationConsent());
        async.flushMicrotasks();
        expect(scheduler.lowStock!.enabled, isFalse);
        coordinator.dispose();
      }, initialTime: _now);
    });
  });

  group('chạm thông báo', () {
    test('"openSupplements" từ phần Android thành thao tác mở tab Bổ sung', () {
      expect(NotificationAction.fromMap({'kind': 'openSupplements'}).kind, NotificationActionKind.openSupplements);
      expect(NotificationAction.fromMap({'kind': 'openTodayDoses'}).kind, NotificationActionKind.openTodayDoses);
    });

    testWidgets('màn chính chuyển sang tab Bổ sung khi có yêu cầu', (tester) async {
      final state = testApp();
      addTearDown(state.dispose);
      final requests = ValueNotifier(0);
      addTearDown(requests.dispose);
      await pumpApp(tester, state, testHomeScreen(state, supplementsRequests: requests));
      expect(find.byType(SupplementsScreen), findsNothing);
      requests.value++;
      await tester.pumpAndSettle();
      expect(find.byType(SupplementsScreen), findsOneWidget);
    });
  });

  group('Tôi → Nhắc giờ', () {
    final consent = SettingsData(notificationConsent: HealthConsentStatus('notif-1', _now));

    test('công tắc mặc định bật; tắt ghi khóa riêng, bật lại xóa khóa', () async {
      final settings = FakeSettingsRepository(consent);
      final vm = NotificationSettingsViewModel(settings: settings, notifications: FakeNotificationService());
      addTearDown(vm.dispose);
      await pumpEventQueue();
      expect(vm.lowStockNotice, isTrue);
      await vm.setLowStock.execute(false);
      expect(vm.lowStockNotice, isFalse);
      expect(settings.data.uiState[UiStateKeys.lowStockNotice], '0');
      await vm.setLowStock.execute(true);
      expect(vm.lowStockNotice, isTrue);
      expect(settings.data.uiState.containsKey(UiStateKeys.lowStockNotice), isFalse);
    });

    testWidgets('màn: công tắc chỉ có khi nhắc giờ đã bật; bấm là tắt', (tester) async {
      Future<NotificationSettingsViewModel> open(SettingsData data) async {
        final vm = NotificationSettingsViewModel(
          settings: FakeSettingsRepository(data),
          notifications: FakeNotificationService(),
        );
        addTearDown(vm.dispose);
        await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
        return vm;
      }

      await open(SettingsData.empty);
      expect(find.text('Báo khi sản phẩm sắp hết'), findsNothing);

      final vm = await open(consent);
      expect(find.text('Báo khi sản phẩm sắp hết'), findsOneWidget);
      expect(find.text('Một thông báo chung lúc 9 giờ sáng, không nêu tên sản phẩm.'), findsOneWidget);
      await tester.tap(find.text('Báo khi sản phẩm sắp hết'));
      await tester.pumpAndSettle();
      expect(vm.lowStockNotice, isFalse);
      expect(
        tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Báo khi sản phẩm sắp hết')).value,
        isFalse,
      );
    });
  });
}
