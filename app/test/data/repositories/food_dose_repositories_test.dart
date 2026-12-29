// Bản thật của FoodRepository và SupplementDoseRepository (PR 6.9a): ghi qua JournalDbService, phản hồi theo ngày được
// ghi, tự gắn lần uống với lịch. Luồng qua màn nằm ở test/food_library_flow_test.dart, test/label_scan_inventory_test.dart.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/food_repository.dart';
import 'package:wholewell/data/repositories/supplement_dose_repository.dart';
import 'package:wholewell/data/services/food_library_service.dart';
import 'package:wholewell/data/services/journal_db_service.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55);

const _pho = FoodDetail(
  id: 'recipe:pho-bo',
  kind: FoodKind.recipe,
  nameVi: 'Phở bò',
  nameEn: 'Pho bo',
  isEstimate: true,
  addedSugarKnown: true,
  niacinFortifiedUnseparated: false,
  folateUnseparated: false,
  defaultPortionId: 'p1',
  portions: [FoodPortion(id: 'p1', labelVi: 'Bát vừa', grams: 500)],
  nutrientsPer100g: [
    FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 90, unit: 'kcal'),
  ],
);

void main() {
  test('món: ghi lại món gần đây tính lại theo thư viện; chờ thư viện mở xong; chưa mở dữ liệu thì báo lỗi', () async {
    final journal = memoryJournalRepository();
    await journal.saveProfile(_profile);
    final library = FoodLibraryService();
    final repo = JournalFoodRepository(db: MemoryJournalDbService(journal), library: library, pack: testPack);

    final gate = Completer<void>();
    library.opening(gate.future);
    final search = repo.searchLibrary('pho').ok;
    library.attach(FakeFoodLibraryRepository(const [_pho]));
    gate.complete();
    expect(await search, hasLength(1));

    final at = DateTime(2026, 11, 30, 7, 30);
    final fb = await repo
        .recordLibraryFood(food: _pho, portionUnit: 'Bát vừa', portionQty: 1, grams: 500, meal: Meal.breakfast, at: at)
        .ok;
    expect(fb.failed, isFalse);
    final summary = fb.summary as LoggedSummary;
    expect((summary.name, summary.portion, summary.stock), ('Phở bò', '1 Bát vừa', StockNotice.none));

    final sample = (await journal.foodById(fb.savedFoodId!))!;
    final again = await repo.logRecentFood(sample, meal: Meal.lunch, at: DateTime(2026, 11, 30, 12)).ok;
    final logged = (await journal.foodById(again.savedFoodId!))!;
    expect((logged.meal, logged.lines.first.amounts['energyKcal']), (Meal.lunch, 450));

    final closed = JournalFoodRepository(db: MemoryJournalDbService(), library: library, pack: testPack);
    expect((await closed.logRecentFood(sample, meal: Meal.lunch, at: at).ok).failed, isTrue);
    expect(await closed.recentFoods().ok, isEmpty);
  });

  test('lần uống: tự gắn với lần theo lịch chưa đánh dấu gần giờ đó; báo mới vượt giới hạn', () async {
    final journal = memoryJournalRepository();
    await journal.saveProfile(_profile);
    final pid = await journal.addProduct('Magie', CountUnit.tablet, 1);
    await journal.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
    final repo = JournalSupplementDoseRepository(db: MemoryJournalDbService(journal), pack: testPack);

    final out = await repo
        .recordDose(
          productId: pid,
          name: 'Magie',
          servings: 1,
          at: DateTime(2026, 11, 30, 8, 40),
          lines: const [
            IntakeLine(nutrientId: 'magnesium', source: IntakeSource.supplement, amounts: {'magnesium': 500}),
          ],
          summaryLabel: 'Magie',
        )
        .ok;
    final fb = (out as DoseLogged).feedback;
    expect(fb.newUlFlags.map((f) => f.nutrientId), contains('magnesium'));
    final occ = await journal.occurrencesOn('2026-11-30');
    expect((occ.single.status, occ.single.doseEntryId), (OccurrenceStatus.taken, fb.savedDoseId));

    final closed = JournalSupplementDoseRepository(db: MemoryJournalDbService(), pack: testPack);
    final failed = await closed
        .recordDose(servings: 1, at: DateTime(2026, 11, 30), lines: const [], summaryLabel: 'x')
        .ok;
    expect((failed as DoseLogged).feedback.failed, isTrue);
  });

  test('lần uống: "vẫn vượt" chỉ gồm chất mà lần này có góp theo phạm vi giới hạn, kèm lượng cả ngày', () async {
    final journal = memoryJournalRepository();
    await journal.saveProfile(_profile);
    final repo = JournalSupplementDoseRepository(db: MemoryJournalDbService(journal), pack: testPack);
    Future<FoodLogFeedback> take(String nutrientId, double amount, int hour) async {
      final out = await repo
          .recordDose(
            servings: 1,
            at: DateTime(2026, 11, 30, hour),
            lines: [
              IntakeLine(nutrientId: nutrientId, source: IntakeSource.supplement, amounts: {nutrientId: amount}),
            ],
            summaryLabel: nutrientId,
          )
          .ok;
      return (out as DoseLogged).feedback;
    }

    expect({for (final f in (await take('magnesium', 500, 7)).newUlFlags) f.nutrientId}, {'magnesium'});
    final other = await take('vitC', 100, 8);
    expect(other.newUlFlags, isEmpty);
    expect(other.stillOverUl, isEmpty, reason: 'vitamin C không góp vào giới hạn magie');
    final again = await take('magnesium', 100, 9);
    expect([for (final s in again.stillOverUl) (s.nutrientId, s.amount)], [('magnesium', 600.0)]);
  });

  test('lần uống: sản phẩm chưa có hộp nào thì báo "Chưa có hộp", hộp dùng hết mới báo "Kho đã hết"', () async {
    final journal = memoryJournalRepository();
    await journal.saveProfile(_profile);
    final repo = JournalSupplementDoseRepository(db: MemoryJournalDbService(journal), pack: testPack);
    final at = DateTime(2026, 11, 30, 9);
    Future<int> product(String name, {double? box}) async {
      final pid = await journal.addProduct(name, CountUnit.tablet, 1);
      if (box != null) await journal.addBox(pid, box);
      return pid;
    }

    Future<(StockNotice, bool, int?)> take(int pid) async {
      final out = await repo.recordDose(productId: pid, servings: 1, at: at, lines: const [], summaryLabel: 'x').ok;
      final fb = (out as DoseLogged).feedback;
      return ((fb.summary as LoggedSummary).stock, fb.shortfallNoBoxes, fb.shortfallProductId);
    }

    final none = await product('Chưa có hộp');
    final one = await product('Một viên', box: 1);
    expect(await take(none), (StockNotice.noBoxes, true, none));
    expect(await take(one), (StockNotice.none, false, null));
    expect(await take(one), (StockNotice.empty, false, one));

    // Cả nhóm: chỉ nói "Chưa có hộp" khi mọi sản phẩm thiếu kho đều chưa có hộp.
    Future<StockNotice> takeGroup(List<int> pids) async {
      final items = <({Schedule schedule, String day})>[];
      for (final pid in pids) {
        final id = await journal.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
        final all = await journal.schedulesOn('2026-11-30');
        items.add((schedule: all.firstWhere((s) => s.id == id), day: '2026-11-30'));
      }
      final out = await repo.recordScheduledDoses(items: items, at: at).ok;
      return ((out! as DoseLogged).feedback.summary as ScheduledGroupSummary).stock;
    }

    final full = await product('Còn nhiều', box: 30);
    expect(await takeGroup([none, full]), StockNotice.noBoxes);
    expect(await takeGroup([none, one]), StockNotice.empty);
  });

  test('Result lỗi không bị nuốt trong phần mở rộng ok', () {
    expect(Future.value(const Result<int>.error(StorageException('x'))).ok, throwsStateError);
  });
}
