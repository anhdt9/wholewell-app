import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Xóa ngay, có Hoàn tác (đặc tả ui-dong-bo): `deleteEntry` chép lại đúng mục đã xóa, `restoreEntry` làm lại như cũ.
void main() {
  for (final kind in ['drift', 'memory']) {
    group('deleteEntry / restoreEntry ($kind)', () {
      Future<JournalRepository> repo() async =>
          kind == 'drift' ? createdRepo(testOpener(tempDir(), FakeSecureKeyStore())) : InMemoryJournalRepository();

      const day = '2026-11-24';
      final at = DateTime(2026, 11, 24, 8, 5);

      const supplement = [
        IntakeLine(
          nutrientId: 'folate',
          source: IntakeSource.supplement,
          form: 'folicAcid',
          labelAmount: 400,
          labelUnit: 'ug',
          amounts: {'folate': 680},
          ulAmounts: {'folate': 400},
        ),
        IntakeLine(freeName: 'Chiết xuất', source: IntakeSource.supplement, uncertain: true, amounts: {}),
      ];

      // Record so sánh Map theo định danh: so bằng chuỗi.
      List<String> lineValues(List<IntakeLine> lines) => [
        for (final l in lines)
          '${l.nutrientId} ${l.freeName} ${l.labelAmount} ${l.amounts} ${l.ulAmounts} ${l.uncertain}',
      ];

      test('món: xóa rồi Hoàn tác trả đúng mã, giờ, bữa, khẩu phần, dòng chất', () async {
        final j = await repo();
        final id = await j.addFood(
          food('Sữa', at, supplement, meal: Meal.lunch, qty: 200, unit: 'ml', basis: 100, sugarKnown: false),
        );
        final before = (await j.foodsOn(day)).single;

        final deleted = (await j.deleteEntry(JournalEntryKind.food, id))!;
        expect((deleted.kind, deleted.id), (JournalEntryKind.food, id));
        expect(await j.foodsOn(day), isEmpty);

        expect(await j.restoreEntry(deleted), id);
        final back = (await j.foodsOn(day)).single;
        expect(
          (back.id, back.at, back.day, back.meal, back.name, back.portionQty, back.portionUnit, back.labelBasisQty),
          (id, before.at, day, Meal.lunch, 'Sữa', 200.0, 'ml', 100.0),
        );
        expect((back.addedSugarKnown, back.packVersion), (false, testPack));
        expect(lineValues(back.lines), lineValues(before.lines));
      });

      test('mã cũ đã có mục mới dùng: Hoàn tác thêm lại với mã khác, không đè mục mới', () async {
        final j = await repo();
        final first = await j.addFood(food('Cơm', at, [line('protein', 4)]));
        final deleted = (await j.deleteEntry(JournalEntryKind.food, first))!;
        final second = await j.addFood(food('Phở', at, [line('protein', 20)]));

        final restored = await j.restoreEntry(deleted);

        expect(restored, isNot(second));
        final foods = await j.foodsOn(day);
        expect(
          {for (final f in foods) f.id: (f.name, f.lines.single.amounts['protein'])},
          {restored: ('Cơm', 4.0), second: ('Phở', 20.0)},
        );
      });

      test('nước và buổi tập: xóa rồi Hoàn tác', () async {
        final j = await repo();
        final water = await j.addWater(at, 350);
        final workout = await j.addWorkout(at, const WorkoutEntry(activityCode: '17190', minutes: 30, day: day));

        final w = (await j.deleteEntry(JournalEntryKind.water, water))!;
        final k = (await j.deleteEntry(JournalEntryKind.workout, workout))!;
        expect(await j.waterOn(day), isEmpty);
        expect(await j.workoutsOn(day), isEmpty);

        await j.restoreEntry(w);
        await j.restoreEntry(k);

        final backWater = (await j.waterOn(day)).single;
        expect((backWater.id, backWater.at, backWater.ml), (water, at, 350.0));
        final backWorkout = (await j.workoutsOn(day)).single;
        expect(
          (backWorkout.id, backWorkout.startAt, backWorkout.workout.activityCode, backWorkout.workout.minutes),
          (workout, at, '17190', 30.0),
        );
      });

      Future<({JournalRepository j, int product, int old, int fresh, int schedule, int dose})> dosed() async {
        final j = await repo();
        final product = await j.addProduct('Folate', CountUnit.tablet, 1);
        final old = await j.addBox(product, 2, expiryMonth: '2026-12');
        final fresh = await j.addBox(product, 10, expiryMonth: '2027-06');
        final schedule = await j.addSchedule(product, 8 * 60, 3, validFrom: '2026-11-01');
        final r = await j.recordDose(
          DoseInput(
            at: at,
            productId: product,
            name: 'Folate',
            kind: DoseKind.scheduled,
            servings: 3,
            packVersion: testPack,
            lines: supplement,
            occurrence: OccurrenceRef(schedule, day),
          ),
        ) as DoseRecorded;
        return (j: j, product: product, old: old, fresh: fresh, schedule: schedule, dose: r.id);
      }

      Future<Map<int, double>> stock(JournalRepository j, int product) async => {
        for (final b in await j.boxesOf(product)) b.id: b.remaining,
      };

      test('lần uống: xóa trả kho, bỏ đánh dấu; Hoàn tác trừ lại đúng hộp, đánh dấu lại đúng lần theo lịch', () async {
        final s = await dosed();
        expect(await stock(s.j, s.product), {s.old: 0.0, s.fresh: 9.0});
        final before = (await s.j.dosesOn(day)).single;

        final deleted = (await s.j.deleteEntry(JournalEntryKind.dose, s.dose))!;
        expect(await s.j.dosesOn(day), isEmpty);
        expect(await stock(s.j, s.product), {s.old: 2.0, s.fresh: 10.0});
        expect(await s.j.occurrencesOn(day), isEmpty);

        expect(await s.j.restoreEntry(deleted), s.dose);
        final back = (await s.j.dosesOn(day)).single;
        expect(
          (back.id, back.at, back.productId, back.name, back.kind, back.servings, back.packVersion),
          (s.dose, before.at, s.product, 'Folate', DoseKind.scheduled, 3.0, testPack),
        );
        expect(lineValues(back.lines), lineValues(supplement));
        expect({for (final d in back.deductions) d.boxId: d.amount}, {s.old: 2.0, s.fresh: 1.0});
        expect(await stock(s.j, s.product), {s.old: 0.0, s.fresh: 9.0});
        final occ = (await s.j.occurrencesOn(day)).single;
        expect((occ.scheduleId, occ.status, occ.doseEntryId), (s.schedule, OccurrenceStatus.taken, s.dose));
      });

      test('Hoàn tác sau khi hộp bị xóa hoặc còn ít hơn: bỏ hộp đã xóa, không trừ quá số còn', () async {
        final s = await dosed();
        final deleted = (await s.j.deleteEntry(JournalEntryKind.dose, s.dose))!;
        await s.j.deleteBox(s.old);
        await s.j.updateBox(s.fresh, remaining: 0.5, expiryMonth: '2027-06');

        final id = await s.j.restoreEntry(deleted);

        expect(await stock(s.j, s.product), {s.fresh: 0.0});
        final back = (await s.j.dosesOn(day)).single;
        expect(back.id, id);
        expect({for (final d in back.deductions) d.boxId: d.amount}, {s.fresh: 0.5});
      });

      test('Hoàn tác khi lần theo lịch đã có lần uống khác: giữ lần mới; đã bấm Bỏ qua thì trả lại đã uống', () async {
        final s = await dosed();
        final deleted = (await s.j.deleteEntry(JournalEntryKind.dose, s.dose))!;
        final other = await s.j.recordDose(
          DoseInput(
            at: DateTime(2026, 11, 24, 9),
            productId: s.product,
            kind: DoseKind.scheduled,
            servings: 1,
            packVersion: testPack,
            lines: supplement,
            occurrence: OccurrenceRef(s.schedule, day),
          ),
        ) as DoseRecorded;

        final restored = await s.j.restoreEntry(deleted);

        expect(restored, isNot(other.id));
        expect([for (final d in await s.j.dosesOn(day)) d.id], unorderedEquals([restored, other.id]));
        expect((await s.j.occurrencesOn(day)).single.doseEntryId, other.id);

        final again = (await s.j.deleteEntry(JournalEntryKind.dose, other.id))!;
        await s.j.skipOccurrence(OccurrenceRef(s.schedule, day));
        final back = await s.j.restoreEntry(again);
        final occ = (await s.j.occurrencesOn(day)).single;
        expect((occ.status, occ.doseEntryId), (OccurrenceStatus.taken, back));
      });

      test('hộp: xóa rồi Hoàn tác trả đúng mã, số còn, hạn và dòng trừ kho; xóa lần uống sau đó trả lại kho', () async {
        final s = await dosed();
        final before = (await s.j.boxesOf(s.product)).firstWhere((b) => b.id == s.fresh);

        final deleted = (await s.j.deleteBox(s.fresh))!;
        expect(deleted.id, s.fresh);
        expect(await stock(s.j, s.product), {s.old: 0.0});
        Future<Map<int, double>> links() async => {
          for (final d in (await s.j.dosesOn(day)).single.deductions) d.boxId: d.amount,
        };
        expect(await links(), {s.old: 2.0});

        expect(await s.j.restoreBox(deleted), s.fresh);
        final back = (await s.j.boxesOf(s.product)).firstWhere((b) => b.id == s.fresh);
        expect((back.remaining, back.expiryMonth), (before.remaining, before.expiryMonth));
        expect(await links(), {s.old: 2.0, s.fresh: 1.0});

        await s.j.deleteDose(s.dose);
        expect(await stock(s.j, s.product), {s.old: 2.0, s.fresh: 10.0});
      });

      test(
        'hộp không còn: null; khôi phục hai lần hoặc bản của kho khác: lỗi; lần uống đã xóa thì bỏ dòng trừ',
        () async {
          final s = await dosed();
          expect(await s.j.deleteBox(999999), isNull);
          final deleted = (await s.j.deleteBox(s.fresh))!;
          expect(await s.j.deleteBox(s.fresh), isNull);
          await s.j.deleteDose(s.dose);

          await expectLater((await repo()).restoreBox(deleted), throwsArgumentError);
          await s.j.restoreBox(deleted);
          await expectLater(s.j.restoreBox(deleted), throwsStateError);
          expect(await stock(s.j, s.product), {s.old: 2.0, s.fresh: 9.0});
        },
      );

      test('mục không còn: null; khôi phục hai lần hoặc bản của kho khác: lỗi, không thêm mục', () async {
        final j = await repo();
        expect(await j.deleteEntry(JournalEntryKind.food, 999), isNull);
        final id = await j.addWater(at, 200);
        final deleted = (await j.deleteEntry(JournalEntryKind.water, id))!;
        expect(await j.deleteEntry(JournalEntryKind.water, id), isNull);

        await expectLater((await repo()).restoreEntry(deleted), throwsArgumentError);
        await j.restoreEntry(deleted);
        await expectLater(j.restoreEntry(deleted), throwsStateError);
        expect(await j.waterOn(day), hasLength(1));
      });
    });
  }
}
