// Ghi lại một bữa đã ăn, lớp repository (đặc tả food-repeat-meal): tìm bữa nguồn trong 7 ngày trước ngày đang xem, ghi
// cả bữa trong một giao dịch, một phản hồi, Hoàn tác gỡ cả bữa. Ca lỗi giữa chừng chạy trên CSDL mã hóa thật (Drift).
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/food_repository.dart';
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

List<IntakeLine> _kcal(double v) => [
  IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': v}),
];

/// Một món ghi lúc [at] vào bữa [meal]; [lines] mặc định 100 kcal.
Future<int> _add(
  JournalRepository j,
  DateTime at,
  String name, {
  Meal meal = Meal.lunch,
  String? foodRef,
  String unit = 'bát',
  double qty = 1,
  double? labelBasisQty,
  String? labelBasisUnit,
  List<IntakeLine>? lines,
}) => j.addFood(
  FoodEntryInput(
    at: at,
    meal: meal,
    name: name,
    foodRef: foodRef,
    portionUnit: unit,
    portionQty: qty,
    labelBasisQty: labelBasisQty,
    labelBasisUnit: labelBasisUnit,
    addedSugarKnown: true,
    packVersion: 'cu',
    lines: lines ?? _kcal(100),
  ),
);

JournalFoodRepository _repo(JournalRepository j, {FoodLibraryRepository? library}) {
  final service = FoodLibraryService();
  if (library != null) service.attach(library);
  return JournalFoodRepository(db: MemoryJournalDbService(j), library: service, pack: testPack);
}

Future<DriftJournalRepository> _drift() async {
  final dir = Directory.systemTemp.createTempSync('ww_repeat_meal_');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  final r = await DbOpener(
    files: DbFiles(dir),
    keys: FakeSecureKeyStore(),
    executorFactory: sameIsolateExecutor,
    retryDelay: Duration.zero,
  ).createNew(const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false));
  final repo = (r as Opened).repository;
  addTearDown(repo.close);
  return repo;
}

