// Các repository có cache (PR 5a-3b): đọc đúng dữ liệu, làm mới khi bảng mà chúng đọc bị đổi.
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/domain/water_quick_add.dart';

final _now = DateTime(2026, 11, 24, 9);

(DriftJournalRepository, MemoryJournalDbService) _db() {
  final journal = memoryJournalRepository();
  final db = MemoryJournalDbService(journal);
  addTearDown(db.dispose);
  return (journal, db);
}

void main() {
  test('JournalDay: dữ liệu của ngày và 7 ngày; ghi món, nước làm mới; ghi cài đặt thì không', () {
    return withClock(Clock.fixed(_now), () async {
      final (journal, db) = _db();
      final repo = CachedJournalDayRepository(db);
      addTearDown(repo.dispose);
      var notified = 0;
      var waterNotified = 0;
      final h = repo.watchDay(_now, () => notified++);
      final w = repo.watchWater(_now, () => waterNotified++);
      await pumpEventQueue();
      expect(w.value, isEmpty);

      await journal.addWater(_now, 250);
      await journal.addFood(
        FoodEntryInput(
          at: _now.subtract(const Duration(days: 2)),
          meal: Meal.lunch,
          name: 'Cơm',
          portionUnit: 'bát',
          portionQty: 1,
          addedSugarKnown: true,
          packVersion: 'p',
          lines: const [
            IntakeLine(nutrientId: 'iron', source: IntakeSource.food, amounts: {'iron': 1}),
          ],
        ),
      );
      await pumpEventQueue();
      expect(w.value.single.ml, 250);
      expect(h.value.foods, isEmpty, reason: 'món ở ngày khác');

      // Ghi nước chỉ làm mới cache nước (PR 7): báo cáo ngày không phải tính lại.
      final dayBefore = notified;
      final waterBefore = waterNotified;
      await journal.addWater(_now, 100);
      await pumpEventQueue();
      expect((notified, waterNotified > waterBefore), (dayBefore, true));
      expect(w.value.map((x) => x.ml), containsAll([250.0, 100.0]));
      expect(h.value.window7Days.where((d) => d.items.isNotEmpty), hasLength(1));
      final before = notified;
      await journal.saveHideCalories(true);
      await pumpEventQueue();
      expect(notified, before);
      expect((await repo.readDay(_now.subtract(const Duration(days: 2)))).foods, hasLength(1));
    });
  });

  for (final drift in [false, true]) {
    test('JournalDay: ghi nước nhanh gộp lần chạm trong 5 phút, quá thì lần mới, sang ngày mới thì lần mới '
        '(${drift ? 'CSDL thật' : 'bộ nhớ'})', () {
      return withClock(Clock.fixed(_now), () async {
        final JournalDbService db;
        if (drift) {
          final dir = Directory.systemTemp.createTempSync('ww_water_quick_');
          addTearDown(() {
            if (dir.existsSync()) dir.deleteSync(recursive: true);
          });
          final opened = DriftJournalDbService(
            DbOpener(files: DbFiles(dir), keys: FakeSecureKeyStore(), executorFactory: sameIsolateExecutor),
          );
          await opened.createNew(const ConsentInput(contentVersion: 'test-1', ageYears: 30, caution: false));
          addTearDown(() => opened.journal?.close());
          db = opened;
        } else {
          db = _db().$2;
        }
        final repo = CachedJournalDayRepository(db);
        addTearDown(repo.dispose);
        final journal = db.journal!;
        Future<WaterQuickAdd> tap(DateTime at, [double ml = waterQuickMl]) async =>
            ((await repo.quickAddWater(ml, at)) as Ok<WaterQuickAdd>).value;

        await journal.addWater(DateTime(2026, 11, 24, 7), 200);
        final first = await tap(DateTime(2026, 11, 24, 9));
        expect(first, isA<WaterAdded>());
        expect((first.ml, first.dayTotalMl), (50.0, 250.0));

        final second = await tap(DateTime(2026, 11, 24, 9, 2));
        final third = await tap(DateTime(2026, 11, 24, 9, 6, 30));
        expect(second, isA<WaterMerged>());
        expect(third, isA<WaterMerged>());
        expect((third.id, third.dayTotalMl), (first.id, 350.0));
        final merged = third as WaterMerged;
        expect((merged.previousMl, merged.previousAt), (100.0, DateTime(2026, 11, 24, 9, 2)));
        var day = await journal.waterOn('2026-11-24');
        expect(
          [for (final w in day) (w.ml, w.at)],
          [(200.0, DateTime(2026, 11, 24, 7)), (150.0, DateTime(2026, 11, 24, 9, 6, 30))],
          reason: 'ba lần chạm thành một lần ghi, giờ là lần chạm cuối',
        );

        final later = await tap(DateTime(2026, 11, 24, 9, 12), 250);
        expect(later, isA<WaterAdded>(), reason: 'quá 5 phút thì ghi lần mới');
        expect(later.dayTotalMl, 600);

        final nextDay = await tap(DateTime(2026, 11, 25, 0, 1));
        expect(nextDay, isA<WaterAdded>(), reason: 'ngày mới luôn là lần mới');
        expect(nextDay.dayTotalMl, 50);
        day = await journal.waterOn('2026-11-24');
        expect(day.fold<double>(0, (s, w) => s + w.ml), 600);
      });
    });
  }

  test('Schedule: lịch và lần đã đánh dấu của ngày', () {
    return withClock(Clock.fixed(_now), () async {
      final (journal, db) = _db();
      final repo = CachedScheduleRepository(db);
      addTearDown(repo.dispose);
      final today = dayKey(_now);
      final h = repo.watchDay(today, () {});
      final pid = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
      final sid = await journal.addSchedule(pid, 480, 1, validFrom: today);
      await journal.skipOccurrence(OccurrenceRef(sid, today));
      await pumpEventQueue();
      expect(h.value.schedules.single.id, sid);
      expect(h.value.occurrences.single.status, OccurrenceStatus.skipped);
    });
  });

  test('Schedule: lưu một nhóm thay đổi trong một giao dịch; đếm thay đổi chỉ có hiệu lực từ ngày mai', () {
    return withClock(Clock.fixed(_now), () async {
      final (journal, db) = _db();
      final repo = CachedScheduleRepository(db);
      addTearDown(repo.dispose);
      final today = dayKey(_now);
      final pid = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
      final taken = await journal.addSchedule(pid, 480, 1, validFrom: '2026-11-01');
      final fresh = await journal.addSchedule(pid, 1200, 1, validFrom: '2026-11-01');
      await journal.skipOccurrence(OccurrenceRef(taken, today));
      final all = await journal.schedulesFrom(today);
      Schedule of(int id) => all.singleWhere((s) => s.id == id);

      final result = await repo.applyEdits([
        ReviseSchedule(of(taken), timeOfDay: 540, servings: 1),
        StopSchedule(of(fresh)),
        StartSchedule(productId: pid, timeOfDay: 720, servings: 2, validFrom: today),
      ], today: today);

      expect((result as Ok<int>).value, 1, reason: 'chỉ lịch đã đánh dấu hôm nay áp dụng từ ngày mai');
      expect([for (final s in await journal.schedulesOn(today)) s.timeOfDay], [480, 720]);
      expect([for (final s in await journal.schedulesOn(nextDay(today))) s.timeOfDay], [540, 720]);
    });
  });

  test('Schedule: CSDL thật, lỗi giữa chừng thì không thay đổi nào được ghi', () {
    return withClock(Clock.fixed(_now), () async {
      final dir = Directory.systemTemp.createTempSync('ww_timetable_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final db = DriftJournalDbService(
        DbOpener(files: DbFiles(dir), keys: FakeSecureKeyStore(), executorFactory: sameIsolateExecutor),
      );
      await db.createNew(const ConsentInput(contentVersion: 'test-1', ageYears: 30, caution: false));
      addTearDown(() => db.journal?.close());
      final repo = CachedScheduleRepository(db);
      addTearDown(repo.dispose);
      final journal = db.journal!;
      final today = dayKey(_now);
      final pid = await journal.addProduct('Vitamin D', CountUnit.tablet, 1);
      await journal.addSchedule(pid, 480, 1, validFrom: '2026-11-01');
      final old = (await journal.schedulesFrom(today)).single;

      final result = await repo.applyEdits([
        StopSchedule(old),
        StartSchedule(productId: pid, timeOfDay: 720, servings: 1, validFrom: today),
        // Lượng 0 bị CSDL từ chối: cả nhóm không được ghi.
        StartSchedule(productId: pid, timeOfDay: 900, servings: 0, validFrom: today),
      ], today: today);

      expect(result, isA<Err<int>>());
      final left = (await journal.schedulesFrom(today)).single;
      expect((left.id, left.validTo), (old.id, null));
    });
  });

  test('Supplement: sản phẩm, thành phần; ghi lần uống làm mới (mức dùng 14 ngày)', () {
    return withClock(Clock.fixed(_now), () async {
      final (journal, db) = _db();
      final repo = CachedSupplementRepository(db);
      addTearDown(repo.dispose);
      var notified = 0;
      final h = repo.watchCatalog(() => notified++);
      final pid = await journal.addProduct('Magie', CountUnit.tablet, 1);
      await journal.saveProductIngredients(pid, const [
        IngredientDraft(nutrientId: 'magnesium', amountPerServing: 100),
      ]);
      await pumpEventQueue();
      expect(h.value.products.single.product.name, 'Magie');
      expect(h.value.ingredients[pid], hasLength(1));
      final before = notified;
      await journal.recordDose(
        DoseInput(at: _now, productId: pid, kind: DoseKind.extra, servings: 1, packVersion: 'p', lines: const []),
      );
      await pumpEventQueue();
      expect(notified, greaterThan(before));
    });
  });

  test('Settings: hồ sơ, cờ ẩn calo, trạng thái giao diện', () {
    return withClock(Clock.fixed(_now), () async {
      final (journal, db) = _db();
      final repo = CachedSettingsRepository(db);
      addTearDown(repo.dispose);
      final h = repo.watch(() {});
      await journal.saveProfile(
        const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
      );
      await journal.saveHideCalories(true);
      await journal.setUiState(UiStateKeys.hiddenTipDay, dayKey(_now));
      await pumpEventQueue();
      expect(h.value.profile?.heightCm, 170);
      expect(h.value.hideCalories, isTrue);
      expect(h.value.uiState[UiStateKeys.hiddenTipDay], dayKey(_now));
    });
  });

  test('Settings: mời bật nhắc giờ một lần, còn nhớ sau khi đọc lại; đã bật thì không mời', () async {
    final (journal, db) = _db();
    final repo = CachedSettingsRepository(db);
    addTearDown(repo.dispose);
    expect((await repo.read()).inviteReminders, isTrue);
    expect(await repo.markRemindersInvited(), isA<Ok<void>>());
    expect((await repo.read()).inviteReminders, isFalse);

    final again = CachedSettingsRepository(db);
    addTearDown(again.dispose);
    expect((await again.read()).inviteReminders, isFalse);

    await journal.deleteUiState(UiStateKeys.remindersInvited);
    await repo.grantNotificationConsent('v');
    expect((await repo.read()).inviteReminders, isFalse);
  });

  test('Settings: tắt thẻ lần uống sắp tới và ẩn thẻ của một lần; bật lại hay bỏ ẩn thì xóa khóa', () async {
    final (_, db) = _db();
    final repo = CachedSettingsRepository(db);
    addTearDown(repo.dispose);
    final h = repo.watch(() {});
    expect(await repo.setShowUpcomingDose(false), isA<Ok<void>>());
    expect(await repo.setHiddenDoseSlot('2026-11-29|1155'), isA<Ok<void>>());
    await pumpEventQueue();
    expect(h.value.uiState[UiStateKeys.upcomingDoseCard], '0');
    expect(h.value.uiState[UiStateKeys.hiddenDoseSlot], '2026-11-29|1155');

    await repo.setShowUpcomingDose(true);
    await repo.setHiddenDoseSlot(null);
    await pumpEventQueue();
    expect(h.value.uiState.keys, isNot(contains(UiStateKeys.upcomingDoseCard)));
    expect(h.value.uiState.keys, isNot(contains(UiStateKeys.hiddenDoseSlot)));
  });

  test('Settings: tắt thẻ Nước uống, Năng lượng ghi khóa "0"; bật lại thì xóa khóa (today-compact, phần 4)', () async {
    final (_, db) = _db();
    final repo = CachedSettingsRepository(db);
    addTearDown(repo.dispose);
    final h = repo.watch(() {});
    expect(await repo.setShowWaterCard(false), isA<Ok<void>>());
    expect(await repo.setShowEnergyCard(false), isA<Ok<void>>());
    await pumpEventQueue();
    expect(h.value.uiState[UiStateKeys.todayWaterCard], '0');
    expect(h.value.uiState[UiStateKeys.todayEnergyCard], '0');

    await repo.setShowWaterCard(true);
    await repo.setShowEnergyCard(true);
    await pumpEventQueue();
    expect(h.value.uiState.keys, isNot(contains(UiStateKeys.todayWaterCard)));
    expect(h.value.uiState.keys, isNot(contains(UiStateKeys.todayEnergyCard)));
  });

  test('Settings: ghi ẩn calo, thẻ Bạn có biết trả Result; cache tự làm mới; chưa mở dữ liệu thì lỗi', () async {
    final (_, db) = _db();
    final repo = CachedSettingsRepository(db);
    addTearDown(repo.dispose);
    final h = repo.watch(() {});
    expect(await repo.setHideCalories(true), isA<Ok<void>>());
    expect(await repo.setShowTipCard(false), isA<Ok<void>>());
    await pumpEventQueue();
    expect(h.value.hideCalories, isTrue);
    expect(h.value.dayTimes.showTipCard, isFalse);

    final closed = MemoryJournalDbService();
    addTearDown(closed.dispose);
    final err = await CachedSettingsRepository(closed).setHideCalories(true);
    expect((err as Err<void>).error, isA<StorageException>());
  });
}
