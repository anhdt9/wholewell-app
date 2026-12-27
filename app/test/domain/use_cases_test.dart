// Use case không giữ state (ADR 0015, PR 5a-3c): DailyReport, ScheduleSafety, ReminderSync.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/domain/use_cases/daily_report_use_case.dart';
import 'package:wholewell/domain/use_cases/reminder_sync_use_case.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';

import '../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 24, 9);
const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

void main() {
  test('DailyReport: báo cáo ngày giống hệt báo cáo đọc thẳng từ nhật ký (readDayReport)', () {
    return withClock(Clock.fixed(_now), () async {
      final journal = memoryJournalRepository();
      final state = testApp(repo: journal);
      addTearDown(state.dispose);
      await state.start();
      await state.saveProfile(_profile);
      await state.addWater(_now, 250);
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

      final data = await loadDayJournalData(journal, _now);
      final uc = DailyReportUseCase(testPack);
      final mine = uc.daily(_profile, data);
      final old = (await readDayReport(journal, testPack, _now))!;
      expect(mine.ulFlags.map((f) => f.nutrientId), old.ulFlags.map((f) => f.nutrientId));
      expect(mine.ulFlags, isNotEmpty, reason: '120 µg vitamin D vượt giới hạn 100 µg');
      expect(uc.period7(_profile, data).loggedDaysCount, 1);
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
      expect(
        s.notices(day: dayKey(_now), schedules: const [], ingredients: const {}, dayTimes: const DayTimesSettings()),
        isEmpty,
      );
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
        final journal = memoryJournalRepository();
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

    test(
      'todayUlFlags: cộng lần đã uống hôm nay (cả của thời gian biểu đã tắt) với phần chưa uống của lịch đang chạy',
      () {
        return withClock(Clock.fixed(_now), () async {
          final journal = memoryJournalRepository();
          // Vitamin D 60 µg mỗi lần; giới hạn 100 µg một ngày: mỗi lần riêng lẻ chưa vượt, hai lần thì vượt.
          final pid = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
          await journal.saveProductIngredients(pid, const [
            IngredientDraft(nutrientId: 'vitD', form: 'unknown', labelAmount: 60, labelUnit: 'ug'),
          ]);
          final today = dayKey(_now);
          final products = await journal.listProducts();
          final ingredients = await journal.allProductIngredients();
          // Lần đã uống hôm nay theo thời gian biểu cũ (đã tắt nên không còn trong lịch hôm nay).
          final taken = DoseEntry(
            id: 1,
            at: _now,
            day: today,
            productId: pid,
            name: 'Vitamin D',
            kind: DoseKind.scheduled,
            servings: 1,
            packVersion: 'p',
            lines: doseLinesFromIngredients(testPack, ingredients[pid]!, 1),
            deductions: const [],
          );
          // Lịch đang chạy (thời gian biểu mới): còn một lần chưa uống.
          await journal.addSchedule(pid, 1200, 1, validFrom: today);
          final pending = await journal.schedulesOn(today);

          List<String> flagged({required List<Schedule> pending, required List<DoseEntry> taken}) => [
            for (final f in uc(testPack).todayUlFlags(
              profile: _profile,
              pending: pending,
              taken: taken,
              products: products,
              ingredients: ingredients,
            ))
              f.nutrientId,
          ];

          expect(
            flagged(pending: pending, taken: const []),
            isEmpty,
            reason: 'một lần 60 µg chưa vượt 100 µg',
          );
          expect(
            flagged(pending: const [], taken: [taken]),
            isEmpty,
            reason: 'chỉ lần đã uống, chưa vượt',
          );
          expect(flagged(pending: pending, taken: [taken]), [
            'vitD',
          ], reason: '60 µg đã uống + 60 µg chưa uống = 120 µg');
          expect(
            uc(testPack).todayUlFlags(
              profile: null,
              pending: pending,
              taken: [taken],
              products: products,
              ingredients: ingredients,
            ),
            isEmpty,
            reason: 'chưa có hồ sơ',
          );
        });
      },
    );

    // Kiểm toán dinh dưỡng 24/12/2026 (D17).
    test('canxi 23:55 và sắt 00:05: chỉ nhắc khi hai lần thật sự ở hai ngày liền nhau', () async {
      final journal = memoryJournalRepository();
      Future<int> product(String name, String nutrientId, double mg) async {
        final id = await journal.addProduct(name, CountUnit.tablet, 1);
        await journal.saveProductIngredients(id, [
          IngredientDraft(nutrientId: nutrientId, form: 'unknown', labelAmount: mg, labelUnit: 'mg'),
        ]);
        return id;
      }

      final calcium = await product('Canxi', 'calcium', 300);
      final iron = await product('Sắt', 'iron', 10);
      final ingredients = await journal.allProductIngredients();
      const monday = '2026-12-14';
      const start = '2026-12-01';
      bool warns({
        int calciumDays = allWeekdays,
        int ironDays = allWeekdays,
        String calciumFrom = start,
        String? ironTo,
      }) => uc(testPack)
          .notices(
            day: monday,
            schedules: [
              Schedule(1, calcium, 23 * 60 + 55, 1, calciumFrom, null, weekdays: calciumDays),
              Schedule(2, iron, 5, 1, start, ironTo, weekdays: ironDays),
            ],
            ingredients: ingredients,
            dayTimes: const DayTimesSettings(),
          )
          .any((n) => n.ruleId == 'ca_iron_co_timing');

      const mon = 1;
      const monTue = 3;
      const sunMon = 1 << 6 | 1;
      expect(warns(), isTrue, reason: 'mỗi ngày');
      expect(
        warns(calciumDays: mon, ironDays: mon),
        isFalse,
        reason: 'cùng thứ hai: cách nhau gần 24 giờ',
      );
      expect(
        warns(calciumDays: mon, ironDays: monTue),
        isTrue,
        reason: 'canxi tối thứ hai, sắt 0 giờ 5 thứ ba',
      );
      expect(
        warns(calciumDays: sunMon, ironDays: mon),
        isTrue,
        reason: 'canxi tối chủ nhật, sắt 0 giờ 5 thứ hai',
      );
      expect(
        warns(calciumFrom: monday, ironTo: '2026-12-15'),
        isFalse,
        reason: 'canxi từ hôm nay, sắt hết hôm nay',
      );
      expect(warns(calciumFrom: monday), isTrue, reason: 'canxi từ hôm nay, sắt còn chạy ngày mai');
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D18): dữ liệu cũ hoặc bản khôi phục.
    test('sản phẩm chỉ có magie ghi theo hợp chất chưa rõ dạng: lịch báo vượt như ngày', () {
      const product = Product(1, 'Magie', CountUnit.tablet, 1);
      const ingredients = {
        1: [
          ProductIngredient(
            id: 1,
            productId: 1,
            nutrientId: 'magnesium',
            freeName: null,
            form: NutrientForm.unknown,
            amountPerServing: 400,
            unit: 'mg',
            labelAmount: 400,
            labelUnit: 'mg',
            isCompound: true,
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
      };
      const products = [
        ProductSummary(
          product: product,
          validRemaining: 30,
          expiredRemaining: 0,
          nearestExpiryMonth: null,
          estimatedDaysLeft: null,
          isLowStock: false,
        ),
      ];
      final schedules = [Schedule(1, 1, 8 * 60, 1, dayKey(_now), null)];
      List<(String, double)> flags({Set<int>? forProductIds}) => [
        for (final f in uc(testPack).ulFlags(
          profile: _profile,
          schedules: schedules,
          products: products,
          ingredients: ingredients,
          forProductIds: forProductIds,
        ))
          (f.nutrientId, f.amount),
      ];
      expect(flags(), [('magnesium', 400.0)]);
      expect(flags(forProductIds: {1}), [('magnesium', 400.0)], reason: 'màn Đặt lịch, trước khi lưu');
      expect(
        [
          for (final f in uc(testPack).todayUlFlags(
            profile: _profile,
            pending: schedules,
            taken: const [],
            products: products,
            ingredients: ingredients,
          ))
            f.nutrientId,
        ],
        ['magnesium'],
      );
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D17).
    test('sắt quanh một lần kẽm: hai lần sắt cách nhau hai giờ không bị cộng thành "cùng lúc"', () {
      return withClock(Clock.fixed(_now), () async {
        final journal = memoryJournalRepository();
        Future<int> product(String name, String nutrientId, double mg) async {
          final id = await journal.addProduct(name, CountUnit.tablet, 1);
          await journal.saveProductIngredients(id, [
            IngredientDraft(nutrientId: nutrientId, form: 'unknown', labelAmount: mg, labelUnit: 'mg'),
          ]);
          return id;
        }

        final morning = await product('Sắt 13 mg', 'iron', 13);
        final zinc = await product('Kẽm 8 mg', 'zinc', 8);
        final later = await product('Sắt 12 mg', 'iron', 12);
        final ingredients = await journal.allProductIngredients();
        List<String> notices(int morningAt, int zincAt, int laterAt) => [
          for (final n in uc(testPack).notices(
            day: dayKey(_now),
            schedules: [
              for (final (i, (productId, time)) in [(morning, morningAt), (zinc, zincAt), (later, laterAt)].indexed)
                Schedule(i + 1, productId, time, 1, dayKey(_now), null),
            ],
            ingredients: ingredients,
            dayTimes: const DayTimesSettings(),
          ))
            '${n.ruleId} ${n.timeOfDay} ${n.productIds}',
        ];

        expect(notices(8 * 60, 9 * 60, 10 * 60), isEmpty);
        // Cả ba lần trong một giờ thì vẫn nhắc.
        expect(notices(8 * 60, 8 * 60 + 30, 9 * 60), [
          'iron_zinc_co_timing 510 ${[morning, zinc, later]}',
        ]);
      });
    });

    test('forProductIds: chỉ cờ của chất mà các sản phẩm đó góp vào, đúng phạm vi giới hạn', () {
      return withClock(Clock.fixed(_now), () async {
        final journal = memoryJournalRepository();
        Future<int> product(String name, List<IngredientDraft> ingredients) async {
          final id = await journal.addProduct(name, CountUnit.tablet, 1);
          await journal.saveProductIngredients(id, ingredients);
          await journal.addSchedule(id, 480, 1, validFrom: dayKey(_now));
          return id;
        }

        final d = await product('Vitamin D', const [
          IngredientDraft(nutrientId: 'vitD', form: 'unknown', labelAmount: 150, labelUnit: 'ug'),
        ]);
        final copper = await product('Đồng', const [
          IngredientDraft(nutrientId: 'copper', form: 'unknown', labelAmount: 1, labelUnit: 'mg'),
        ]);
        final retinol = await product('Vitamin A', const [
          IngredientDraft(nutrientId: 'vitA', form: 'retinol', labelAmount: 4000, labelUnit: 'ug'),
        ]);
        final carotene = await product('Beta-caroten', const [
          IngredientDraft(nutrientId: 'vitA', form: 'beta_carotene', labelAmount: 500, labelUnit: 'ug'),
        ]);

        final schedules = await journal.schedulesOn(dayKey(_now));
        final products = await journal.listProducts();
        final ingredients = await journal.allProductIngredients();
        Set<String> flagged(int? productId) => {
          for (final f in uc(testPack).ulFlags(
            profile: _profile,
            schedules: schedules,
            products: products,
            ingredients: ingredients,
            forProductIds: productId == null ? null : {productId},
          ))
            f.nutrientId,
        };

        final all = flagged(null);
        expect(all, containsAll(['vitD']));
        expect(all, hasLength(2), reason: 'vitamin D và vitamin A (retinol) vượt');
        expect(flagged(d), {'vitD'});
        expect(flagged(copper), isEmpty, reason: 'sản phẩm đang lưu không góp vào chất vượt');
        expect(flagged(retinol), all.difference({'vitD'}));
        expect(flagged(carotene), isEmpty, reason: 'giới hạn vitamin A chỉ tính retinol');
      });
    });
  });

  group('ReminderSync', () {
    test('khung giờ: gom theo giờ, sắp theo giờ, mỗi lịch kèm ngày hiệu lực và tên sản phẩm', () {
      return withClock(Clock.fixed(_now), () async {
        final journal = memoryJournalRepository();
        final a = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
        final b = await journal.addProduct('Magie', CountUnit.tablet, 1);
        final today = dayKey(_now);
        final sb = await journal.addSchedule(b, 1200, 1, validFrom: today);
        final sa1 = await journal.addSchedule(a, 480, 1, validFrom: today);
        final sa2 = await journal.addSchedule(a, 480, 2, validFrom: today);
        final schedules = await journal.schedulesFrom(today);
        final products = await journal.listProducts();

        final shown = ReminderSyncUseCase.slots(schedules: schedules, products: products);
        expect([for (final s in shown) s.timeOfDayMinutes], [480, 1200]);
        expect(shown[0].entries, [
          ReminderEntry(scheduleId: sa1, validFrom: today, name: 'Vitamin D'),
          ReminderEntry(scheduleId: sa2, validFrom: today, name: 'Vitamin D'),
        ]);
        expect(shown[1].entries, [ReminderEntry(scheduleId: sb, validFrom: today, name: 'Magie')]);
      });
    });

    test('kết thúc lịch, đổi giờ sau khi đã đánh dấu hôm nay: gửi kèm ngày hiệu lực cho phần native', () {
      return withClock(Clock.fixed(_now), () async {
        final journal = memoryJournalRepository();
        final p = await journal.addProduct('Magie', CountUnit.tablet, 1);
        final today = dayKey(_now);
        final tomorrow = nextDay(today);
        final stop = await journal.addSchedule(p, 1200, 1, validFrom: today);
        final move = await journal.addSchedule(p, 420, 1, validFrom: today);
        await journal.skipOccurrence(OccurrenceRef(stop, today));
        await journal.skipOccurrence(OccurrenceRef(move, today));
        await journal.endSchedule(stop, today: today);
        final change = await journal.updateSchedule(move, timeOfDay: 480, today: today);

        final slots = ReminderSyncUseCase.slots(
          schedules: await journal.schedulesFrom(today),
          products: await journal.listProducts(),
        );
        expect([for (final s in slots) s.timeOfDayMinutes], [420, 480, 1200]);
        expect(slots[0].entries.single.validTo, tomorrow, reason: '7:00 chỉ tới hết hôm nay');
        expect(
          slots[1].entries.single,
          ReminderEntry(scheduleId: change.newScheduleId, validFrom: tomorrow, name: 'Magie'),
        );
        expect(slots[2].entries.single.validTo, tomorrow, reason: 'lịch đã kết thúc: hết từ mai');
        expect(ReminderSyncUseCase.handledIds(await journal.occurrencesOn(today)), [stop, move]..sort());
      });
    });

    test('đồng bộ: chưa đồng ý thì hủy hết; chưa có quyền thì không đổi; có quyền thì đặt khung', () async {
      const slot = ScheduledReminderSlot(
        timeOfDayMinutes: 480,
        entries: [ReminderEntry(scheduleId: 1, validFrom: '2026-11-01')],
      );
      final scheduler = FakeNotificationService()..syncedSlots = const [slot];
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

  test('gộp lưu ý lịch: mỗi quy tắc một mục, giờ tăng dần không lặp (6 câu canxi–sắt, 2 câu sắt–kẽm còn 2 mục)', () {
    ScheduleNotice n(String rule, int time, String msg) => ScheduleNotice(
      ruleId: rule,
      severity: 'notice',
      timeOfDay: time,
      productIds: const [1],
      uncertain: false,
      messageVi: msg,
    );
    final notices = [
      for (final t in [1140, 420, 720, 435, 420, 1155]) n('ca_fe', t, 'Canxi có thể làm giảm hấp thu sắt.'),
      n('fe_zn', 1155, 'Sắt từ 25 mg trở lên uống cùng lúc với kẽm làm giảm hấp thu kẽm.'),
      n('fe_zn', 435, 'Sắt từ 25 mg trở lên uống cùng lúc với kẽm làm giảm hấp thu kẽm.'),
    ];
    final g = ScheduleSafetyUseCase.group(notices);
    expect([for (final x in g) x.ruleId], ['ca_fe', 'fe_zn']);
    expect(g[0].timesOfDay, [420, 435, 720, 1140, 1155]);
    expect(g[1].timesOfDay, [435, 1155]);
    expect(g[1].messageVi, startsWith('Sắt từ 25 mg'));
    expect(ScheduleSafetyUseCase.group(const []), isEmpty);
  });
}
