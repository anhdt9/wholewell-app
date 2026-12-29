// Lần uống: giờ ghi lấy lúc chạm, nút tự đổi pha, qua nửa đêm, sheet nhắc giờ.
// (Tách từ `audit_flow_perf_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/l10n/app_localizations.dart';
import 'package:wholewell/ui/common/food_feedback_sheet.dart';
import 'package:wholewell/ui/schedule/view_models/reminder_confirm_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/today_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/today_doses_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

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
  final state = testApp(pack: pack, repo: memoryJournalRepository());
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

    testWidgets('thẻ lần uống quá giờ ở Hôm nay: chạm thẻ mở Lần uống hôm nay ở đúng giờ đó (rà soát UX 09/12, U2); '
        '"Đánh dấu" hỏi giờ ngay trên thẻ (ux-thao-tac-2026-12-18, mục 7)', (tester) async {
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
        expect(find.byType(TodayDosesScreen), findsNothing);
        expect(find.text('OK'), findsOneWidget, reason: 'bộ chọn giờ mở ngay trên Hôm nay');
        await tester.tap(find.text('Huỷ'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Lần uống 08:00'));
        await tester.pumpAndSettle();
        expect(tester.widget<TodayDosesScreen>(find.byType(TodayDosesScreen)).initialTime, 8 * 60);
      });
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
        pack: testPack,
        timeOfDay: 8 * 60,
        now: () => now,
      );
      addTearDown(later.dispose);
      now = DateTime(2026, 11, 30, 8, 33);
      later.setPickedMinutes(8 * 60 + 33);
      expect(later.logAt, DateTime(2026, 11, 30, 8, 33));
    });

    // Rà soát luồng màn hình 17/12/2026, mục 2.5.
    test(
      'sheet nhắc giờ: giờ chưa tới thì chưa ghi được, không tự lùi sang hôm qua; nhắc của hôm qua theo giờ lịch',
      () {
        ReminderConfirmViewModel sheet(DateTime now, int timeOfDay, String day) {
          final vm = ReminderConfirmViewModel(
            schedules: FakeScheduleRepository(),
            supplements: FakeSupplementRepository((products: [_summary(_zinc)], ingredients: const {})),
            journalDay: FakeJournalDayRepository(),
            doses: FakeSupplementDoseRepository(),
            pack: testPack,
            timeOfDay: timeOfDay,
            day: day,
            now: () => now,
          );
          addTearDown(vm.dispose);
          return vm;
        }

        final today = sheet(DateTime(2026, 11, 30, 14), 14 * 60, '2026-11-30')..setPickedMinutes(15 * 60);
        expect((today.logAt, today.timeNotYet), (null, true));
        today.setPickedMinutes(13 * 60);
        expect((today.logAt, today.timeNotYet), (DateTime(2026, 11, 30, 13), false));

        // 09:00 mở lại nhắc 08:00 của hôm qua: chọn 08:00 là hôm qua; chưa chọn thì là lúc này.
        final late = sheet(DateTime(2026, 11, 30, 9), 8 * 60, '2026-11-29');
        expect(late.logAt, DateTime(2026, 11, 30, 9));
        late.setPickedMinutes(8 * 60);
        expect(late.logAt, DateTime(2026, 11, 29, 8));
        // 00:30 xác nhận nhắc 23:00 hôm qua, chọn 00:20: là hôm nay.
        final midnight = sheet(DateTime(2026, 11, 30, 0, 30), 23 * 60, '2026-11-29')..setPickedMinutes(20);
        expect(midnight.logAt, DateTime(2026, 11, 30, 0, 20));
      },
    );

    test('chữ phản hồi lấy từ app_vi.arb theo kiểu tóm tắt', () {
      final l10n = lookupAppLocalizations(appLocale);
      expect(
        feedbackSummaryText(l10n, const LoggedSummary('Phở bò', portion: '1 Bát vừa')),
        'Đã ghi Phở bò, 1 Bát vừa',
      );
      expect(feedbackSummaryText(l10n, const LoggedSummary('Kẽm 15')), 'Đã ghi Kẽm 15');
      expect(
        feedbackSummaryText(l10n, const LoggedSummary('Kẽm 15', stock: StockNotice.empty)),
        'Đã ghi Kẽm 15 · Kho đã hết',
      );
      expect(
        feedbackSummaryText(l10n, const LoggedSummary('Kẽm 15', stock: StockNotice.noBoxes)),
        'Đã ghi Kẽm 15 · Chưa có hộp',
      );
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
}
