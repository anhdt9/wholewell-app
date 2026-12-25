// Đổi lần ghi thành IntakeItem (thuần Dart, không cần SQLite).
import 'dart:io';

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

final _pack = ReferencePack.fromJsonString(File('../health_engine/assets/reference_pack.json').readAsStringSync());

const _adult = Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55);

FoodEntry _food(int id, Meal meal, List<IntakeLine> lines, {bool addedSugarKnown = true, String? foodRef}) => FoodEntry(
  id: id,
  at: DateTime(2026, 11, 24, 12),
  day: '2026-11-24',
  meal: meal,
  name: 'Món $id',
  foodRef: foodRef,
  portionUnit: 'bát',
  portionQty: 1,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: addedSugarKnown,
  packVersion: 'p',
  lines: lines,
);

void main() {
  test('gộp dòng theo nguồn: món tăng cường giữ chung entryId và đúng bữa', () {
    final f = _food(1, Meal.lunch, const [
      IntakeLine(nutrientId: 'folate', source: IntakeSource.food, amounts: {'folate': 100}),
      IntakeLine(nutrientId: 'folicAcid', source: IntakeSource.fortified, amounts: {'folate': 680, 'folicAcid': 400}),
    ], addedSugarKnown: false);
    final items = intakeItemsOfFood(f);
    expect(items.map((i) => (i.source, i.meal, i.entryId)), [
      (IntakeSource.food, MealSlot.lunch, 'food:1'),
      (IntakeSource.fortified, MealSlot.lunch, 'food:1'),
    ]);
    expect(items[0].nutrients, {'folate': 100.0});
    expect(items[1].nutrients, {'folate': 680.0, 'folicAcid': 400.0});
    expect(sugarCheck(_pack, items).unknownSugarFoods, ['Món 1']);
  });

  test('món không có dòng chất nhưng chưa rõ đường bổ sung vẫn được đếm', () {
    final f = _food(9, Meal.breakfast, const [], addedSugarKnown: false);
    final items = intakeItemsOfFood(f);
    expect(items.length, 1);
    expect(sugarCheck(_pack, items).unknownSugarFoods, ['Món 9']);
  });

  test('chỉ món thư viện tra lại được theo mã; món nhãn, món đã lưu, món nhà nấu thì không', () {
    bool fromLibrary(String? ref) => _food(1, Meal.lunch, const [], foodRef: ref).fromLibrary;
    expect(['usda:1', 'recipe:pho-bo'].map(fromLibrary), [true, true]);
    expect([null, 'custom:3', 'home:1'].map(fromLibrary), [false, false, false]);
  });

  group('món nhập theo nhãn thiếu số (đặc tả audit-ux-2026-12-04, mục 3)', () {
    IntakeLine l(String key, double v, {IntakeSource source = IntakeSource.food}) =>
        IntakeLine(nutrientId: key, source: source, amounts: {key: v});

    test('đủ năng lượng, đạm, béo, carb (kể cả số 0) thì coi là đủ', () {
      for (final ref in [null, 'custom:3']) {
        final f = _food(1, Meal.lunch, [
          l('energyKcal', 100),
          l('protein', 5),
          l('fat', 2),
          l('carbohydrate', 0),
        ], foodRef: ref);
        expect((f.energyKnown, f.macrosKnown), (true, true), reason: '$ref');
        expect(intakeItemsOfFood(f).every((i) => i.energyKnown && i.macrosKnown), isTrue);
      }
    });

    test('thiếu béo, carb: có năng lượng nhưng chưa đủ đạm, béo, carb; mọi nguồn của món cùng cờ', () {
      final f = _food(2, Meal.lunch, [
        l('energyKcal', 120),
        l('protein', 6),
        l('vitD', 2, source: IntakeSource.fortified),
      ]);
      final items = intakeItemsOfFood(f);
      expect(items, hasLength(2));
      expect(items.map((i) => (i.energyKnown, i.macrosKnown)).toSet(), {(true, false)});
    });

    test('món chỉ có canxi: thiếu cả năng lượng và đạm, béo, carb', () {
      final f = _food(3, Meal.snack, [l('calcium', 300)], foodRef: 'custom:7');
      expect(intakeItemsOfFood(f).map((i) => (i.energyKnown, i.macrosKnown)), [(false, false)]);
    });

    test('món thư viện có năng lượng: thiếu dòng đạm, béo, bột đường nghĩa là 0 g, vẫn là đủ', () {
      for (final ref in ['usda:1', 'recipe:pho-bo', 'home:1']) {
        final f = _food(4, Meal.lunch, [l('energyKcal', 90), l('protein', 20)], foodRef: ref);
        expect(intakeItemsOfFood(f).map((i) => (i.energyKnown, i.macrosKnown)), [(true, true)], reason: ref);
      }
    });

    test('món thư viện nguồn không có số năng lượng: "chưa rõ", khác 0 kcal nguồn ghi rõ (rà soát 08/12/2026, mục 2); '
        'dòng đạm, bột đường vắng thì không biết là 0 g hay nguồn thiếu số nên cũng chưa rõ (D10)', () {
      final oil = _food(4, Meal.lunch, [l('fat', 9.37)], foodRef: 'usda:748608');
      expect(intakeItemsOfFood(oil).map((i) => (i.energyKnown, i.macrosKnown)), [(false, false)]);
      expect(oil.energyKcal, isNull);
      final full = _food(4, Meal.lunch, [
        l('protein', 0),
        l('fat', 9.37),
        l('carbohydrate', 0),
      ], foodRef: 'usda:748608');
      expect(intakeItemsOfFood(full).map((i) => (i.energyKnown, i.macrosKnown)), [(false, true)]);
      final water = _food(4, Meal.lunch, [l('energyKcal', 0), l('sodium', 5)], foodRef: 'usda:2710707');
      expect(intakeItemsOfFood(water).map((i) => (i.energyKnown, i.macrosKnown)), [(true, true)]);
      expect(water.energyKcal, 0);
    });

    test('món nhà nấu có nguyên liệu thiếu số: tổng chỉ là phần đã biết, không phải đủ (D10)', () {
      IntakeLine part(String key, double v) =>
          IntakeLine(nutrientId: key, source: IntakeSource.food, uncertain: true, amounts: {key: v});
      (bool, bool) flags(List<IntakeLine> lines) {
        final f = _food(6, Meal.lunch, lines, foodRef: 'home:1');
        final items = intakeItemsOfFood(f);
        expect(items.map((i) => (i.energyKnown, i.macrosKnown)).toSet(), {(f.energyKnown, f.macrosKnown)});
        return (f.energyKnown, f.macrosKnown);
      }

      final macros = [l('protein', 2.7), l('fat', 0.3), l('carbohydrate', 28)];
      expect(flags([part('energyKcal', 129), ...macros]), (false, true));
      expect(flags([l('energyKcal', 129), l('protein', 2.7), part('fat', 0.3), l('carbohydrate', 28)]), (true, false));
      // Một dòng chưa đủ là cả số chưa đủ (năng lượng gồm hai nguồn).
      final fortified = l('energyKcal', 20, source: IntakeSource.fortified);
      expect(flags([part('energyKcal', 129), fortified, ...macros]), (false, true));
      expect(_food(6, Meal.lunch, [part('energyKcal', 129), fortified]).energyKcal, 149);
      // Chất khác chưa rõ dạng (đổi theo cách thận trọng) không làm năng lượng, đạm, béo, bột đường thành chưa rõ.
      expect(flags([l('energyKcal', 129), ...macros, part('vitE', 3)]), (true, true));
    });

    test('nhân khẩu phần giữ dấu "chỉ là phần đã biết"', () {
      const line = IntakeLine(
        nutrientId: 'energyKcal',
        source: IntakeSource.food,
        uncertain: true,
        amounts: {'energyKcal': 129},
      );
      final f = _food(7, Meal.lunch, [line.scaled(2)], foodRef: 'home:1');
      expect((f.energyKcal, f.energyKnown), (258, false));
    });

    test('món nhãn không có dòng nào vẫn được đếm là thiếu', () {
      final items = intakeItemsOfFood(_food(5, Meal.lunch, const [], addedSugarKnown: false));
      expect(items.map((i) => (i.energyKnown, i.macrosKnown, i.addedSugarKnown)), [(false, false, false)]);
    });

    test('lần uống bổ sung luôn đủ', () {
      final d = DoseEntry(
        id: 1,
        at: DateTime(2026, 11, 24, 8),
        day: '2026-11-24',
        productId: null,
        name: 'Kẽm',
        kind: DoseKind.oneOff,
        servings: 1,
        packVersion: 'p',
        lines: [l('zinc', 15, source: IntakeSource.supplement)],
        deductions: const [],
      );
      expect(intakeItemsOfDose(d).map((i) => (i.energyKnown, i.macrosKnown)), [(true, true)]);
    });
  });

  test('mealSlotOf chuyển đúng bữa ăn', () {
    expect(mealSlotOf(_food(7, Meal.snack, const [])), MealSlot.snack);
    expect(mealSlotOf(_food(8, Meal.dinner, const [])), MealSlot.dinner);
  });

  test('magie từ thức ăn không tính vào giới hạn (phạm vi theo nguồn)', () {
    final items = intakeItemsFor([
      _food(1, Meal.lunch, const [
        IntakeLine(nutrientId: 'magnesium', source: IntakeSource.food, amounts: {'magnesium': 900}),
      ]),
    ], const []);
    expect(checkUlDay(_pack, _adult, items).map((f) => f.nutrientId), isNot(contains('magnesium')));
  });

  test('engine hỗ trợ ulAmounts: gộp chung nguồn cả dòng thường và dòng có ulAmounts', () async {
    expect(engineSupportsUlAmounts, isTrue);
    final repo = memoryJournalRepository();
    await repo.recordDose(
      DoseInput(
        at: DateTime(2026, 11, 24),
        name: 'Hỗn hợp E',
        kind: DoseKind.oneOff,
        servings: 1,
        packVersion: 'p',
        lines: const [
          IntakeLine(
            nutrientId: 'vitE',
            source: IntakeSource.supplement,
            form: NutrientForm.natural2r,
            amounts: {'vitE': 100},
          ),
          IntakeLine(
            nutrientId: 'vitE',
            source: IntakeSource.supplement,
            form: NutrientForm.synthetic2r,
            amounts: {'vitE': 450},
            ulAmounts: {'vitE': 909.0909},
          ),
        ],
      ),
    );
    final doses = await repo.dosesOn('2026-11-24');
    final items = intakeItemsFor(const [], doses);
    expect(items.single.nutrients['vitE'], closeTo(550, 1e-9));
    expect(items.single.ulNutrients?['vitE'], closeTo(1009.0909, 1e-4));
    final flags = checkUlDay(_pack, _adult, items);
    expect(flags.single.nutrientId, 'vitE');
    expect(flags.single.amount, closeTo(1009.0909, 1e-4));
  });

  test('workoutsOn truyền đủ WorkoutEntry.day', () async {
    final repo = memoryJournalRepository();
    await repo.addWorkout(DateTime(2026, 11, 24, 18), const WorkoutEntry(activityCode: '02054', minutes: 40));
    final ws = await repo.workoutsOn('2026-11-24');
    expect(ws.single.workout.day, '2026-11-24');
  });

  test('ngày theo giờ địa phương; ngày kế tiếp qua tháng, năm', () {
    expect(dayKey(DateTime(2026, 1, 5, 23, 59)), '2026-01-05');
    expect(monthKey(DateTime(2026, 1, 5)), '2026-01');
    expect(nextDay('2026-11-30'), '2026-12-01');
    expect(nextDay('2026-12-31'), '2027-01-01');
  });

  test('khóa giả: tạo một lần, đọc bốn trạng thái', () async {
    final k = FakeSecureKeyStore();
    expect(await k.readDbKey(), isA<KeyAbsent>());
    final key = await k.createDbKey();
    expect(key.length, dbKeyLength);
    expect(await k.readDbKey(), isA<KeyPresent>());
    k.unavailableReads = 1;
    expect(await k.readDbKey(), isA<KeyUnavailable>());
    expect(await k.readDbKey(), isA<KeyPresent>());
    k.lost = true;
    expect(await k.readDbKey(), isA<KeyLost>());
  });
}
