// Sinh nhật ký giả lập rất lớn rồi xuất tệp `.wwbackup` để khôi phục vào bản dev trên máy thật và đo hiệu năng.
//
// Chỉ chạy khi có biến môi trường WW_SEED_OUT (đường dẫn tệp ra); CI bỏ qua. Dữ liệu hoàn toàn giả lập.
//   WW_SEED_OUT=<tệp.wwbackup> [WW_SEED_DAYS=730] flutter test test/seed/seed_big_journal_test.dart
// Mã khôi phục in ra cuối test (24 ký tự, chỉ dùng cho tệp thử này).
@Timeout(Duration(minutes: 30))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/dose_lines.dart';

const _queries = [
  'pho', 'com', 'bun', 'banh mi', 'trung', 'ca kho', 'thit', 'rau', 'sua', 'chuoi', 'tao', 'ga', 'dau phu', //
  'chao', 'mien', 'xoi', 'banh cuon', 'nem', 'canh', 'dua', 'cam', 'xoai', 'oatmeal', 'yogurt', 'bread', 'rice',
];

// Thành phần bổ sung giả lập: (chất, nhãn, đơn vị nhãn).
const _ingredientPool = <(String, double, LabelUnit)>[
  ('vitC', 500, LabelUnit.mg),
  ('vitD', 25, LabelUnit.ug),
  ('vitB12', 500, LabelUnit.ug),
  ('vitB6', 10, LabelUnit.mg),
  ('thiamin', 5, LabelUnit.mg),
  ('riboflavin', 5, LabelUnit.mg),
  ('biotin', 300, LabelUnit.ug),
  ('zinc', 15, LabelUnit.mg),
  ('magnesium', 200, LabelUnit.mg),
  ('calcium', 300, LabelUnit.mg),
  ('iron', 18, LabelUnit.mg),
  ('selenium', 55, LabelUnit.ug),
  ('iodine', 150, LabelUnit.ug),
  ('copper', 900, LabelUnit.ug),
  ('vitK', 90, LabelUnit.ug),
  ('chromium', 35, LabelUnit.ug),
];