void main() {
  group('bữa nguồn', () {
    test('ngày 9/12, bữa trưa: lấy bữa trưa ngày gần nhất trước đó (8/12), đủ món, theo giờ ghi', () async {
      final j = memoryJournalRepository();
      await _add(j, DateTime(2026, 12, 8, 12, 30), 'Cá kho tộ');
      await _add(j, DateTime(2026, 12, 8, 12), 'Cơm trắng');
      await _add(j, DateTime(2026, 12, 8, 12, 10), 'Canh chua cá');
      await _add(j, DateTime(2026, 12, 8, 7), 'Bánh mì', meal: Meal.breakfast);
      await _add(j, DateTime(2026, 12, 6, 12), 'Bún chả');
      await _add(j, DateTime(2026, 12, 9, 12), 'Phở hôm nay');

      final src = (await _repo(j).previousMeal(DateTime(2026, 12, 9), Meal.lunch).ok)!;
      expect(src.day, DateTime(2026, 12, 8));
      expect([for (final f in src.foods) f.name], ['Cơm trắng', 'Canh chua cá', 'Cá kho tộ']);
    });

    test('ngày 5/12: chỉ tìm 28/11–4/12; cách hơn 7 ngày hoặc không có thì null; món lặp giữ nguyên', () async {
      final j = memoryJournalRepository();
      await _add(j, DateTime(2026, 11, 27, 12), 'Quá 7 ngày');
      await _add(j, DateTime(2026, 12, 5, 12), 'Cùng ngày đang xem');
      await _add(j, DateTime(2026, 12, 6, 12), 'Sau ngày đang xem');
      final repo = _repo(j);
      expect(await repo.previousMeal(DateTime(2026, 12, 5), Meal.lunch).ok, isNull);

      await _add(j, DateTime(2026, 11, 28, 12), 'Cơm trắng');
      await _add(j, DateTime(2026, 11, 28, 12, 5), 'Cơm trắng');
      final src = (await repo.previousMeal(DateTime(2026, 12, 5), Meal.lunch).ok)!;
      expect(src.day, DateTime(2026, 11, 28));
      expect([for (final f in src.foods) f.name], ['Cơm trắng', 'Cơm trắng']);
      expect(await repo.previousMeal(DateTime(2026, 12, 5), Meal.dinner).ok, isNull);
    });
  });

  test('ghi lại cả bữa: món thư viện tính lại theo gói hiện tại, món nhãn và món đã lưu giữ dòng chất; một phản hồi; '
      'Hoàn tác gỡ cả bữa', () async {
    final j = memoryJournalRepository();
    await j.saveProfile(_profile);
    const labelLines = [
      IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': 120}),
      IntakeLine(
        nutrientId: 'calcium',
        source: IntakeSource.fortified,
        labelAmount: 300,
        labelUnit: 'mg',
        amounts: {'calcium': 300},
      ),
    ];
    final yesterday = DateTime(2026, 12, 8, 12);
    await _add(j, yesterday, 'Phở bò', foodRef: 'recipe:pho-bo', unit: 'Bát vừa', lines: _kcal(999));
    await _add(
      j,
      yesterday.add(const Duration(minutes: 5)),
      'Sữa đậu nành',
      unit: 'hộp',
      labelBasisQty: 1,
      labelBasisUnit: 'hộp',
      lines: labelLines,
    );
    await _add(j, yesterday.add(const Duration(minutes: 10)), 'Bánh tự làm', foodRef: 'custom:7', lines: _kcal(250));
    final repo = _repo(j, library: FakeFoodLibraryRepository(const [_pho]));
    final src = (await repo.previousMeal(DateTime(2026, 12, 9), Meal.lunch).ok)!;

    final at = DateTime(2026, 12, 9, 12);
    final fb = await repo.logMealAgain(src.foods, meal: Meal.lunch, at: at).ok;

    expect(fb.failed, isFalse);
    final summary = fb.summary as MealRepeatedSummary;
    expect((summary.count, summary.meal), (3, MealSlot.lunch));
    expect(fb.savedFoodIds, hasLength(3));
    expect(fb.savedFoodId, isNull);
    final today = await j.foodsOn('2026-12-09');
    expect([for (final f in today) f.id], fb.savedFoodIds, reason: 'theo thứ tự của bữa nguồn');
    expect(
      [for (final f in today) (f.name, f.meal, f.at, f.portionUnit, f.portionQty)],
      [
        ('Phở bò', Meal.lunch, at, 'Bát vừa', 1),
        ('Sữa đậu nành', Meal.lunch, at, 'hộp', 1),
        ('Bánh tự làm', Meal.lunch, at, 'bát', 1),
      ],
    );
    expect(today[0].lines.single.amounts['energyKcal'], 450, reason: 'món thư viện: 500 g × 90 kcal/100 g');
    expect(today[0].packVersion, testPack.version);
    expect(
      [for (final l in today[1].lines) (l.nutrientId, l.source)],
      [for (final l in labelLines) (l.nutrientId, l.source)],
    );
    // Map trong record so bằng định danh: so riêng để so nội dung.
    expect([for (final l in today[1].lines) l.amounts], [for (final l in labelLines) l.amounts]);
    expect(today[1].labelBasisQty, 1);
    expect(today[2].lines.single.amounts['energyKcal'], 250);
    expect(today[2].foodRef, 'custom:7');

    expect(await repo.deleteFoods(fb.savedFoodIds), isA<Ok<void>>());
    expect(await j.foodsOn('2026-12-09'), isEmpty);
    expect(await j.foodsOn('2026-12-08'), hasLength(3), reason: 'bữa nguồn giữ nguyên');
  });

  test('chỉ chép món ăn: bổ sung, nước, buổi tập của ngày nguồn không được chép', () async {
    final j = memoryJournalRepository();
    await j.saveProfile(_profile);
    final yesterday = DateTime(2026, 12, 8, 12);
    await _add(j, yesterday, 'Cơm trắng');
    await j.addWater(yesterday, 300);
    final pid = await j.addProduct('Magie', CountUnit.tablet, 1);
    await j.recordDose(
      DoseInput(
        at: yesterday,
        productId: pid,
        name: 'Magie',
        kind: DoseKind.extra,
        servings: 1,
        packVersion: 'cu',
        lines: const [
          IntakeLine(nutrientId: 'magnesium', source: IntakeSource.supplement, amounts: {'magnesium': 200}),
        ],
      ),
    );
    final repo = _repo(j);
    final src = (await repo.previousMeal(DateTime(2026, 12, 9), Meal.lunch).ok)!;
    expect([for (final f in src.foods) f.name], ['Cơm trắng']);
    await repo.logMealAgain(src.foods, meal: Meal.lunch, at: DateTime(2026, 12, 9, 12)).ok;

    expect([for (final f in await j.foodsOn('2026-12-09')) f.name], ['Cơm trắng']);
    expect(await j.dosesOn('2026-12-09'), isEmpty);
    expect(await j.waterOn('2026-12-09'), isEmpty);
  });

  test('lỗi ở món thứ hai: giao dịch hủy, không món nào được ghi, phản hồi "chưa lưu được"', () async {
    final j = await _drift();
    final at = DateTime(2026, 12, 9, 12);
    FoodEntry source(int id, String name, List<IntakeLine> lines) => FoodEntry(
      id: id,
      at: DateTime(2026, 12, 8, 12),
      day: '2026-12-08',
      meal: Meal.lunch,
      name: name,
      foodRef: null,
      portionUnit: 'bát',
      portionQty: 1,
      labelBasisQty: null,
      labelBasisUnit: null,
      addedSugarKnown: true,
      packVersion: 'cu',
      lines: lines,
    );
    // Dòng không có mã chất lẫn tên: CSDL từ chối (ràng buộc CHECK), như một lỗi ghi giữa chừng.
    final broken = source(2, 'Canh chua', const [IntakeLine(source: IntakeSource.food, amounts: {})]);

    final fb = await _repo(j)
        .logMealAgain(
          [source(1, 'Cơm trắng', _kcal(195)), broken, source(3, 'Cá kho', _kcal(180))],
          meal: Meal.lunch,
          at: at,
        )
        .ok;

    expect(fb.failed, isTrue);
    expect(fb.summary, isA<SaveFailedSummary>());
    expect(fb.savedFoodIds, isEmpty);
    expect(await j.foodsOn('2026-12-09'), isEmpty);
  });
}
