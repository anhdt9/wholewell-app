// Tiêu chí đạt "Dữ liệu" (docs/specs/encrypted-db.md).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final _pack = ReferencePack.fromJsonString(File('../health_engine/assets/reference_pack.json').readAsStringSync());

const _profile = Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55);

Future<int> _count(DriftJournalRepository r, String sql) async =>
    (await r.db.customSelect(sql).getSingle()).data.values.first as int;

void main() {
  test('tắt hẳn rồi mở lại: dữ liệu và báo cáo ngày giống hệt', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore());
    final t = testNow();
    final day = dayKey(t);
    final repo = await createdRepo(o);
    await repo.saveProfile(_profile);
    await repo.addFood(food('Phở bò', t, [line('energyKcal', 450), line('protein', 25), line('calcium', 80)]));
    await repo.recordDose(
      DoseInput(
        at: t.add(const Duration(minutes: 5)),
        name: 'Magie',
        kind: DoseKind.oneOff,
        servings: 1,
        packVersion: testPack,
        lines: [line('magnesium', 400, source: IntakeSource.supplement)],
      ),
    );
    await repo.addWater(t, 250);
    await repo.addWorkout(t, const WorkoutEntry(activityCode: '17200', minutes: 30));

    Future<(List<IntakeItem>, DailyReport, List<WorkoutRecord>, List<WaterRecord>)> snapshot(
      DriftJournalRepository r,
    ) async {
      final items = intakeItemsFor(await r.foodsOn(day), await r.dosesOn(day));
      final ws = await r.workoutsOn(day);
      final report = dailyReport(
        _pack,
        (await r.loadProfile())!,
        items,
        workouts: [for (final w in ws) w.workout],
        last7Days: [items],
      );
      return (items, report, ws, await r.waterOn(day));
    }

    final before = await snapshot(repo);
    await repo.close();
    final after = await snapshot(await reopened(o));

    String show(IntakeItem i) =>
        '${i.label}|${i.source}|${i.meal}|${(i.nutrients.entries.map((e) => '${e.key}=${e.value}').toList()..sort()).join(',')}';
    expect(after.$1.map(show).toList(), before.$1.map(show).toList());
    expect(after.$1, hasLength(2));
    expect(after.$2.eerKcal, before.$2.eerKcal);
    expect(
      after.$2.ulFlags.map((f) => (f.nutrientId, f.amount)),
      before.$2.ulFlags.map((f) => (f.nutrientId, f.amount)),
    );
    expect(after.$2.ulFlags.map((f) => f.nutrientId), contains('magnesium'));
    expect(after.$3.single.workout.minutes, 30);
    expect(after.$3.single.workout.day, day);
    expect(after.$4.single.ml, 250);
  });

  test('thoát sau bước Đồng ý: mở lại đúng bước đang dở, hồ sơ chưa đủ', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore());
    final repo = await createdRepo(o);
    expect(await repo.loadOnboardingStep(), OnboardingStep.bodyProfile);
    expect(await repo.loadProfile(), isNull);
    expect(await repo.loadHideCalories(), isNull);
    final consent = await repo.loadConsentProfile();
    expect(consent?.ageYears, 35);
    expect(consent?.caution, isFalse);
    await repo.saveOnboardingStep(OnboardingStep.calorieDisplay);
    await repo.close();
    final again = await reopened(o);
    expect(await again.loadOnboardingStep(), OnboardingStep.calorieDisplay);
    expect(await again.loadProfile(), isNull);
  });

  group('kho', () {
    late DriftJournalRepository repo;
    late int pid;

    setUp(() async {
      repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
      pid = await repo.addProduct('Canxi D3', CountUnit.tablet, 1);
    });

    DoseInput dose(
      double servings, {
      bool deduct = true,
      ExpiredBoxChoice expired = ExpiredBoxChoice.ask,
      int? product,
    }) => DoseInput(
      at: testNow(),
      productId: product ?? pid,
      kind: DoseKind.extra,
      servings: servings,
      packVersion: testPack,
      lines: [line('calcium', 500 * servings, source: IntakeSource.supplement)],
      deductStock: deduct,
      expiredBoxes: expired,
    );

    test('2 khẩu phần khi hộp đầu còn 1: trừ hai hộp, hoàn tác trả đúng', () async {
      final a = await repo.addBox(pid, 1, expiryMonth: '2027-01');
      final b = await repo.addBox(pid, 30, expiryMonth: '2027-06');
      final r = await repo.recordDose(dose(2)) as DoseRecorded;
      expect(r.shortfall, 0);
      final d = (await repo.dosesOn(dayKey(testNow()))).single;
      expect(d.deductions.map((x) => (x.boxId, x.amount)), unorderedEquals([(a, 1.0), (b, 1.0)]));
      expect((await repo.boxesOf(pid)).map((x) => x.remaining), [0, 29]);
      await repo.deleteDose(r.id);
      expect((await repo.boxesOf(pid)).map((x) => x.remaining), [1, 30]);
      expect(await _count(repo, 'SELECT count(*) FROM dose_box_deductions'), 0);
      expect(await _count(repo, 'SELECT count(*) FROM intake_lines'), 0);
    });

    test('lỗi giữa chừng: không có lần ghi nào, kho không đổi', () async {
      await repo.addBox(pid, 10, expiryMonth: '2027-01');
      final bad = DoseInput(
        at: testNow(),
        productId: pid,
        kind: DoseKind.scheduled,
        servings: 1,
        packVersion: testPack,
        lines: [line('calcium', 500, source: IntakeSource.supplement)],
        occurrence: const OccurrenceRef(9999, '2026-11-24'), // lịch không tồn tại: lỗi khóa ngoại
      );
      Object? err;
      try {
        await repo.recordDose(bad);
      } on Object catch (e) {
        err = e;
      }
      expect(err, isA<JournalStorageException>());
      // Giữ loại lỗi và mã lỗi để tra crash, không có câu SQL hay giá trị.
      expect(err.toString(), contains('SqliteException('));
      expect(err.toString().toUpperCase(), isNot(contains('INSERT')));
      expect(await _count(repo, 'SELECT count(*) FROM dose_entries'), 0);
      expect(await _count(repo, 'SELECT count(*) FROM intake_lines'), 0);
      expect((await repo.boxesOf(pid)).single.remaining, 10);
    });

    test('[Không trừ] hoặc kho hết: vẫn ghi và tính vào giới hạn, không có dòng trừ kho', () async {
      final kept = await repo.recordDose(dose(1, deduct: false)) as DoseRecorded;
      final empty = await repo.recordDose(dose(2)) as DoseRecorded;
      expect((empty.shortfall, empty.noBoxes), (2, true), reason: 'sản phẩm của nhóm test này chưa có hộp');
      final ds = await repo.dosesOn(dayKey(testNow()));
      expect(ds.map((d) => d.id), [kept.id, empty.id]);
      expect(ds.every((d) => d.deductions.isEmpty), isTrue);
      final items = intakeItemsFor(const [], ds);
      expect(items.fold<double>(0, (s, i) => s + i.amount('calcium')), 1500);
    });

    test('chỉ còn hộp hết hạn: hỏi trước, chưa ghi gì; chọn Trừ hoặc Không trừ', () async {
      await repo.addBox(pid, 5, expiryMonth: '2026-10');
      expect(await repo.recordDose(dose(1)), isA<NeedsExpiredChoice>());
      expect(await _count(repo, 'SELECT count(*) FROM dose_entries'), 0);
      await repo.recordDose(dose(1, expired: ExpiredBoxChoice.deduct));
      expect((await repo.boxesOf(pid)).single.remaining, 4);
      await repo.recordDose(dose(1, expired: ExpiredBoxChoice.skip));
      expect((await repo.boxesOf(pid)).single.remaining, 4);
      expect(await _count(repo, 'SELECT count(*) FROM dose_entries'), 2);
    });

    test('trừ theo số đơn vị mỗi khẩu phần; số còn không âm', () async {
      final p2 = await repo.addProduct('Omega 3', CountUnit.softgel, 2);
      await repo.addBox(p2, 60);
      await repo.recordDose(dose(1, product: p2));
      expect((await repo.boxesOf(p2)).single.remaining, 58);
      await expectLater(repo.db.customStatement('UPDATE boxes SET remaining = -1'), throwsA(anything));
      expect((await repo.boxesOf(p2)).single.remaining, 58);
    });

    test('đổi thành phần sản phẩm sau khi ghi không đổi tổng của ngày đã ghi', () async {
      await repo.db.customStatement(
        "INSERT INTO ingredients (product_id, nutrient_id, amount_per_serving, unit, origin) VALUES ($pid, 'calcium', 500, 'mg', 'manual')",
      );
      await repo.recordDose(dose(1, deduct: false));
      await repo.db.customStatement('UPDATE ingredients SET amount_per_serving = 1000');
      final items = intakeItemsFor(const [], await repo.dosesOn(dayKey(testNow())));
      expect(items.single.amount('calcium'), 500);
    });
  });

  group('lịch uống', () {
    late DriftJournalRepository repo;
    late int pid;

    setUp(() async {
      repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
      pid = await repo.addProduct('Magie', CountUnit.tablet, 1);
    });

    test('[Bỏ qua] lưu skipped; bỏ đánh dấu về Chưa đánh dấu', () async {
      final s = await repo.addSchedule(pid, 20 * 60, 1, validFrom: '2026-11-01');
      const day = '2026-11-24';
      await repo.skipOccurrence(OccurrenceRef(s, day));
      expect((await repo.occurrencesOn(day)).single.status, OccurrenceStatus.skipped);
      await repo.clearOccurrence(OccurrenceRef(s, day));
      expect(await repo.occurrencesOn(day), isEmpty);
    });

    test('đã uống theo lịch; bỏ đánh dấu xóa lần uống', () async {
      final s = await repo.addSchedule(pid, 20 * 60, 1, validFrom: '2026-11-01');
      const day = '2026-11-24';
      final r = await repo.recordDose(
        DoseInput(
          at: DateTime(2026, 11, 24, 20, 5),
          productId: pid,
          kind: DoseKind.scheduled,
          servings: 1,
          packVersion: testPack,
          lines: [line('magnesium', 250, source: IntakeSource.supplement)],
          occurrence: OccurrenceRef(s, day),
          deductStock: false,
        ),
      ) as DoseRecorded;
      expect((await repo.occurrencesOn(day)).single.doseEntryId, r.id);
      await repo.clearOccurrence(OccurrenceRef(s, day));
      expect(await repo.occurrencesOn(day), isEmpty);
      expect(await repo.dosesOn(day), isEmpty);
    });

    test('đổi 20:00 thành 21:00: ngày trước vẫn dùng 20:00', () async {
      final s = await repo.addSchedule(pid, 20 * 60, 1, validFrom: '2026-11-01');
      final c = await repo.updateSchedule(s, timeOfDay: 21 * 60, today: '2026-11-24');
      expect(c.effectiveFrom, '2026-11-24');
      expect((await repo.schedulesOn('2026-11-23')).single.timeOfDay, 20 * 60);
      expect((await repo.schedulesOn('2026-11-24')).single.timeOfDay, 21 * 60);
    });

    test('hôm nay đã đánh dấu lần của lịch cũ: lịch mới áp dụng từ ngày mai', () async {
      final s = await repo.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
      await repo.skipOccurrence(OccurrenceRef(s, '2026-11-24'));
      final c = await repo.updateSchedule(s, timeOfDay: 9 * 60, today: '2026-11-24');
      expect(c.effectiveFrom, '2026-11-25');
      expect((await repo.schedulesOn('2026-11-24')).single.timeOfDay, 8 * 60);
      expect((await repo.schedulesOn('2026-11-25')).single.timeOfDay, 9 * 60);
    });

    test('schedulesFrom: gồm lịch bắt đầu sau ngày, bỏ lịch đã kết thúc (Drift và bộ nhớ như nhau)', () async {
      final mem = memoryJournalRepository();
      final memPid = await mem.addProduct('Magie', CountUnit.tablet, 1);
      for (final (JournalRepository r, int p) in [(repo, pid), (mem, memPid)]) {
        final ended = await r.addSchedule(p, 7 * 60, 1, validFrom: '2026-11-01');
        await r.endSchedule(ended, today: '2026-11-20'); // hết từ 20/11
        final moved = await r.addSchedule(p, 8 * 60, 1, validFrom: '2026-11-01');
        await r.skipOccurrence(OccurrenceRef(moved, '2026-11-24'));
        await r.updateSchedule(moved, timeOfDay: 9 * 60, today: '2026-11-24'); // 8:00 tới hết 24/11, 9:00 từ 25/11
        final stopped = await r.addSchedule(p, 20 * 60, 1, validFrom: '2026-11-01');
        await r.skipOccurrence(OccurrenceRef(stopped, '2026-11-24'));
        await r.endSchedule(stopped, today: '2026-11-24'); // hết từ 25/11

        final from24 = await r.schedulesFrom('2026-11-24');
        expect(
          [for (final s in from24) (s.timeOfDay, s.validFrom, s.validTo)],
          [(8 * 60, '2026-11-01', '2026-11-25'), (9 * 60, '2026-11-25', null), (20 * 60, '2026-11-01', '2026-11-25')],
        );
        expect([for (final s in await r.schedulesFrom('2026-11-25')) s.timeOfDay], [9 * 60]);
      }
      await mem.close();
    });

    test('schedulesFrom đánh dấu lịch uống lại sau quãng nghỉ; lịch mới ở ngày sau thì không', () async {
      Future<Map<int, bool>> flags() async => {
        for (final s in await repo.schedulesFrom('2026-11-24')) s.id: s.afterBreak,
      };
      // Tạm dừng: lịch đang chạy kết thúc, bản sao bắt đầu sau quãng nghỉ.
      final old = await repo.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
      await repo.endSchedule(old, today: '2026-11-24');
      final resumed = await repo.addSchedule(pid, 8 * 60, 1, validFrom: '2026-12-01');
      // Tạm dừng ngay trong ngày vừa đặt lịch.
      final sameDay = await repo.addSchedule(pid, 9 * 60, 1, validFrom: '2026-11-24');
      await repo.endSchedule(sameDay, today: '2026-11-24');
      final resumedSameDay = await repo.addSchedule(pid, 9 * 60, 1, validFrom: '2026-12-01');
      // Lịch mới ở ngày sau: khác giờ, khác lượng, hay của sản phẩm khác.
      final otherTime = await repo.addSchedule(pid, 10 * 60, 1, validFrom: '2026-12-01');
      final otherAmount = await repo.addSchedule(pid, 8 * 60, 2, validFrom: '2026-12-01');
      final otherProduct = await repo.addSchedule(
        await repo.addProduct('Sắt', CountUnit.tablet, 1),
        8 * 60,
        1,
        validFrom: '2026-12-01',
      );
      expect(await flags(), {
        resumed: true,
        resumedSameDay: true,
        otherTime: false,
        otherAmount: false,
        otherProduct: false,
      });
      // Sửa lịch chưa bắt đầu: vẫn là lịch mới.
      final edited = await repo.updateSchedule(otherTime, servings: 3, today: '2026-11-24');
      expect((await flags())[edited.newScheduleId], isFalse);
    });

    test('chép thời gian biểu khi hôm nay đã đánh dấu: lịch chép từ ngày mai không phải uống lại sau quãng nghỉ; lịch '
        'đang tạm dừng chép sang vẫn là tạm dừng', () async {
      const today = '2026-11-24';
      final id = await repo.addSchedule(pid, 8 * 60, 1, validFrom: '2026-11-01');
      await repo.skipOccurrence(OccurrenceRef(id, today));
      final old = await repo.addSchedule(pid, 9 * 60, 1, validFrom: '2026-11-01');
      await repo.endSchedule(old, today: today);
      await repo.addSchedule(pid, 9 * 60, 1, validFrom: '2026-12-01');
      final copy = await repo.createScheduleSet('Bản chép', copyFrom: defaultScheduleSetId, today: today);
      expect(
        [
          for (final s in await repo.schedulesFrom(today))
            if (s.setId == copy) (s.timeOfDay, s.validFrom, s.afterBreak),
        ],
        [(8 * 60, '2026-11-25', false), (9 * 60, '2026-12-01', true)],
      );
    });

    test(
      'lịch tạm dừng chưa rõ ngày uống lại (ngày năm 2999) không có lần uống nào, vẫn nằm trong lịch sắp tới',
      () async {
        final mem = memoryJournalRepository();
        final memPid = await mem.addProduct('Magie', CountUnit.tablet, 1);
        for (final (JournalRepository r, int p) in [(repo, pid), (mem, memPid)]) {
          final id = await r.addSchedule(p, 8 * 60, 1, validFrom: indefiniteResumeDay);
          expect(isIndefiniteResume(indefiniteResumeDay), isTrue);
          expect(await r.schedulesOn('2026-11-24'), isEmpty);
          expect(await r.schedulesOn('2027-11-24'), isEmpty);
          final upcoming = await r.schedulesFrom('2026-11-24');
          expect([for (final s in upcoming) (s.id, s.validFrom)], [(id, indefiniteResumeDay)]);
        }
        await mem.close();
      },
    );

    test('endSchedule trả ngày lịch hết hiệu lực (Drift và bộ nhớ như nhau)', () async {
      final mem = memoryJournalRepository();
      final memPid = await mem.addProduct('Magie', CountUnit.tablet, 1);
      for (final (JournalRepository r, int p) in [(repo, pid), (mem, memPid)]) {
        final unmarked = await r.addSchedule(p, 7 * 60, 1, validFrom: '2026-11-01');
        expect(await r.endSchedule(unmarked, today: '2026-11-24'), '2026-11-24');
        // Đã kết thúc rồi: trả ngày đã ghi.
        expect(await r.endSchedule(unmarked, today: '2026-11-30'), '2026-11-24');

        final marked = await r.addSchedule(p, 8 * 60, 1, validFrom: '2026-11-01');
        await r.skipOccurrence(OccurrenceRef(marked, '2026-11-24'));
        expect(await r.endSchedule(marked, today: '2026-11-24'), '2026-11-25');

        // Lịch chưa bắt đầu: hết ngay từ ngày nó định bắt đầu.
        final pending = await r.addSchedule(p, 9 * 60, 1, validFrom: '2026-11-25');
        expect(await r.endSchedule(pending, today: '2026-11-24'), '2026-11-25');
      }
      await mem.close();
    });
  });

  group('món ăn, dòng chất', () {
    late DriftJournalRepository repo;
    setUp(() async => repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore())));

    test('món chưa rõ đường bổ sung được đếm riêng, không tính là 0 g', () async {
      final t = testNow();
      await repo.addFood(food('Cà phê sữa', t, [line('addedSugar', 18)]));
      await repo.addFood(food('Bánh quy', t, [line('energyKcal', 120)], sugarKnown: false));
      expect(await repo.unknownAddedSugarCount(dayKey(t)), 1);
    });

    test('xóa lần ghi xóa hết dòng chất; dòng sai cột lần ghi bị từ chối', () async {
      final id = await repo.addFood(food('Cơm', testNow(), [line('energyKcal', 200), line('protein', 4)]));
      expect(await _count(repo, 'SELECT count(*) FROM intake_lines WHERE food_entry_id = $id'), 2);
      await repo.deleteFood(id);
      expect(await _count(repo, 'SELECT count(*) FROM intake_lines'), 0);
      const cols = 'day, nutrient_id, source, amounts';
      const vals = "'2026-11-24', 'energyKcal', 'food', '{}'";
      await expectLater(repo.db.customStatement('INSERT INTO intake_lines ($cols) VALUES ($vals)'), throwsA(anything));
      final f = await repo.addFood(food('Cơm', testNow(), const []));
      final d = await repo.recordDose(
        DoseInput(at: testNow(), kind: DoseKind.oneOff, servings: 1, packVersion: testPack, lines: const []),
      ) as DoseRecorded;
      await expectLater(
        repo.db.customStatement(
          'INSERT INTO intake_lines (food_entry_id, dose_entry_id, $cols) VALUES ($f, ${d.id}, $vals)',
        ),
        throwsA(anything),
      );
    });

    test('đổi món sang ngày khác: dòng chất theo ngày mới, tổng hai ngày đúng', () async {
      final t = testNow();
      final id = await repo.addFood(food('Phở', t, [line('calcium', 80)]));
      await repo.addFood(food('Sữa', t, [line('calcium', 300)]));
      final yesterday = t.subtract(const Duration(days: 1));
      await repo.moveFood(id, yesterday);
      double total(List<FoodEntry> fs) => intakeItemsFor(fs, const []).fold(0, (s, i) => s + i.amount('calcium'));
      expect(total(await repo.foodsOn(dayKey(t))), 300);
      expect(total(await repo.foodsOn(dayKey(yesterday))), 80);
      expect(await _count(repo, "SELECT count(*) FROM intake_lines WHERE day = '${dayKey(yesterday)}'"), 1);
    });

    test('món theo nhãn 100 ml: đổi 180 ml thành 250 ml thì mọi lượng × 250/180', () async {
      final id = await repo.addFood(
        food(
          'Sữa đậu nành',
          testNow(),
          [
            const IntakeLine(
              nutrientId: 'calcium',
              source: IntakeSource.fortified,
              labelAmount: 120,
              labelUnit: 'mg',
              amounts: {'calcium': 216},
            ),
          ],
          basis: 100,
          qty: 180,
          unit: 'ml',
        ),
      );
      await repo.scaleLabelFoodPortion(id, 250);
      final f = (await repo.foodById(id))!;
      expect(f.portionQty, 250);
      expect(f.lines.single.amounts['calcium'], closeTo(216 * 250 / 180, 1e-9));
      expect(f.lines.single.labelAmount, 120);
    });

    test('món USDA: tính lại theo gói đang cài và lưu pack_version mới', () async {
      final id = await repo.addFood(food('Cơm trắng', testNow(), [line('energyKcal', 200)]));
      await expectLater(repo.scaleLabelFoodPortion(id, 2), throwsA(isA<StateError>()));
      await repo.replaceFoodLines(id, portionQty: 2, lines: [line('energyKcal', 410)], packVersion: 'pack-2');
      final f = (await repo.foodById(id))!;
      expect(f.packVersion, 'pack-2');
      expect(f.lines.single.amounts['energyKcal'], 410);
    });

    test('Ghi một lần có tên thì đọc lại được tên đó', () async {
      await repo.recordDose(
        DoseInput(
          at: testNow(),
          name: 'Viên kẽm',
          kind: DoseKind.oneOff,
          servings: 1,
          packVersion: testPack,
          lines: [line('zinc', 15, source: IntakeSource.supplement)],
        ),
      );
      expect((await repo.dosesOn(dayKey(testNow()))).single.name, 'Viên kẽm');
    });

    test('ghi và kiểm tra giới hạn từ dòng có lượng tính giới hạn riêng (ulAmounts)', () async {
      const ul = IntakeLine(
        nutrientId: 'vitE',
        source: IntakeSource.supplement,
        form: NutrientForm.synthetic2r,
        uncertain: false,
        amounts: {'vitE': 540},
        ulAmounts: {'vitE': 1090.91},
      );
      final res = await repo.recordDose(
        DoseInput(at: testNow(), kind: DoseKind.oneOff, servings: 1, packVersion: testPack, lines: const [ul]),
      );
      expect(res, isA<DoseRecorded>());
      final items = intakeItemsFor(const [], await repo.dosesOn(dayKey(testNow())));
      final flags = checkUlDay(_pack, _profile, items);
      expect(flags.single.nutrientId, 'vitE');
      expect(flags.single.amount, closeTo(1090.91, 1e-6));
    });

    test('updateFoodMeta, foodsBetween, dosesBetween, workoutsBetween, recentFoods và customFoods', () async {
      final d1 = DateTime(2026, 11, 20, 7, 30);
      final d2 = DateTime(2026, 11, 22, 12, 0);
      final d3 = DateTime(2026, 11, 24, 19, 0);
      final id1 = await repo.addFood(
        FoodEntryInput(
          at: d1,
          meal: Meal.breakfast,
          name: 'Phở bò',
          foodRef: 'recipe:pho-bo',
          portionUnit: 'bát',
          portionQty: 1,
          addedSugarKnown: true,
          packVersion: testPack,
          lines: [line('energyKcal', 450)],
        ),
      );
      await repo.addFood(
        FoodEntryInput(
          at: d2,
          meal: Meal.lunch,
          name: 'Cơm trắng',
          foodRef: 'recipe:com-trang',
          portionUnit: 'bát',
          portionQty: 1,
          addedSugarKnown: true,
          packVersion: testPack,
          lines: [line('energyKcal', 195)],
        ),
      );
      await repo.addFood(
        FoodEntryInput(
          at: d3,
          meal: Meal.dinner,
          name: 'Phở bò',
          foodRef: 'recipe:pho-bo',
          portionUnit: 'bát',
          portionQty: 1.5,
          addedSugarKnown: true,
          packVersion: testPack,
          lines: [line('energyKcal', 675)],
        ),
      );
      await repo.recordDose(
        DoseInput(
          at: d2,
          name: 'Kẽm',
          kind: DoseKind.oneOff,
          servings: 1,
          packVersion: testPack,
          lines: [line('zinc', 15, source: IntakeSource.supplement)],
        ),
      );
      await repo.addWorkout(d2, const WorkoutEntry(activityCode: '17200', minutes: 30));

      await repo.updateFoodMeta(id1, at: DateTime(2026, 11, 21, 12, 15), meal: Meal.lunch);
      final moved = (await repo.foodById(id1))!;
      expect(moved.day, '2026-11-21');
      expect(moved.meal, Meal.lunch);

      final betweenFoods = await repo.foodsBetween('2026-11-21', '2026-11-22');
      expect(betweenFoods.map((f) => f.name), ['Phở bò', 'Cơm trắng']);
      expect((await repo.dosesBetween('2026-11-21', '2026-11-22')).single.name, 'Kẽm');
      expect((await repo.workoutsBetween('2026-11-21', '2026-11-22')).single.workout.minutes, 30);

      final recents = await repo.recentFoods(limit: 5);
      expect(recents.map((f) => f.name), ['Phở bò', 'Cơm trắng']);
      expect(recents.first.portionQty, 1.5);

      // Quy ước custom_foods với addedSugar = 0 vs bỏ trống
      final cidZero = await repo.saveCustomFood(
        const CustomFoodInput(
          name: 'Sữa chua không đường',
          portionUnit: 'ml',
          labelBasisQty: 100,
          labelBasisUnit: 'ml',
          lines: [
            CustomFoodLine(nutrientId: 'energyKcal', labelAmount: 60, labelUnit: 'kcal', source: IntakeSource.food),
            CustomFoodLine(nutrientId: 'addedSugar', labelAmount: 0, labelUnit: 'g', source: IntakeSource.food),
          ],
        ),
      );
      final cidUnknown = await repo.saveCustomFood(
        const CustomFoodInput(
          name: 'Sữa đậu nành nhà làm',
          portionUnit: 'ml',
          labelBasisQty: 200,
          labelBasisUnit: 'ml',
          lines: [
            CustomFoodLine(nutrientId: 'energyKcal', labelAmount: 90, labelUnit: 'kcal', source: IntakeSource.food),
          ],
        ),
      );
      final found = await repo.searchCustomFoods('sua');
      expect(found.map((c) => c.id), [cidUnknown, cidZero]);
      expect(found.firstWhere((c) => c.id == cidZero).addedSugarKnown, isTrue);
      expect(found.firstWhere((c) => c.id == cidUnknown).addedSugarKnown, isFalse);

      await repo.archiveCustomFood(cidUnknown);
      expect((await repo.searchCustomFoods('sua')).map((c) => c.id), [cidZero]);
    });
  });

  group('hoạt động ghi gần nhất (đặc tả audit-ux-2026-12-04, mục 16)', () {
    final backends = <String, Future<JournalRepository> Function()>{
      'CSDL': () async => createdRepo(testOpener(tempDir(), FakeSecureKeyStore())),
      'bộ nhớ': () async => memoryJournalRepository(),
    };
    for (final MapEntry(key: name, value: open) in backends.entries) {
      test('$name: mỗi mã một lần, mới nhất theo giờ bắt đầu trước, tối đa 5', () async {
        final repo = await open();
        expect(await repo.recentActivityCodes(), isEmpty);
        Future<int> add(String code, int day, [int hour = 7]) =>
            repo.addWorkout(DateTime(2026, 11, day, hour), WorkoutEntry(activityCode: code, minutes: 30));
        await add('a', 1);
        await add('b', 2);
        await add('c', 3);
        await add('d', 4);
        await add('e', 5);
        await add('f', 6);
        // Ghi sau cho một ngày cũ: không nhảy lên đầu.
        await add('g', 1, 6);
        // Tập lại 'b': chỉ một lần, lên đầu.
        final again = await add('b', 7);
        expect(await repo.recentActivityCodes(), ['b', 'f', 'e', 'd', 'c']);
        expect(await repo.recentActivityCodes(limit: 2), ['b', 'f']);
        await repo.deleteWorkout(again);
        expect(await repo.recentActivityCodes(), ['f', 'e', 'd', 'c', 'b']);
      });
    }
  });

  test('bảng profile chỉ có các cột đã định, không có tên bệnh, tên thuốc', () async {
    final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
    final cols = [for (final r in await repo.db.customSelect('PRAGMA table_info(profile)').get()) r.data['name']];
    expect(cols.toSet(), {
      'id',
      'age_years',
      'age_entered_on',
      'caution',
      'caution_answered_on',
      'sex',
      'height_cm',
      'weight_kg',
      'activity_level',
      'updated_at',
    });
  });

  group('việc 4: đồng ý, thận trọng, tự tăng tuổi và nước', () {
    test('nâng cấp khung-tam-0: giữ nguyên món ăn, ghi consent mới và caution', () async {
      final dir = tempDir();
      final o = testOpener(dir, FakeSecureKeyStore());
      final repo = switch (await o.createNew(
        const ConsentInput(contentVersion: 'khung-tam-0', ageYears: 35, caution: false),
      )) {
        Opened(:final repository) => repository,
        _ => fail('tạo CSDL thất bại'),
      };
      await repo.saveProfile(_profile);
      await repo.saveHideCalories(true);
      await repo.saveOnboardingStep(OnboardingStep.done);
      await repo.addFood(food('Bánh mì', testNow(), [line('energyKcal', 300)]));

      expect((await repo.latestHealthConsent())?.contentVersion, 'khung-tam-0');
      await repo.upgradeHealthConsent(contentVersion: mvpConsentVersion, ageYears: 36, caution: true);

      final latest = await repo.latestHealthConsent();
      expect(latest?.contentVersion, mvpConsentVersion);
      final cp = await repo.loadConsentProfile();
      expect(cp?.ageYears, 36);
      expect(cp?.caution, isTrue);
      expect(await repo.foodsOn(dayKey(testNow())), hasLength(1));
      expect(await _count(repo, 'SELECT count(*) FROM consents WHERE withdrawn_at IS NULL'), 1);
      await repo.close();
    });

    test('giới tính chọn ở bước Điều kiện được ghi cùng đồng ý lúc tạo CSDL', () async {
      final repo = switch (await testOpener(
        tempDir(),
        FakeSecureKeyStore(),
      ).createNew(const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 35, sex: Sex.male, caution: false))) {
        Opened(:final repository) => repository,
        _ => fail('tạo CSDL thất bại'),
      };
      expect((await repo.loadConsentProfile())?.sex, Sex.male);
      // Mới có giới tính, chưa có chiều cao, cân nặng: chưa phải hồ sơ cơ thể.
      expect(await repo.loadProfile(), isNull);
      await repo.close();
    });

    test('giới tính theo đồng ý và hồ sơ; nâng cấp không truyền thì giữ nguyên', () async {
      final driftRepo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
      for (final repo in <JournalRepository>[driftRepo]) {
        Future<Sex?> sex() async => (await repo.loadConsentProfile())?.sex;
        Future<void> upgrade(Sex? s) =>
            repo.upgradeHealthConsent(contentVersion: mvpConsentVersion, ageYears: 35, sex: s, caution: false);

        expect(await sex(), isNull);
        await upgrade(Sex.male);
        expect(await sex(), Sex.male);
        await upgrade(null);
        expect(await sex(), Sex.male);
        await repo.saveProfile(_profile);
        expect(await sex(), _profile.sex);
        final other = _profile.sex == Sex.male ? Sex.female : Sex.male;
        await upgrade(other);
        expect(await sex(), other);
        expect((await repo.loadProfile())?.sex, other);
      }
      await driftRepo.close();
    });

    test('saveProfileWithCaution cập nhật caution và giữ đúng cột bảo mật', () async {
      final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
      await repo.saveProfileWithCaution(_profile, caution: true);
      expect((await repo.loadConsentProfile())?.caution, isTrue);
      await repo.saveProfileWithCaution(_profile, caution: false);
      expect((await repo.loadConsentProfile())?.caution, isFalse);
      await repo.close();
    });

    test('tự tăng tuổi computeAgeBump và bumpAgeIfDue qua 0, 11, 12, 25 tháng và 29/02', () async {
      expect(computeAgeBump(30, '2025-11-25', DateTime(2025, 11, 25)), isNull);
      expect(computeAgeBump(30, '2025-11-25', DateTime(2026, 10, 25)), isNull);
      expect(computeAgeBump(30, '2025-11-25', DateTime(2026, 11, 24)), isNull);
      expect(computeAgeBump(30, '2025-11-25', DateTime(2026, 11, 25)), (newAgeYears: 31, newEnteredOn: '2026-11-25'));
      expect(computeAgeBump(30, '2024-10-01', DateTime(2026, 11, 25)), (newAgeYears: 32, newEnteredOn: '2026-10-01'));
      expect(computeAgeBump(30, '2024-02-29', DateTime(2025, 2, 27)), isNull);
      expect(computeAgeBump(30, '2024-02-29', DateTime(2025, 2, 28)), (newAgeYears: 31, newEnteredOn: '2025-02-28'));

      final dir = tempDir();
      final repo = DriftJournalRepository(
        (await createdRepo(testOpener(dir, FakeSecureKeyStore()))).db,
        now: () => DateTime(2024, 10, 1),
      );
      await repo.db.customUpdate("UPDATE profile SET age_years = 30, age_entered_on = '2024-10-01' WHERE id = 1");
      expect(await repo.bumpAgeIfDue(DateTime(2025, 9, 30)), isNull);
      expect(await repo.loadAgeBumpedNotice(), isNull);
      expect(await repo.bumpAgeIfDue(DateTime(2026, 11, 25)), 32);
      expect(await repo.loadAgeBumpedNotice(), 32);
      expect((await repo.loadConsentProfile())?.ageEnteredOn, '2026-10-01');
      await repo.clearAgeBumpedNotice();
      expect(await repo.loadAgeBumpedNotice(), isNull);
      await repo.close();
    });

    test('nước uống: thêm, sửa, xóa, waterBetween, lastWaterMl trên cả Drift tệp và trong bộ nhớ', () async {
      final driftRepo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
      final memRepo = memoryJournalRepository();

      for (final repo in <JournalRepository>[driftRepo, memRepo]) {
        expect(await repo.lastWaterMl(), isNull);
        final d1 = DateTime(2026, 11, 24, 9, 0);
        final d2 = DateTime(2026, 11, 25, 14, 5);
        final id1 = await repo.addWater(d1, 150);
        final id2 = await repo.addWater(d2, 350);
        expect(await repo.lastWaterMl(), 350);
        await repo.updateWater(id2, at: DateTime(2026, 11, 25, 14, 30), ml: 500);
        expect(await repo.lastWaterMl(), 500);
        expect((await repo.waterOn('2026-11-25')).single.ml, 500);
        expect(await repo.waterBetween('2026-11-24', '2026-11-25'), hasLength(2));
        await repo.deleteWater(id1);
        expect(await repo.waterOn('2026-11-24'), isEmpty);
        await repo.close();
      }
    });
  });

  group('việc 5: sản phẩm, thành phần, hộp, updateDose và archiveProduct', () {
    test('sửa số lượng khi chưa có hộp nào: phần thiếu kèm dấu chưa có hộp; hộp đã hết thì không', () async {
      final repo = memoryJournalRepository();
      final pid = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
      final at = DateTime(2026, 12, 17, 8);
      DoseInput dose(int product) =>
          DoseInput(at: at, productId: product, kind: DoseKind.extra, servings: 1, packVersion: 'v', lines: const []);
      Future<DoseRecorded> edit(DoseResult r) async => await repo.updateDose(
        UpdateDoseInput(doseId: (r as DoseRecorded).id, servings: 3, at: at, packVersion: 'v', lines: const []),
      ) as DoseRecorded;

      final none = await edit(await repo.recordDose(dose(pid)));
      expect((none.shortfall, none.noBoxes), (3, true));

      final other = await repo.addProduct('Magie', CountUnit.tablet, 1);
      await repo.addBox(other, 1);
      final enough = await repo.recordDose(dose(other)) as DoseRecorded;
      expect((enough.shortfall, enough.noBoxes), (0, false));
      final empty = await edit(enough);
      expect((empty.shortfall, empty.noBoxes), (2, false));
    });

    test('sửa giờ, tên, dòng chất mà giữ số lượng thì không đụng kho; đổi số lượng thì tính lại', () async {
      final repo = memoryJournalRepository();
      final pid = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
      final at = DateTime(2026, 12, 17, 8);
      // Ghi 2 viên khi chưa có hộp, rồi thêm hộp 40 viên (số người dùng vừa đếm).
      final rec = await repo.recordDose(
        DoseInput(at: at, productId: pid, kind: DoseKind.extra, servings: 2, packVersion: 'v', lines: const []),
      );
      final id = (rec as DoseRecorded).id;
      expect((rec.shortfall, rec.noBoxes), (2, true), reason: 'chưa thêm hộp nào');
      final box = await repo.addBox(pid, 40);
      Future<DoseRecorded> edit(double servings, DateTime when) async => await repo.updateDose(
        UpdateDoseInput(doseId: id, name: 'Kẽm', servings: servings, at: when, packVersion: 'v', lines: const []),
      ) as DoseRecorded;
      Future<double> left() async => (await repo.boxesOf(pid)).firstWhere((b) => b.id == box).remaining;

      expect((await edit(2, DateTime(2026, 12, 17, 9))).shortfall, 0);
      expect(await left(), 40);
      final moved = (await repo.dosesOn('2026-12-17')).single;
      expect((moved.at, moved.deductions.length), (DateTime(2026, 12, 17, 9), 0));

      await edit(3, at);
      expect(await left(), 37);
      // Đã trừ 3 viên: đổi ngày giữ đúng phần đã trừ, kể cả khi hộp đó hết hạn.
      await repo.updateBox(box, remaining: 37, expiryMonth: '2026-11');
      await edit(3, DateTime(2026, 12, 16, 8));
      expect(await left(), 37);
      expect((await repo.dosesOn('2026-12-16')).single.deductions.single.amount, 3);
      await repo.deleteDose(id);
      expect(await left(), 40);
    });

    test('CRUD sản phẩm, barcode, thành phần không hồi tố lịch sử, hộp và listProducts', () async {
      final now = DateTime(2026, 11, 25, 10, 0);
      final driftRepo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now));
      final memRepo = memoryJournalRepository();

      for (final repo in <JournalRepository>[driftRepo, memRepo]) {
        final pid = await repo.addProduct('Canxi D3', CountUnit.tablet, 2, barcode: '893500123');
        expect((await repo.productByBarcode('893500123'))?.id, pid);

        await repo.saveProductIngredients(pid, const [
          IngredientDraft(
            nutrientId: 'calcium',
            form: 'calcium_carbonate',
            amountPerServing: 500,
            unit: 'mg',
            labelAmount: 1250,
            labelUnit: 'mg',
            isCompound: true,
            origin: IngredientOrigin.ocr,
            confirmed: true,
          ),
        ]);

        final bValid = await repo.addBox(pid, 10, expiryMonth: '2027-08');
        final bExpired = await repo.addBox(pid, 4, expiryMonth: '2026-09');
        final list = await repo.listProducts();
        expect(list.single.validRemaining, 10);
        expect(list.single.expiredRemaining, 4);
        expect(list.single.nearestExpiryMonth, '2027-08');
        // Chưa có lịch và 14 ngày qua chưa uống => không tính ngày dự kiến hết.
        expect(list.single.estimatedDaysLeft, isNull);
        expect(list.single.isLowStock, isFalse);

        // Ghi 1 lần uống với thành phần 500 mg Canxi.
        final rec = await repo.recordDose(
          DoseInput(
            at: now,
            productId: pid,
            kind: DoseKind.extra,
            servings: 1,
            packVersion: '2026.11.25-2',
            lines: const [
              IntakeLine(
                nutrientId: 'calcium',
                source: IntakeSource.supplement,
                form: 'calcium_carbonate',
                amounts: {'calcium': 500},
              ),
            ],
          ),
        );
        expect(rec, isA<DoseRecorded>());
        final doseId = (rec as DoseRecorded).id;
        expect(rec.shortfall, 0);

        // Đổi thành phần sang 600 mg: lần uống cũ phải giữ nguyên 500 mg!
        await repo.saveProductIngredients(pid, const [
          IngredientDraft(
            nutrientId: 'calcium',
            form: 'calcium_carbonate',
            amountPerServing: 600,
            unit: 'mg',
            labelAmount: 1500,
            labelUnit: 'mg',
            isCompound: true,
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ]);
        final oldDoses = await repo.dosesOn('2026-11-25');
        expect(oldDoses.single.lines.single.amounts['calcium'], 500);

        // updateDose từ 1 -> 6 khẩu phần (hoàn lại 2 viên về 10, cần 12 viên): thiếu 2 (shortfall = 2).
        final upd = await repo.updateDose(
          UpdateDoseInput(
            doseId: doseId,
            name: 'Canxi D3 Cập Nhật',
            servings: 6,
            at: now,
            packVersion: '2026.11.25-2',
            lines: const [
              IntakeLine(
                nutrientId: 'calcium',
                source: IntakeSource.supplement,
                form: 'calcium_carbonate',
                amounts: {'calcium': 3600},
              ),
            ],
          ),
        );
        expect(upd, isA<DoseRecorded>());
        expect((upd as DoseRecorded).shortfall, 2);
        expect((await repo.dosesOn('2026-11-25')).single.name, 'Canxi D3 Cập Nhật');

        // Sửa và xóa hộp hết hạn.
        await repo.updateBox(bExpired, remaining: 6, expiryMonth: '2026-10');
        expect((await repo.boxesOf(pid)).firstWhere((b) => b.id == bExpired).remaining, 6);
        await repo.deleteBox(bValid);

        // Lúc này chỉ còn hộp hết hạn (6 viên): updateDose với ask -> trả NeedsExpiredChoice, không sửa dose!
        final askUpd = await repo.updateDose(
          UpdateDoseInput(
            doseId: doseId,
            servings: 2,
            at: now,
            packVersion: '2026.11.25-2',
            lines: const [
              IntakeLine(
                nutrientId: 'calcium',
                source: IntakeSource.supplement,
                form: 'calcium_carbonate',
                amounts: {'calcium': 1200},
              ),
            ],
          ),
        );
        expect(askUpd, isA<NeedsExpiredChoice>());
        expect((await repo.dosesOn('2026-11-25')).single.servings, 6);
        expect((await repo.boxesOf(pid)).single.remaining, 6);

        // Chọn deduct -> trừ hộp hết hạn còn 2.
        final dedUpd = await repo.updateDose(
          UpdateDoseInput(
            doseId: doseId,
            servings: 2,
            at: now,
            packVersion: '2026.11.25-2',
            lines: const [
              IntakeLine(
                nutrientId: 'calcium',
                source: IntakeSource.supplement,
                form: 'calcium_carbonate',
                amounts: {'calcium': 1200},
              ),
            ],
            expiredBoxes: ExpiredBoxChoice.deduct,
          ),
        );
        expect(dedUpd, isA<DoseRecorded>());
        expect((await repo.boxesOf(pid)).single.remaining, 2);

        // updateProduct & archiveProduct
        await repo.updateProduct(
          pid,
          name: 'Canxi D3 Mới',
          countUnit: CountUnit.capsule,
          unitsPerServing: 2,
          barcode: '999',
        );
        expect((await repo.productDetail(pid)).product.name, 'Canxi D3 Mới');
        await repo.archiveProduct(pid);
        expect(await repo.listProducts(), isEmpty);
        expect((await repo.productByBarcode('999'))?.archived, isTrue, reason: 'mua lại, quét mã: thấy sản phẩm cũ');
        await repo.close();
      }
    });

    test('sản phẩm đã lưu trữ (đặc tả archived-products): số còn lại, lần đã uống; dùng lại thì lịch không chạy lại; '
        'mã vạch ưu tiên sản phẩm đang dùng', () async {
      final now = DateTime(2026, 11, 25, 10, 0);
      final repos = <JournalRepository>[
        memoryJournalRepository(),
        await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now)),
      ];
      await withClock(Clock.fixed(now), () async {
        for (final repo in repos) {
          expect(await repo.archivedProducts(), isEmpty);
          final d3 = await repo.addProduct('Vitamin D3', CountUnit.softgel, 1, barcode: '111');
          final b = await repo.addProduct('Vitamin B', CountUnit.tablet, 1);
          final zinc = await repo.addProduct('Kẽm', CountUnit.tablet, 1, barcode: '111');
          await repo.addBox(d3, 12, expiryMonth: '2027-08');
          await repo.addBox(d3, 5, expiryMonth: '2026-09');
          await repo.addSchedule(d3, 480, 1, validFrom: '2026-11-20');
          for (final day in [3, 1, 28]) {
            await repo.recordDose(
              DoseInput(
                at: DateTime(2026, day == 28 ? 10 : 11, day, 8),
                productId: d3,
                kind: DoseKind.extra,
                servings: 1,
                packVersion: testPack,
                lines: const [],
              ),
            );
          }
          await repo.archiveProduct(d3);
          await repo.archiveProduct(b);

          final archived = await repo.archivedProducts();
          expect([for (final a in archived) a.product.name], ['Vitamin D3', 'Vitamin B']);
          final first = archived.first;
          expect(
            (first.product.archived, first.doseCount, first.firstDay, first.lastDay),
            (true, 3, '2026-10-28', '2026-11-03'),
          );
          expect(first.validRemaining, 9, reason: '12 viên còn hạn, đã uống 3; hộp hết hạn không tính');
          expect((archived.last.doseCount, archived.last.firstDay, archived.last.lastDay), (0, null, null));

          expect((await repo.productByBarcode('111'))?.id, zinc, reason: 'đang dùng trước');
          await repo.archiveProduct(zinc);
          expect((await repo.productByBarcode('111'))?.id, zinc, reason: 'cùng đã lưu trữ thì mới thêm trước');

          await repo.unarchiveProduct(d3);
          expect([for (final p in await repo.listProducts()) p.product.name], ['Vitamin D3']);
          expect((await repo.archivedProducts()).map((a) => a.product.id), isNot(contains(d3)));
          expect((await repo.productByBarcode('111'))?.id, d3);
          expect(await repo.schedulesOn('2026-11-25'), isEmpty, reason: 'lịch đã kết thúc lúc lưu trữ');
          expect((await repo.schedulesFrom('2026-11-25')).where((s) => scheduleNotEnded(s, '2026-11-25')), isEmpty);
          await expectLater(repo.unarchiveProduct(9999), throwsStateError);
          await repo.close();
        }
      });
    });

    test(
      'xóa hẳn sản phẩm (đặc tả product-delete), đang dùng hay đã lưu trữ: lần uống ở lại thành lần ghi một lần mang '
      'tên, lượng chất giữ nguyên; thành phần, hộp, lịch, lần theo lịch bị xóa',
      () async {
        final now = DateTime(2026, 11, 25, 10, 0);
        final repos = <JournalRepository>[
          memoryJournalRepository(),
          await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now)),
        ];
        await withClock(Clock.fixed(now), () async {
          for (final (repo, archived) in [for (final r in repos) (r, r == repos.first)]) {
            final iron = await repo.addProduct('Sắt 18', CountUnit.tablet, 1);
            final other = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
            await repo.saveProductIngredients(iron, const [IngredientDraft(nutrientId: 'iron', amountPerServing: 18)]);
            await repo.addBox(iron, 30);
            await repo.addBox(other, 10);
            final sched = await repo.addSchedule(iron, 480, 1, validFrom: '2026-11-20');
            final taken = await repo.recordDose(
              DoseInput(
                at: DateTime(2026, 11, 25, 8),
                productId: iron,
                kind: DoseKind.scheduled,
                servings: 2,
                packVersion: testPack,
                lines: [line('iron', 36, source: IntakeSource.supplement)],
                occurrence: OccurrenceRef(sched, '2026-11-25'),
              ),
            );
            final takenId = (taken as DoseRecorded).id;
            await repo.skipOccurrence(OccurrenceRef(sched, '2026-11-24'));

            if (archived) await repo.archiveProduct(iron);
            await repo.deleteProduct(iron);

            await expectLater(repo.productById(iron), throwsStateError);
            expect(await repo.archivedProducts(), isEmpty);
            expect(await repo.boxesOf(iron), isEmpty);
            expect(await repo.schedulesFrom('2026-11-01'), isEmpty);
            expect(await repo.occurrencesOn('2026-11-25'), isEmpty);
            expect(await repo.occurrencesOn('2026-11-24'), isEmpty);
            final dose = (await repo.dosesOn('2026-11-25')).single;
            expect(
              (dose.id, dose.productId, dose.name, dose.kind, dose.servings, dose.deductions.length),
              (takenId, null, 'Sắt 18', DoseKind.oneOff, 2.0, 0),
            );
            expect([for (final l in dose.lines) (l.nutrientId, l.amounts['iron'])], [('iron', 36.0)]);
            expect((await repo.boxesOf(other)).single.remaining, 10, reason: 'sản phẩm khác không đổi');
            await expectLater(repo.deleteProduct(iron), throwsStateError, reason: 'không còn');
            await expectLater(repo.deleteProduct(9999), throwsStateError);
            await repo.close();
          }
        });
      },
    );

    test('archiveProduct trên Drift đóng lịch đang mở bằng valid_to = today', () async {
      final now = DateTime(2026, 11, 25, 10, 0);
      final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now));
      final pid = await repo.addProduct('Magie', CountUnit.tablet, 1);
      await repo.addSchedule(pid, 480, 1, validFrom: '2026-11-20');
      expect(await repo.schedulesOn('2026-11-25'), hasLength(1));

      await repo.archiveProduct(pid);
      expect(await repo.schedulesOn('2026-11-25'), isEmpty);
      await repo.close();
    });

    test('lưu trữ sản phẩm có lịch bắt đầu sau hôm nay (đổi từ ngày mai, tạm dừng): đóng lịch, không lỗi', () async {
      final now = DateTime(2026, 11, 25, 10, 0);
      final repos = <JournalRepository>[
        memoryJournalRepository(),
        await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now)),
      ];
      await withClock(Clock.fixed(now), () async {
        for (final repo in repos) {
          final pid = await repo.addProduct('Magie', CountUnit.tablet, 1);
          await repo.addSchedule(pid, 480, 1, validFrom: '2026-11-20');
          await repo.addSchedule(pid, 1200, 1, validFrom: '2026-12-02');
          await repo.archiveProduct(pid);
          expect(await repo.schedulesOn('2026-11-25'), isEmpty);
          // Lịch chưa bắt đầu đóng ngay ở ngày bắt đầu: không ngày nào còn hiệu lực.
          expect(await repo.schedulesOn('2026-12-02'), isEmpty);
          expect([for (final s in await repo.schedulesFrom('2026-11-25')) scheduleNotEnded(s, '2026-11-25')], [false]);
          await repo.close();
        }
      });
    });

    test(
      'lịch theo thứ (đợt 3): chỉ có vào các thứ đã chọn; kết thúc thì hết; không giờ cố định giữ giờ nhắc',
      () async {
        final now = DateTime(2026, 12, 7, 10, 0); // thứ hai
        final repos = <JournalRepository>[
          memoryJournalRepository(),
          await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now)),
        ];
        await withClock(Clock.fixed(now), () async {
          for (final repo in repos) {
            final pid = await repo.addProduct('Sắt', CountUnit.tablet, 1);
            // Thứ 2, 4, 6 (bit 0, 2, 4), đến hết thứ sáu 11/12 (validTo = ngày sau).
            const mask = 1 | 4 | 16;
            final id = await repo.addSchedule(
              pid,
              420,
              1,
              validFrom: '2026-12-07',
              validTo: '2026-12-12',
              weekdays: mask,
            );
            final any = await repo.addSchedule(pid, 1200, 2, validFrom: '2026-12-07', anytime: true, remind: false);
            Future<List<int>> ids(String day) async => [for (final s in await repo.schedulesOn(day)) s.id];
            expect(await ids('2026-12-07'), [id, any], reason: 'thứ hai');
            expect(await ids('2026-12-08'), [any], reason: 'thứ ba không có lịch theo thứ');
            expect(await ids('2026-12-09'), [id, any], reason: 'thứ tư');
            expect(await ids('2026-12-11'), [id, any], reason: 'thứ sáu, ngày cuối');
            expect(await ids('2026-12-14'), [any], reason: 'thứ hai sau ngày kết thúc');
            final s = (await repo.schedulesOn('2026-12-07')).singleWhere((s) => s.id == any);
            expect((s.anytime, s.remind, s.daily, s.timeOfDay, s.servings), (true, false, true, 1200, 2.0));
            expect((await repo.schedulesOn('2026-12-07')).first.weekdays, mask);
            await repo.close();
          }
        });
      },
    );

    test(
      'sửa lịch theo thứ: lịch mới giữ thứ, kiểu, ngày kết thúc; đổi được từng thứ; lịch chưa bắt đầu sửa thẳng',
      () async {
        final now = DateTime(2026, 12, 7, 10, 0);
        final repos = <JournalRepository>[
          memoryJournalRepository(),
          await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now)),
        ];
        await withClock(Clock.fixed(now), () async {
          for (final repo in repos) {
            final pid = await repo.addProduct('Sắt', CountUnit.tablet, 1);
            final id = await repo.addSchedule(pid, 420, 1, validFrom: '2026-12-01', validTo: '2027-01-01', weekdays: 5);
            final change = await repo.updateSchedule(id, servings: 2, today: '2026-12-07');
            final all = await repo.schedulesFrom('2026-12-07');
            final next = all.singleWhere((s) => s.id == change.newScheduleId);
            expect((next.weekdays, next.validTo, next.servings, next.validFrom), (5, '2027-01-01', 2.0, '2026-12-07'));

            // Đổi thứ và bỏ ngày kết thúc.
            final c2 = await repo.updateSchedule(
              next.id,
              weekdays: 2,
              end: const ScheduleEnd(null),
              today: '2026-12-07',
            );
            final n2 = (await repo.schedulesFrom('2026-12-07')).singleWhere((s) => s.id == c2.newScheduleId);
            expect(n2.weekdays, 2);
            expect(n2.validTo, isNull);
            // Chuyển sang không giờ cố định có nhắc lúc 20:00.
            final c3 = await repo.updateSchedule(
              n2.id,
              anytime: true,
              remind: true,
              timeOfDay: 1200,
              today: '2026-12-07',
            );
            final n3 = (await repo.schedulesFrom('2026-12-07')).singleWhere((s) => s.id == c3.newScheduleId);
            expect((n3.anytime, n3.remind, n3.timeOfDay, n3.weekdays), (true, true, 1200, 2));

            // Lịch đã kết thúc từ trước thì không sửa được.
            final done = await repo.addSchedule(pid, 600, 1, validFrom: '2026-11-01', validTo: '2026-12-01');
            await expectLater(repo.updateSchedule(done, servings: 3, today: '2026-12-07'), throwsStateError);

            // Lịch chưa tới ngày bắt đầu: bản cũ thành rỗng, bản mới bắt đầu đúng ngày đó.
            final future = await repo.addSchedule(pid, 900, 1, validFrom: '2026-12-20', weekdays: 8);
            final c4 = await repo.updateSchedule(future, servings: 4, today: '2026-12-07');
            expect(c4.effectiveFrom, '2026-12-20');
            final n4 = (await repo.schedulesFrom('2026-12-07')).singleWhere((s) => s.id == c4.newScheduleId);
            expect((n4.weekdays, n4.servings, n4.validFrom), (8, 4.0, '2026-12-20'));
            await repo.close();
          }
        });
      },
    );

    test('lịch một lần (đặc tả planner, đợt 2): hiệu lực đúng một ngày, hôm sau không còn trong lịch', () async {
      final now = DateTime(2026, 11, 25, 10, 0);
      final repos = <JournalRepository>[
        memoryJournalRepository(),
        await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => now)),
      ];
      await withClock(Clock.fixed(now), () async {
        for (final repo in repos) {
          final pid = await repo.addProduct('Magie', CountUnit.tablet, 1);
          final id = await repo.addSchedule(pid, 21 * 60 + 30, 1, validFrom: '2026-11-25', validTo: '2026-11-26');
          expect([for (final s in await repo.schedulesOn('2026-11-25')) s.id], [id]);
          expect(await repo.schedulesOn('2026-11-26'), isEmpty);
          expect(await repo.schedulesFrom('2026-11-26'), isEmpty);
          expect([for (final s in await repo.schedulesFrom('2026-11-25')) s.validTo], ['2026-11-26']);
          // Bỏ ngay (Hoàn tác "Đặt nhắc"): chưa đánh dấu thì không còn ngày nào hiệu lực.
          await repo.endSchedule(id, today: '2026-11-25');
          expect(await repo.schedulesOn('2026-11-25'), isEmpty);
          await repo.close();
        }
      });
    });

    test(
      'endSchedule, relinkDoseOccurrence, settings, notificationConsent trên cả Drift tệp và trong bộ nhớ',
      () async {
        final repos = <JournalRepository>[
          memoryJournalRepository(),
          await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => DateTime(2026, 11, 26, 9, 0))),
        ];
        for (final repo in repos) {
          final s0 = await repo.loadDayTimesSettings();
          expect(s0.breakfast, 420);
          expect(s0.dayTimesConfirmed, isFalse);
          expect(s0.showTipCard, isTrue);
          expect(s0.hasBreakfast, isTrue);
          expect(s0.hasLunch, isTrue);
          expect(s0.hasDinner, isTrue);
          expect(s0.reminderShowDetails, isTrue, reason: 'mặc định bật hiện tên sản phẩm (07/12/2026)');

          await repo.saveDayTimesSettings(
            s0.copyWith(
              breakfast: 450,
              dayTimesConfirmed: true,
              showTipCard: false,
              hasBreakfast: false,
              hasLunch: false,
              hasDinner: false,
              reminderShowDetails: false,
            ),
          );
          final s1 = await repo.loadDayTimesSettings();
          expect(s1.breakfast, 450);
          expect(s1.dayTimesConfirmed, isTrue);
          expect(s1.showTipCard, isFalse);
          expect(s1.hasBreakfast, isFalse);
          expect(s1.hasLunch, isFalse);
          expect(s1.hasDinner, isFalse);
          expect(s1.reminderShowDetails, isFalse);

          await repo.saveShowTipCard(true);
          expect((await repo.loadDayTimesSettings()).showTipCard, isTrue);

          expect(await repo.latestNotificationConsent(), isNull);
          await repo.grantNotificationConsent('notif-1');
          expect((await repo.latestNotificationConsent())?.contentVersion, 'notif-1');
          await repo.withdrawNotificationConsent();
          expect(await repo.latestNotificationConsent(), isNull);

          final pid = await repo.addProduct('Canxi D3', CountUnit.tablet, 1);
          final sid1 = await repo.addSchedule(pid, 480, 1, validFrom: '2026-11-20');
          final sid2 = await repo.addSchedule(pid, 1200, 1, validFrom: '2026-11-20');
          expect(await repo.schedulesOn('2026-11-26'), hasLength(2));

          // Kho = 0 vẫn ghi được lần uống theo lịch và tính vào giới hạn.
          final rec = await repo.recordDose(
            DoseInput(
              at: DateTime(2026, 11, 26, 8, 5),
              productId: pid,
              name: 'Canxi D3',
              kind: DoseKind.scheduled,
              servings: 1,
              packVersion: '1',
              lines: const [],
              occurrence: OccurrenceRef(sid1, '2026-11-26'),
            ),
          );
          expect(rec, isA<DoseRecorded>());
          final doseId = (rec as DoseRecorded).id;
          expect((await repo.occurrencesOn('2026-11-26')).single.scheduleId, sid1);

          // Chuyển occurrence sang sid2.
          await repo.relinkDoseOccurrence(doseId, OccurrenceRef(sid2, '2026-11-26'));
          expect((await repo.occurrencesOn('2026-11-26')).single.scheduleId, sid2);

          // endSchedule trên lịch chưa đánh dấu (sid1) đóng ngay hôm nay; đã đánh dấu (sid2) đóng từ ngày mai.
          await repo.endSchedule(sid1, today: '2026-11-26');
          await repo.endSchedule(sid2, today: '2026-11-26');
          expect((await repo.schedulesOn('2026-11-26')).map((s) => s.id), [sid2]);
          expect(await repo.schedulesOn('2026-11-27'), isEmpty);

          await repo.saveProductIngredients(pid, const [
            IngredientDraft(
              nutrientId: 'calcium',
              form: 'calcium_carbonate',
              amountPerServing: 500,
              unit: 'mg',
              labelAmount: 1250,
              labelUnit: 'mg',
              isCompound: true,
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
          ]);
          final allIng = await repo.allProductIngredients();
          expect(allIng[pid]?.single.nutrientId, 'calcium');

          await repo.close();
        }
      },
    );
  });
}
