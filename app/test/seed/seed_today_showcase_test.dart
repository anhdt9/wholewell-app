// Sinh dữ liệu giả lập "một ngày thực tế" để màn Hôm nay hiện nhiều thông tin nhất (khung cảnh báo có vài chất vượt,
// natri vượt, đường quá mức một bữa, lưu ý lịch canxi và sắt, lần uống sắp tới trong 1 giờ, nhóm Magie hai sản phẩm,
// dầu cá có EPA và DHA, nước, buổi tập, vài ngày trước) rồi xuất `.wwbackup` để khôi phục vào bản dev.
//
// Chỉ chạy khi có biến môi trường WW_SEED_TODAY_OUT (đường dẫn tệp ra); CI bỏ qua. Dữ liệu hoàn toàn giả lập, tên sản
// phẩm chung chung. Giờ tính theo lúc chạy: chạy rồi khôi phục ngay trong ngày.
//   WW_SEED_TODAY_OUT=<tệp.wwbackup> [WW_SEED_SECRET=<mật khẩu>] flutter test test/seed/seed_today_showcase_test.dart
// Không đặt WW_SEED_SECRET thì sinh mã khôi phục; mã hay mật khẩu in ra cuối test (chỉ dùng cho tệp thử này).
@Timeout(Duration(minutes: 10))
library;

import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/dose_lines.dart';

/// Thành phần: (chất hoặc null, tên tự do, lượng trên nhãn, đơn vị, dạng).
typedef _Ing = (String?, String?, double, LabelUnit, String);

