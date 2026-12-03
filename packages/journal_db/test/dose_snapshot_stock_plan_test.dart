import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Rà soát logic 03/12/2026: mục 2 (Hoàn tác sau khi sửa trả lại đúng lần uống cũ) và mục 7 (một quy tắc trừ kho).
void main() {
  group('planStockDeduction', () {
    final at = DateTime(2026, 12, 3, 9);
    StockBox box(int id, double remaining, String? expiry) => StockBox(id, 1, remaining, expiry);

    test('hộp hợp lệ hết hạn sớm trước, hộp không ghi hạn sau cùng, cùng hạn giữ thứ tự đầu vào', () {
      final plan = planStockDeduction(
        boxes: [box(1, 5, null), box(2, 2, '2027-05'), box(3, 2, '2027-01'), box(4, 2, '2027-01')],
        need: 8,
        at: at,
        choice: ExpiredBoxChoice.ask,
      );
      expect(plan, isA<StockPlanReady>());
      final ready = plan as StockPlanReady;
      expect([for (final d in ready.deductions) (d.boxId, d.amount)], [(3, 2.0), (4, 2.0), (2, 2.0), (1, 2.0)]);
      expect(ready.shortfall, 0);
    });

    test('còn hộp hợp lệ thì không lấn sang hộp hết hạn, ghi phần thiếu; hết hạn trong tháng vẫn dùng được', () {
      final plan = planStockDeduction(
        boxes: [box(1, 9, '2026-11'), box(2, 1, '2026-12'), box(3, 0, '2027-01')],
        need: 3,
        at: at,
        choice: ExpiredBoxChoice.deduct,
      ) as StockPlanReady;
      expect([for (final d in plan.deductions) (d.boxId, d.amount)], [(2, 1.0)]);
      expect(plan.shortfall, 2);
    });

    test('chỉ còn hộp hết hạn: hỏi, trừ hay không trừ theo lựa chọn; không còn hộp nào thì thiếu cả', () {
      final boxes = [box(1, 4, '2026-10'), box(2, 4, '2026-09')];
      expect(
        planStockDeduction(boxes: boxes, need: 2, at: at, choice: ExpiredBoxChoice.ask),
        isA<StockPlanNeedsChoice>(),
      );
      final deduct =
          planStockDeduction(boxes: boxes, need: 5, at: at, choice: ExpiredBoxChoice.deduct) as StockPlanReady;
      expect([for (final d in deduct.deductions) (d.boxId, d.amount)], [(2, 4.0), (1, 1.0)]);
      final skip = planStockDeduction(boxes: boxes, need: 2, at: at, choice: ExpiredBoxChoice.skip) as StockPlanReady;
      expect(skip.deductions, isEmpty);
      expect(skip.shortfall, 2);
      final none = planStockDeduction(boxes: const [], need: 2, at: at, choice: ExpiredBoxChoice.ask) as StockPlanReady;
      expect(none.shortfall, 2);
    });
  });

  for (final kind in ['drift', 'memory']) {
    group('doseSnapshot / restoreDose ($kind)', () {
      Future<JournalRepository> repo() async =>
          kind == 'drift' ? createdRepo(testOpener(tempDir(), FakeSecureKeyStore())) : InMemoryJournalRepository();

      const vitD = [
        IntakeLine(nutrientId: 'vitD', source: IntakeSource.supplement, amounts: {'vitD': 100.4}),
      ];
      const vitD3 = [
        IntakeLine(nutrientId: 'vitD', source: IntakeSource.supplement, amounts: {'vitD': 300}),
      ];

      test(
        'sửa giờ, khẩu phần, dòng chất, bỏ gắn lịch rồi trả về: đúng ID, giờ, dòng chất, lịch và từng hộp',
        () async {
          final j = await repo();
          final pid = await j.addProduct('D3', CountUnit.softgel, 1);
          final b1 = await j.addBox(pid, 2, expiryMonth: '2026-12');
          final b2 = await j.addBox(pid, 10, expiryMonth: '2027-06');
          final sid = await j.addSchedule(pid, 8 * 60, 3, validFrom: '2026-11-01');
          final at = DateTime(2026, 11, 24, 8, 5);
          final r = await j.recordDose(
            DoseInput(
              at: at,
              productId: pid,
              name: 'D3',
              kind: DoseKind.scheduled,
              servings: 3,
              packVersion: testPack,
              lines: vitD,
              occurrence: OccurrenceRef(sid, '2026-11-24'),
            ),
          ) as DoseRecorded;
          Future<Map<int, double>> stock() async => {
            for (final b in (await j.productDetail(pid)).boxes) b.id: b.remaining,
          };
          final stockBefore = await stock();
          expect(stockBefore, {b1: 0.0, b2: 9.0});

          final snap = (await j.doseSnapshot(r.id))!;
          expect(snap.occurrence?.scheduleId, sid);

          await j.updateDose(
            UpdateDoseInput(
              doseId: r.id,
              servings: 1,
              at: DateTime(2026, 11, 24, 14),
              packVersion: 'other',
              lines: vitD3,
            ),
          );
          await j.relinkDoseOccurrence(r.id, null);
          expect(await stock(), {b1: 1.0, b2: 10.0});

          await j.restoreDose(snap);

          final back = (await j.dosesOn('2026-11-24')).single;
          expect(back.id, r.id);
          expect(back.at, at);
          expect(back.servings, 3);
          expect(back.kind, DoseKind.scheduled);
          expect(back.packVersion, testPack);
          expect(back.lines.single.amounts['vitD'], 100.4);
          expect({for (final d in back.deductions) d.boxId: d.amount}, {b1: 2.0, b2: 1.0});
          expect(await stock(), stockBefore);
          final occ = (await j.occurrencesOn('2026-11-24')).single;
          expect((occ.scheduleId, occ.doseEntryId, occ.status), (sid, r.id, OccurrenceStatus.taken));
        },
      );

      test('lần uống đã bị xóa: StateError, không ghi gì', () async {
        final j = await repo();
        final r = await j.recordDose(
          DoseInput(
            at: DateTime(2026, 11, 24, 9),
            kind: DoseKind.oneOff,
            servings: 1,
            packVersion: testPack,
            lines: vitD,
          ),
        ) as DoseRecorded;
        final snap = (await j.doseSnapshot(r.id))!;
        await j.deleteDose(r.id);
        expect(await j.doseSnapshot(r.id), isNull);
        await expectLater(j.restoreDose(snap), throwsStateError);
        expect(await j.dosesOn('2026-11-24'), isEmpty);
      });
    });
  }
}
