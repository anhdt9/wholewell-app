// Use case không giữ state (ADR 0015, PR 5a-3c): DailyReport, ScheduleSafety, ReminderSync.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/domain/use_cases/daily_report_use_case.dart';
import 'package:wholewell/domain/use_cases/reminder_sync_use_case.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';
import 'package:wholewell/platform/notification_scheduler.dart';

import '../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 24, 9);
const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

void main() {
  test('DailyReport: báo cáo ngày giống hệt báo cáo của DiaryController', () {
    return withClock(Clock.fixed(_now), () async {
      final journal = InMemoryJournalRepository();
      final state = testAppState(repo: journal);
      addTearDown(state.dispose);
      await state.start();
      await state.saveProfile(_profile);
      await state.diary.addWater(_now, 250);
      await journal.addFood(
        FoodEntryInput(
          at: _now,
          meal: Meal.breakfast,
          name: 'Cá',
          portionUnit: 'g',
          portionQty: 100,
          addedSugarKnown: true,
          packVersion: 'p',
          lines: const [
            IntakeLine(nutrientId: 'vitD', source: IntakeSource.food, amounts: {'vitD': 120}),
          ],
        ),
      );
      await state.reload();

      final data = await loadDayJournalData(journal, _now);
      final uc = DailyReportUseCase(testPack);
      final mine = uc.daily(_profile, data);
      final old = state.report()!;
      expect(mine.ulFlags.map((f) => f.nutrientId), old.ulFlags.map((f) => f.nutrientId));
      expect(mine.ulFlags, isNotEmpty, reason: '120 µg vitamin D vượt giới hạn 100 µg');
      expect(uc.period7(_profile, data).loggedDaysCount, state.periodReport7Days()!.loggedDaysCount);
    });
  });

  group('ScheduleSafety', () {
    const uc = ScheduleSafetyUseCase.new;

    test('chữ ký không phụ thuộc thứ tự câu nhắc', () {
      const a = ScheduleNotice(
        ruleId: 'r1',
        severity: 'notice',
        timeOfDay: 480,
        productIds: [1],
        uncertain: false,
        messageVi: '',
      );
      const b = ScheduleNotice(
        ruleId: 'r2',
        severity: 'notice',
        timeOfDay: 1200,
        productIds: [2, 3],
        uncertain: false,
        messageVi: '',
      );
      expect(ScheduleSafetyUseCase.signature([a, b]), ScheduleSafetyUseCase.signature([b, a]));
      expect(ScheduleSafetyUseCase.signature([a, b]), 'r1@480@1|r2@1200@2,3');
    });

    test('không hồ sơ hoặc không lịch: không cờ, không câu nhắc; câu "Bạn có biết" chỉ khi xem hôm nay', () {
      final s = uc(testPack);
      expect(s.ulFlags(profile: null, schedules: const [], products: const [], ingredients: const {}), isEmpty);
      expect(s.notices(schedules: const [], ingredients: const {}, dayTimes: const DayTimesSettings()), isEmpty);
      expect(
        s.tipRule(
          day: _now,
          isViewingToday: false,
          dayTimes: const DayTimesSettings(),
          hasUlWarnings: false,
          tipHidden: false,
          notices: const [],
          products: const [],
          ingredients: const {},
        ),
        isNull,
      );
    });

    test('cờ vượt giới hạn theo tổng lịch hằng ngày', () {
      return withClock(Clock.fixed(_now), () async {
        final journal = InMemoryJournalRepository();
        final pid = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
        await journal.saveProductIngredients(pid, const [
          IngredientDraft(nutrientId: 'vitD', form: 'unknown', labelAmount: 75, labelUnit: 'ug'),
        ]);
        final today = dayKey(_now);
        await journal.addSchedule(pid, 480, 1, validFrom: today);
        await journal.addSchedule(pid, 1200, 1, validFrom: today);
        final flags = uc(testPack).ulFlags(
          profile: _profile,
          schedules: await journal.schedulesOn(today),
          products: await journal.listProducts(),
          ingredients: await journal.allProductIngredients(),
        );
        expect(flags.map((f) => f.nutrientId), contains('vitD'), reason: '2 × 75 µg > 100 µg');
      });
    });
  });

  group('ReminderSync', () {
    test('khung giờ: gom theo giờ, sắp theo giờ, tên không lặp, chỉ hiện tên khi bật', () {
      return withClock(Clock.fixed(_now), () async {
        final journal = InMemoryJournalRepository();
        final a = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
        final b = await journal.addProduct('Magie', CountUnit.tablet, 1);
        final today = dayKey(_now);
        await journal.addSchedule(b, 1200, 1, validFrom: today);
        await journal.addSchedule(a, 480, 1, validFrom: today);
        await journal.addSchedule(a, 480, 2, validFrom: today);
        final schedules = await journal.schedulesOn(today);
        final products = await journal.listProducts();

        final shown = ReminderSyncUseCase.slots(todaySchedules: schedules, products: products, showDetails: true);
        expect(
          [for (final s in shown) (s.timeOfDayMinutes, s.itemCount, s.detailText)],
          [(480, 2, 'Vitamin D'), (1200, 1, 'Magie')],
        );
        final hidden = ReminderSyncUseCase.slots(todaySchedules: schedules, products: products, showDetails: false);
        expect(hidden.every((s) => s.detailText == null), isTrue);
      });
    });

    test('đồng bộ: chưa đồng ý thì hủy hết; chưa có quyền thì không đổi; có quyền thì đặt khung', () async {
      const slot = ScheduledReminderSlot(timeOfDayMinutes: 480, itemCount: 1, scheduleIds: [1]);
      final scheduler = FakeNotificationScheduler()..syncedSlots = const [slot];
      final uc = ReminderSyncUseCase(scheduler);
      expect(await uc.sync(enabled: false, slots: const [slot]), isTrue);
      expect(scheduler.syncedSlots, isEmpty);

      scheduler.granted = false;
      expect(await uc.sync(enabled: true, slots: const [slot]), isFalse);
      expect(scheduler.syncedSlots, isEmpty);

      scheduler.granted = true;
      expect(await uc.sync(enabled: true, slots: const [slot]), isTrue);
      expect(scheduler.syncedSlots, hasLength(1));
    });

    test('khung đã xử lý hết khi mọi lịch trong khung đã đánh dấu (uống hoặc bỏ qua)', () {
      const schedules = [
        Schedule(1, 10, 480, 1, '2026-11-01', null),
        Schedule(2, 11, 480, 1, '2026-11-01', null),
        Schedule(3, 11, 1200, 1, '2026-11-01', null),
      ];
      expect(
        ReminderSyncUseCase.handledWindows(
          todaySchedules: schedules,
          todayOccurrences: const [Occurrence(1, '2026-11-24', OccurrenceStatus.taken, 5)],
        ),
        isEmpty,
      );
      expect(
        ReminderSyncUseCase.handledWindows(
          todaySchedules: schedules,
          todayOccurrences: const [
            Occurrence(1, '2026-11-24', OccurrenceStatus.taken, 5),
            Occurrence(2, '2026-11-24', OccurrenceStatus.skipped, null),
          ],
        ),
        {480},
      );
    });
  });
}
