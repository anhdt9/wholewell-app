// Rà soát luồng, hiệu năng, trải nghiệm 03/12/2026 (docs/audit-flow-perf-ux-2026-12-03.md), nhóm sửa lỗi không cần đặc
// tả: L1 giờ ghi lấy lúc chạm và màn tự đổi pha, L4 không nháy ngày trống, L6 giờ tương lai ở sheet nhắc giờ và chữ phản
// hồi theo kiểu, H4 báo cáo không tính lại khi chỉ trạng thái giao diện đổi, H7 bỏ lệnh tìm cũ, H8 đo chữ, T4 mở màn
// một lần, T5 chỉ nhận mã sản phẩm. H1 (băm thư viện một lần): test/bundled_db_asset_store_test.dart.
import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/background_host.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/l10n/app_localizations.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';
import 'package:wholewell/ui/core/push_once.dart';
import 'package:wholewell/ui/core/text_measure.dart';
import 'package:wholewell/ui/schedule/view_models/reminder_confirm_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/today_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/today_doses_screen.dart';
import 'package:wholewell/ui/home/widgets/home_screen.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';

import '../testing/fakes/fake_backup_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

Schedule _at(int id, int minutes) => Schedule(id, _zinc.id, minutes, 1, '2026-11-01', null);

/// Lần uống hôm nay với giờ đổi được.
({TodayDosesViewModel vm, FakeSupplementDoseRepository doses, FakeScheduleRepository schedules}) _todayDoses(
  DateTime Function() now,
) {
  final schedules = FakeScheduleRepository();
  final doses = FakeSupplementDoseRepository();
  for (final d in [DateTime(2026, 11, 29), DateTime(2026, 11, 30)]) {
    schedules.setDay(dayKey(d), (schedules: [_at(1, 8 * 60)], occurrences: const []));
  }
  final vm = TodayDosesViewModel(
    schedules: schedules,
    supplements: FakeSupplementRepository((products: [_summary(_zinc)], ingredients: const {})),
    settings: FakeSettingsRepository(SettingsData.empty),
    journalDay: FakeJournalDayRepository(),
    doses: doses,
    pack: testPack,
    now: now,
  );
  addTearDown(vm.dispose);
  return (vm: vm, doses: doses, schedules: schedules);
}

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('L1: giờ ghi lấy lúc chạm, màn tự đổi pha', () {
    test('mốc đổi pha kế tiếp: vào khung (−2 giờ), 1 giờ trước, đúng giờ uống, quá giờ (+2 giờ), nửa đêm', () {
      final times = [8 * 60];
      expect(nextSchedulePhaseChange(times, DateTime(2026, 11, 29, 5)), DateTime(2026, 11, 29, 5, 59, 1));
      expect(nextSchedulePhaseChange(times, DateTime(2026, 11, 29, 6, 30)), DateTime(2026, 11, 29, 7));
      expect(nextSchedulePhaseChange(times, DateTime(2026, 11, 29, 7)), DateTime(2026, 11, 29, 8));
      expect(nextSchedulePhaseChange(times, DateTime(2026, 11, 29, 8)), DateTime(2026, 11, 29, 10, 1));
      expect(nextSchedulePhaseChange(times, DateTime(2026, 11, 29, 11)), DateTime(2026, 11, 30));
      for (final (now, phase) in [
        (DateTime(2026, 11, 29, 5, 59), ScheduleWindowPhase.early),
        (DateTime(2026, 11, 29, 5, 59, 1), ScheduleWindowPhase.inWindow),
        (DateTime(2026, 11, 29, 10, 0, 59), ScheduleWindowPhase.inWindow),
        (DateTime(2026, 11, 29, 10, 1), ScheduleWindowPhase.overdue),
      ]) {
        expect(
          classifySchedulePhase(schedule: _at(1, 8 * 60), scheduleDay: '2026-11-29', now: now),
          phase,
          reason: '$now',
        );
      }
    });

    testWidgets('Lần uống hôm nay: mở lúc 08:05, chạm "Đã uống" lúc 08:40 thì ghi 08:40', (tester) async {
      var now = DateTime(2026, 11, 29, 8, 5);
      final f = _todayDoses(() => now);
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.vm));
      now = DateTime(2026, 11, 29, 8, 40);
      await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
      await tester.pumpAndSettle();
      expect(f.doses.calls, ['take:1:2026-11-29:08:40:ask']);
    });

    testWidgets('Lần uống hôm nay: nút tự đổi từ "Uống sớm?" sang "Đã uống" khi tới đúng giờ uống', (tester) async {
      var now = DateTime(2026, 11, 29, 7, 30);
      final f = _todayDoses(() => now);
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.vm));
      expect(find.text('Uống sớm?'), findsOneWidget);
      now = DateTime(2026, 11, 29, 8);
      await tester.pump(const Duration(minutes: 30));
      await tester.pump();
      expect(find.text('Uống sớm?'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
    });

    testWidgets('qua nửa đêm: app trở lại thì chuyển sang lịch của ngày mới', (tester) async {
      var now = DateTime(2026, 11, 29, 23, 50);
      final f = _todayDoses(() => now);
      await pumpScreen(tester, TodayDosesScreen(viewModel: f.vm));
      expect(f.vm.day, '2026-11-29');
      now = DateTime(2026, 11, 30, 8, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(f.vm.day, '2026-11-30');
      await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
      await tester.pumpAndSettle();
      expect(f.doses.calls, ['take:1:2026-11-30:08:10:ask']);
    });

    testWidgets('thẻ lần uống kế tiếp ở Hôm nay: ghi giờ lúc chạm; đã ra khỏi khung thì không ghi', (tester) async {
      var now = DateTime(2026, 11, 29, 8, 5);
      await withClock(Clock(() => now), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        final pid = await state.createProductWithIngredientsAndBox(
          name: 'Kẽm 15',
          countUnit: CountUnit.tablet,
          unitsPerServing: 1,
          ingredients: const [
            IngredientDraft(
              nutrientId: 'zinc',
              form: 'unknown',
              amountPerServing: 15,
              unit: 'mg',
              labelAmount: 15,
              labelUnit: 'mg',
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
          ],
          initialBoxRemaining: 30,
        );
        await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        final take = find.widgetWithText(FilledButton, 'Đã uống');
        expect(take, findsOneWidget);
        // Màn đã dựng lúc 08:05; chạm lúc 10:30 (đã quá giờ): không ghi, thẻ đổi sang "Đánh dấu".
        now = DateTime(2026, 11, 29, 10, 30);
        await tester.tap(take);
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, isEmpty);
        expect(find.widgetWithText(OutlinedButton, 'Đánh dấu'), findsOneWidget);

        // Lùi về 08:40 (trong khung): thẻ tự đổi khi app trở lại, ghi đúng 08:40.
        now = DateTime(2026, 11, 29, 8, 40);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Đã uống'));
        await tester.pumpAndSettle();
        final dose = (await state.dayData()).doses.single;
        expect(dose.at, DateTime(2026, 11, 29, 8, 40));
      });
    });

    testWidgets('thẻ lần uống quá giờ ở Hôm nay: Đánh dấu mở Lần uống hôm nay ở đúng giờ đó (rà soát UX 09/12, U2)', (
      tester,
    ) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 29, 10, 30)), () async {
        final state = await _readyState(pack);
        addTearDown(state.dispose);
        final pid = await state.createProductWithIngredientsAndBox(
          name: 'Kẽm 15',
          countUnit: CountUnit.tablet,
          unitsPerServing: 1,
          ingredients: const [
            IngredientDraft(
              nutrientId: 'zinc',
              amountPerServing: 15,
              unit: 'mg',
              labelAmount: 15,
              labelUnit: 'mg',
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
          ],
          initialBoxRemaining: 30,
        );
        await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(OutlinedButton, 'Đánh dấu'));
        await tester.pumpAndSettle();
        expect(tester.widget<TodayDosesScreen>(find.byType(TodayDosesScreen)).initialTime, 8 * 60);
      });
    });
  });

  group('L4: không nháy ngày trống khi đang tải', () {
    testWidgets('Hôm nay: chờ nhật ký tải xong mới dựng, không dựng màn từ dữ liệu rỗng trước khi có số', (
      tester,
    ) async {
      final now = clock.now();
      final today = DateTime(now.year, now.month, now.day);
      final journal = FakeJournalDayRepository()
        ..setDay(
          today,
          DayJournalData(
            foods: const [],
            doses: [
              DoseEntry(
                id: 1,
                at: now,
                day: dayKey(now),
                productId: null,
                name: 'Kẽm',
                kind: DoseKind.oneOff,
                servings: 1,
                packVersion: 'test',
                lines: const [
                  IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 15}),
                ],
                deductions: const [],
              ),
            ],
            workouts: const [],
            last7: const [],
            workouts7: const [],
          ),
        )
        ..loadingDays.add(today);
      final vm = TodayViewModel(
        viewedDay: InMemoryViewedDayRepository(initialDay: today),
        journalDay: journal,
        settings: FakeSettingsRepository(
          const SettingsData(
            profile: Profile(
              ageYears: 30,
              sex: Sex.male,
              heightCm: 170,
              weightKg: 65,
              activityLevel: ActivityLevel.active,
            ),
          ),
        ),
        schedules: FakeScheduleRepository(),
        supplements: FakeSupplementRepository(),
        doses: FakeSupplementDoseRepository(),
        backup: FakeBackupRepository(),
        notifications: FakeNotificationService(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, Scaffold(body: TodayScreen(viewModel: vm)), settle: false);
      await tester.pump();
      expect(vm.loaded, isFalse);
      expect(find.byType(ListView), findsNothing);

      journal.finishLoading(today);
      await tester.pumpAndSettle();
      expect(vm.loaded, isTrue);
      expect(find.byType(ListView), findsOneWidget);

      // Lùi ngày, ngày mới chưa tải: giữ nội dung đang có, không dựng màn từ dữ liệu rỗng.
      final yesterday = today.subtract(const Duration(days: 1));
      journal.loadingDays.add(yesterday);
      final list = tester.widget(find.byType(ListView));
      vm.setDay(yesterday);
      await tester.pump();
      expect(identical(tester.widget(find.byType(ListView)), list), isTrue);
      journal.finishLoading(yesterday);
      await tester.pumpAndSettle();
      expect(identical(tester.widget(find.byType(ListView)), list), isFalse);
    });
  });

  group('L6', () {
    test('sheet nhắc giờ: 00:30 chọn 23:00 thì ghi 23:00 hôm qua, không ghi giờ tương lai', () async {
      var now = DateTime(2026, 11, 30, 0, 30);
      final vm = ReminderConfirmViewModel(
        schedules: FakeScheduleRepository(),
        supplements: FakeSupplementRepository((products: [_summary(_zinc)], ingredients: const {})),
        journalDay: FakeJournalDayRepository(),
        doses: FakeSupplementDoseRepository(),
        notifications: FakeNotificationService(),
        pack: testPack,
        timeOfDay: 23 * 60,
        now: () => now,
      );
      addTearDown(vm.dispose);
      expect(vm.logAt, DateTime(2026, 11, 30, 0, 30));
      vm.setPickedMinutes(23 * 60);
      expect(vm.logAt, DateTime(2026, 11, 29, 23));
      // Mở sheet lúc 08:30, chờ tới 08:33 rồi chọn 08:33: vẫn là hôm nay.
      now = DateTime(2026, 11, 30, 8, 30);
      final later = ReminderConfirmViewModel(
        schedules: FakeScheduleRepository(),
        supplements: FakeSupplementRepository((products: [_summary(_zinc)], ingredients: const {})),
        journalDay: FakeJournalDayRepository(),
        doses: FakeSupplementDoseRepository(),
        notifications: FakeNotificationService(),
        pack: testPack,
        timeOfDay: 8 * 60,
        now: () => now,
      );
      addTearDown(later.dispose);
      now = DateTime(2026, 11, 30, 8, 33);
      later.setPickedMinutes(8 * 60 + 33);
      expect(later.logAt, DateTime(2026, 11, 30, 8, 33));
    });

    test('chữ phản hồi lấy từ app_vi.arb theo kiểu tóm tắt', () {
      final l10n = lookupAppLocalizations(appLocale);
      expect(
        feedbackSummaryText(l10n, const LoggedSummary('Phở bò', portion: '1 Bát vừa')),
        'Đã ghi Phở bò, 1 Bát vừa',
      );
      expect(feedbackSummaryText(l10n, const LoggedSummary('Kẽm 15')), 'Đã ghi Kẽm 15');
      expect(feedbackSummaryText(l10n, const LoggedSummary('Kẽm 15', outOfStock: true)), 'Đã ghi Kẽm 15 · Kho đã hết');
      expect(feedbackSummaryText(l10n, const ScheduledLoggedSummary(8 * 60)), 'Đã ghi lần uống 08:00 theo lịch');
      expect(feedbackSummaryText(l10n, const ScheduledLoggedSummary(null)), 'Đã ghi lần uống thêm');
      expect(feedbackSummaryText(l10n, const SavedSummary('Phở bò', '2 Bát vừa')), 'Đã lưu Phở bò, 2 Bát vừa');
      expect(feedbackSummaryText(l10n, const SaveFailedSummary()), 'Chưa lưu được. Thử lại');
      expect(
        feedbackSummaryText(l10n, const StorageFullSummary()),
        'Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ.',
      );
      expect(
        feedbackSummaryText(l10n, const CustomFoodUnreadableSummary()),
        'Không đọc được số liệu của món đã lưu này. Hãy nhập lại món theo nhãn.',
      );
    });
  });

  test('H7: gõ nhanh thì lệnh tìm đang chờ bị thay, chỉ chạy lệnh mới nhất', () async {
    final host = await BackgroundHost.spawn<List<String>>(() => <String>[]);
    addTearDown(host.close);
    // Lệnh đầu chạy; ba lệnh sau tới khi lệnh đầu chưa xong: lệnh 2, 3 bị thay, chỉ lệnh 4 chạy.
    final results = await Future.wait([
      for (final q in ['a', 'ab', 'abc', 'abcd']) host.runLatest(#search, _record(q), superseded: const ['bỏ']),
    ]);
    expect(results[0], ['a']);
    expect(results[1], ['bỏ']);
    expect(results[2], ['bỏ']);
    expect(results[3], ['a', 'abcd']);
  });

  testWidgets('H8: đo chữ cho cùng kết quả như TextPainter', (tester) async {
    const style = TextStyle(fontSize: 14);
    const scaler = TextScaler.linear(1.5);
    final direct = TextPainter(
      text: const TextSpan(text: 'Hôm nay, 3 tháng 12', style: style),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
    )..layout();
    addTearDown(direct.dispose);
    expect(measureTextWidth('Hôm nay, 3 tháng 12', style, scaler: scaler, direction: TextDirection.ltr), direct.width);
    expect(
      measureTextLines('Kẽm 15 · 1 viên', style, maxWidth: 40, scaler: scaler, direction: TextDirection.ltr),
      greaterThan(1),
    );
  });

  testWidgets('T4: chạm nhanh hai lần chỉ mở một màn', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(onPressed: () => unawaited(context.pushOnce<void>('/next')), child: const Text('Mở')),
          ),
        ),
        GoRoute(
          path: '/next',
          builder: (_, _) => const Scaffold(body: Text('Màn mới')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Mở'));
    await tester.tap(find.text('Mở'), warnIfMissed: false);
    await tester.pumpAndSettle();
    // Chạm thêm vào màn dưới khi màn mới đã mở cũng không mở thêm.
    final below = tester.element(find.text('Mở', skipOffstage: false));
    unawaited(below.pushOnce<void>('/next'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.matches, hasLength(2));
    expect(find.text('Màn mới'), findsOneWidget);
  });

  test('T5: chỉ nhận mã sản phẩm (EAN, UPC), bỏ QR', () {
    expect(
      firstProductCode(const [
        Barcode(rawValue: 'https://vd.vn', format: BarcodeFormat.qrCode),
        Barcode(rawValue: ' 0123456789012 ', format: BarcodeFormat.ean13),
      ]),
      '0123456789012',
    );
    expect(firstProductCode(const [Barcode(rawValue: 'ABC', format: BarcodeFormat.code128)]), isNull);
  });

  testWidgets('H4: đổi trạng thái giao diện (đã xem cờ vượt) không làm Hôm nay tính lại báo cáo', (tester) async {
    final state = await _readyState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final vm = tester.widget<HomeScreen>(find.byType(HomeScreen)).todayViewModel;
    final before = vm.report;
    await state.journal.setUiState('test_key', 'x');
    await tester.pumpAndSettle();
    expect(identical(vm.report, before), isTrue);
    await state.saveProfile(
      const Profile(ageYears: 31, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
    );
    await tester.pumpAndSettle();
    expect(identical(vm.report, before), isFalse);
  });
}

/// Lệnh tìm giả: ghi lại chữ đã chạy, trả danh sách chữ đã chạy tới giờ.
BackgroundCall<List<String>, List<String>> _record(String q) => (ran) async {
  ran.add(q);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return List.of(ran);
};