void main() {
  final out = Platform.environment['WW_SEED_TODAY_OUT'];

  test('sinh một ngày thực tế cho màn Hôm nay', skip: out == null ? 'đặt WW_SEED_TODAY_OUT để chạy' : false, () async {
    final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
    final manifest = jsonDecode(File('assets/food_library_manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final lib = await SqliteFoodLibraryRepository.openVerifiedPath(
      path: 'assets/food_library.db',
      expectedSha256: manifest['sha256'] as String,
    );
    Future<(FoodDetail, String, List<IntakeLine>)> libFood(String query) async {
      final hit = (await lib.search(query, limit: 1)).first;
      final d = (await lib.getById(hit.id))!;
      final portion = d.portions.where((p) => p.id == d.defaultPortionId).firstOrNull ?? d.portions.firstOrNull;
      return (d, portion?.labelVi ?? '100 g', lib.computeLines(d, portion?.grams ?? 100, pack: pack));
    }

    final dir = Directory.systemTemp.createTempSync('ww_seed_today_');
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
      const Profile(ageYears: 34, sex: Sex.male, heightCm: 168, weightKg: 66, activityLevel: ActivityLevel.active),
    );
    await j.saveHideCalories(false);
    await j.saveOnboardingStep(OnboardingStep.done);

    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final nowMin = now.hour * 60 + now.minute;
    // Lần uống sắp tới: khoảng 40 phút nữa (thẻ có "Uống sớm?"), không quá 23:30.
    final soonMin = (nowMin + 40).clamp(0, 23 * 60 + 30);

    // Sản phẩm: tên chung, thành phần như nhãn thật.
    final products = <String, (int, List<ProductIngredient>)>{};
    Future<void> product(String name, List<_Ing> ings, {double box = 90, CountUnit unit = CountUnit.tablet}) async {
      final id = await j.addProduct(name, unit, 1);
      await j.saveProductIngredients(id, [
        for (final (nid, free, amt, u, form) in ings)
          IngredientDraft(
            nutrientId: nid,
            freeName: free,
            form: form,
            labelAmount: amt,
            labelUnit: u.name,
            confirmed: true,
          ),
      ]);
      await j.addBox(id, box, expiryMonth: '2028-06');
      products[name] = (id, (await j.productDetail(id)).ingredients);
    }

    const u = NutrientForm.unknown;
    await product('Vitamin tổng hợp hằng ngày', [
      ('vitA', null, 900, LabelUnit.ugRae, NutrientForm.retinol),
      ('vitC', null, 90, LabelUnit.mg, u),
      ('vitD', null, 20, LabelUnit.ug, u),
      ('vitE', null, 15, LabelUnit.mg, u),
      ('thiamin', null, 1.2, LabelUnit.mg, u),
      ('riboflavin', null, 1.3, LabelUnit.mg, u),
      ('niacin', null, 16, LabelUnit.mgNe, u),
      ('vitB6', null, 1.7, LabelUnit.mg, u),
      ('vitB12', null, 2.4, LabelUnit.ug, u),
      ('biotin', null, 30, LabelUnit.ug, u),
      ('zinc', null, 11, LabelUnit.mg, u),
      ('magnesium', null, 50, LabelUnit.mg, u),
      ('selenium', null, 55, LabelUnit.ug, u),
    ]);
    await product('Vitamin D3 2000 IU', [('vitD', null, 2000, LabelUnit.iu, u)], unit: CountUnit.softgel);
    await product('Canxi Carbonat 600', [('calcium', null, 600, LabelUnit.mg, 'calcium_carbonate')]);
    await product('Sắt 18', [('iron', null, 18, LabelUnit.mg, u)]);
    await product('Magie Glycinate 200', [('magnesium', null, 200, LabelUnit.mg, u)], unit: CountUnit.capsule);
    await product('Magie Citrate 150', [('magnesium', null, 150, LabelUnit.mg, u)], unit: CountUnit.capsule);
    await product('Kẽm 15', [('zinc', null, 15, LabelUnit.mg, u)]);
    await product('Dầu cá Omega-3', [
      (null, 'Fish Oil', 1000, LabelUnit.mg, u),
      (null, 'EPA', 360, LabelUnit.mg, u),
      (null, 'DHA', 240, LabelUnit.mg, u),
    ], unit: CountUnit.softgel);
    // Sắp hết: còn 3 viên.
    await product('Vitamin C 500', [('vitC', null, 500, LabelUnit.mg, u)], box: 3);

    // Lịch từ 7 ngày trước: 07:00 (canxi và sắt cùng giờ: lưu ý lịch), 09:00, giờ sắp tới, 21:00.
    final start = dayKey(today.subtract(const Duration(days: 7)));
    final schedules = <(int, String, int)>[];
    Future<void> schedule(String name, int minutes) async {
      final (pid, _) = products[name]!;
      schedules.add((await j.addSchedule(pid, minutes, 1, validFrom: start), name, minutes));
    }

    for (final n in ['Vitamin tổng hợp hằng ngày', 'Vitamin D3 2000 IU', 'Canxi Carbonat 600', 'Sắt 18']) {
      await schedule(n, 7 * 60);
    }
    await schedule('Magie Glycinate 200', 7 * 60);
    await schedule('Dầu cá Omega-3', 7 * 60);
    await schedule('Kẽm 15', 9 * 60);
    await schedule('Magie Citrate 150', 9 * 60);
    await schedule('Vitamin C 500', soonMin);
    await schedule('Magie Citrate 150', 21 * 60);

    Future<void> dose(String name, DateTime at, {int? scheduleId, bool deduct = true}) async {
      final (pid, ings) = products[name]!;
      await j.recordDose(
        DoseInput(
          at: at,
          productId: pid,
          name: name,
          kind: scheduleId == null ? DoseKind.extra : DoseKind.scheduled,
          servings: 1,
          packVersion: pack.version,
          lines: doseLinesFromIngredients(pack, ings, 1),
          occurrence: scheduleId == null ? null : OccurrenceRef(scheduleId, dayKey(at)),
          deductStock: deduct,
          expiredBoxes: ExpiredBoxChoice.deduct,
        ),
      );
    }

    final pho = await libFood('pho bo');
    final com = await libFood('com ga');
    final banhMi = await libFood('banh mi');
    final caPhe = await libFood('ca phe sua da');
    final chuoi = await libFood('chuoi');
    Future<void> eat(DateTime at, Meal meal, (FoodDetail, String, List<IntakeLine>) f) => j.addFood(
      FoodEntryInput(
        at: at,
        meal: meal,
        name: f.$1.nameVi,
        foodRef: f.$1.id,
        portionUnit: f.$2,
        portionQty: 1,
        addedSugarKnown: f.$1.addedSugarKnown,
        packVersion: pack.version,
        lines: f.$3,
      ),
    );
    // Món theo nhãn: mì gói (natri cao), trà sữa (đường bổ sung cao).
    Future<void> label(DateTime at, Meal meal, String name, Map<String, double> amounts) => j.addFood(
      FoodEntryInput(
        at: at,
        meal: meal,
        name: name,
        portionUnit: 'gói',
        portionQty: 1,
        addedSugarKnown: amounts.containsKey('addedSugar'),
        packVersion: pack.version,
        lines: [
          for (final e in amounts.entries)
            IntakeLine(nutrientId: e.key, source: IntakeSource.food, amounts: {e.key: e.value}),
        ],
      ),
    );

    for (var back = 7; back >= 0; back--) {
      final day = today.subtract(Duration(days: back));
      final isToday = back == 0;
      DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));
      // Hôm nay chỉ những gì đã qua giờ.
      bool past(DateTime t) => !isToday || !t.isAfter(now);

      if (past(at(6))) await j.addWorkout(at(6), const WorkoutEntry(activityCode: '17200', minutes: 35));
      if (past(at(7, 20))) await eat(at(7, 20), Meal.breakfast, pho);
      if (past(at(7, 40))) await eat(at(7, 40), Meal.breakfast, caPhe);
      for (final (sid, name, mins) in schedules) {
        final t = at(mins ~/ 60, mins % 60 + 5);
        if (!past(t) || mins == soonMin && isToday) continue;
        await dose(name, t, scheduleId: sid, deduct: isToday);
      }
      if (isToday && past(at(9, 30))) {
        // Uống thêm một viên kẽm: vượt giới hạn kẽm.
        await dose('Kẽm 15', at(9, 30));
      }
      for (final (h, m, ml) in [(7, 30, 250.0), (9, 0, 500.0), (9, 40, 50.0)]) {
        if (past(at(h, m))) await j.addWater(at(h, m), ml);
      }
      if (!isToday) {
        await eat(at(12, 15), Meal.lunch, com);
        await eat(at(15, 30), Meal.snack, chuoi);
        await eat(at(19, 0), Meal.dinner, banhMi);
        await j.addWater(at(14), 500);
      } else {
        // Hôm nay: ăn vặt mì gói và trà sữa nửa buổi sáng (natri vượt, đường quá mức).
        final snack = now.subtract(const Duration(minutes: 20));
        await label(snack, Meal.snack, 'Mì gói tôm chua cay', {
          'energyKcal': 350,
          'sodium': 1800,
          'protein': 7,
          'fat': 14,
          'carbohydrate': 48,
        });
        await label(snack.add(const Duration(minutes: 5)), Meal.snack, 'Trà sữa trân châu', {
          'energyKcal': 320,
          'addedSugar': 32,
          'protein': 4,
          'fat': 9,
          'carbohydrate': 55,
        });
      }
    }

    final secret = Platform.environment['WW_SEED_SECRET'] ?? BackupCodec.generateRecoveryKey();
    final bytes = await opener.exportBackup(openRepository: j, secret: secret);
    File(out!).writeAsBytesSync(bytes);
    await j.close();
    dir.deleteSync(recursive: true);
    // Công cụ dòng lệnh: in tệp và mã khôi phục ra màn hình.
    // ignore: avoid_print
    print('XONG: ${bytes.length} byte → $out\nMÃ: $secret');
  });
}