void main() {
  final out = Platform.environment['WW_SEED_OUT'];
  final days = int.tryParse(Platform.environment['WW_SEED_DAYS'] ?? '') ?? 730;

  test('sinh nhật ký lớn và xuất .wwbackup', skip: out == null ? 'đặt WW_SEED_OUT để chạy' : false, () async {
    final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
    final manifest = jsonDecode(File('assets/food_library_manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final lib = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: 'assets/food_library.db',
      expectedSha256: manifest['sha256'] as String,
    );
    final rng = Random(42);

    // Món thư viện thật, khẩu phần mặc định.
    final foods = <(FoodDetail, FoodPortion?, List<IntakeLine>)>[];
    for (final q in _queries) {
      for (final s in await lib.search(q, limit: 6)) {
        final d = await lib.getById(s.id);
        if (d == null) continue;
        final portion = d.portions.where((p) => p.id == d.defaultPortionId).firstOrNull ?? d.portions.firstOrNull;
        foods.add((d, portion, lib.computeLines(d, portion?.grams ?? 100, pack: pack)));
      }
    }
    expect(foods.length, greaterThan(50));

    final dir = Directory.systemTemp.createTempSync('ww_seed_');
    final opener = DbOpener(
      files: DbFiles(dir),
      keys: FakeSecureKeyStore(),
      executorFactory: sameIsolateExecutor,
      retryDelay: Duration.zero,
    );
    final j = ((await opener.createNew(
      const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 34, caution: false),
    )) as Opened).repository;
    await j.saveProfile(
      const Profile(ageYears: 34, sex: Sex.male, heightCm: 167, weightKg: 65, activityLevel: ActivityLevel.active),
    );
    await j.saveHideCalories(false);
    await j.saveOnboardingStep(OnboardingStep.done);

    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDay = today.subtract(Duration(days: days));
    final sw = Stopwatch()..start();

    // Bổ sung: 40 sản phẩm, mỗi cái 3–8 thành phần, 2 hộp; 12 lịch uống từ ngày đầu.
    final products = <int, List<ProductIngredient>>{};
    final productNames = <int, String>{};
    for (var p = 0; p < 40; p++) {
      final id = await j.addProduct('Sản phẩm thử ${p + 1}', CountUnit.values[p % 4], 1);
      productNames[id] = 'Sản phẩm thử ${p + 1}';
      final picks = ([..._ingredientPool]..shuffle(rng)).take(3 + rng.nextInt(6));
      await j.saveProductIngredients(id, [
        for (final (n, amt, u) in picks)
          IngredientDraft(nutrientId: n, labelAmount: amt, labelUnit: u.name, confirmed: true),
      ]);
      await j.addBox(id, 60 + rng.nextInt(240).toDouble(), expiryMonth: '2028-0${1 + p % 9}');
      await j.addBox(id, 120, expiryMonth: '2029-0${1 + p % 9}');
      products[id] = (await j.productDetail(id)).ingredients;
    }
    final schedules = <(int, int, int)>[]; // (lịch, sản phẩm, phút trong ngày)
    final pids = products.keys.toList();
    for (var s = 0; s < 12; s++) {
      final pid = pids[s];
      final mins = [7 * 60, 12 * 60, 19 * 60, 21 * 60][s % 4] + (s ~/ 4) * 15;
      schedules.add((await j.addSchedule(pid, mins, 1, validFrom: dayKey(firstDay)), pid, mins));
    }

    // Món tự nhập: 60.
    for (var c = 0; c < 60; c++) {
      await j.saveCustomFood(
        CustomFoodInput(
          name: 'Món tự nhập ${c + 1}',
          portionUnit: 'gói',
          labelBasisQty: 100,
          labelBasisUnit: 'g',
          lines: [
            CustomFoodLine(nutrientId: 'protein', labelAmount: 5 + c % 20, labelUnit: 'g', source: IntakeSource.food),
            CustomFoodLine(nutrientId: 'calcium', labelAmount: 50.0 + c, labelUnit: 'mg', source: IntakeSource.food),
            CustomFoodLine(nutrientId: 'vitC', labelAmount: 10.0 + c, labelUnit: 'mg', source: IntakeSource.food),
          ],
        ),
      );
    }

    const workouts = ['17152', '17170', '17190', '17200', '17220'];
    var foodCount = 0;
    var doseCount = 0;
    for (var i = 0; i <= days; i++) {
      final day = firstDay.add(Duration(days: i));
      final isToday = i == days;
      final perDay = isToday ? 25 : 8 + rng.nextInt(5);
      for (var k = 0; k < perDay; k++) {
        final meal = Meal.values[k % Meal.values.length];
        final hour = switch (meal) {
          Meal.breakfast => 7,
          Meal.lunch => 12,
          Meal.dinner => 19,
          Meal.snack => 15,
        };
        final (d, portion, lines) = foods[rng.nextInt(foods.length)];
        await j.addFood(
          FoodEntryInput(
            at: day.add(Duration(hours: hour, minutes: k)),
            meal: meal,
            name: d.nameVi,
            foodRef: d.id,
            portionUnit: portion?.labelVi ?? '100 g',
            portionQty: 1,
            addedSugarKnown: d.addedSugarKnown,
            packVersion: pack.version,
            lines: lines,
          ),
        );
        foodCount++;
      }
      for (var w = 0; w < (isToday ? 12 : 4); w++) {
        await j.addWater(day.add(Duration(hours: 8 + w, minutes: 5)), [150.0, 250.0, 500.0][w % 3]);
      }
      for (var w = 0; w < (isToday ? 4 : 1); w++) {
        await j.addWorkout(
          day.add(Duration(hours: 17 + w)),
          WorkoutEntry(activityCode: workouts[(i + w) % workouts.length], minutes: 30.0 + 10 * w),
        );
      }
      // Lần uống theo lịch (hôm nay chỉ các lịch đã qua giờ), thêm vài lần uống thêm.
      for (final (sid, pid, mins) in schedules) {
        final at = day.add(Duration(minutes: mins));
        if (isToday && at.isAfter(now)) continue;
        if (!isToday && rng.nextInt(10) == 0) continue; // thỉnh thoảng quên
        await j.recordDose(
          DoseInput(
            at: at,
            productId: pid,
            name: productNames[pid],
            kind: DoseKind.scheduled,
            servings: 1,
            packVersion: pack.version,
            lines: doseLinesFromIngredients(pack, products[pid]!, 1),
            occurrence: OccurrenceRef(sid, dayKey(day)),
            deductStock: isToday,
            expiredBoxes: ExpiredBoxChoice.deduct,
          ),
        );
        doseCount++;
      }
      if (i % 60 == 0) {
        // Công cụ dòng lệnh: in tiến độ và mã khôi phục ra màn hình.
        // ignore: avoid_print
        print('ngày ${i + 1}/${days + 1}: $foodCount món, $doseCount lần uống, ${sw.elapsed.inSeconds} s');
      }
    }

    final secret = BackupCodec.generateRecoveryKey();
    final bytes = await opener.exportBackup(openRepository: j, secret: secret);
    File(out!).writeAsBytesSync(bytes);
    await j.close();
    dir.deleteSync(recursive: true);
    // Công cụ dòng lệnh: in tiến độ và mã khôi phục ra màn hình.
    // ignore: avoid_print
    print('XONG: $foodCount món, $doseCount lần uống, ${bytes.length} byte → $out\nMÃ: $secret');
  });
}
