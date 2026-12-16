// Sửa số đơn vị mỗi khẩu phần của sản phẩm đang dùng (đặc tả product-serving-edit).
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime(2026, 12, 16, 10);
  const today = '2026-12-16';
  const yesterday = '2026-12-15';

  DoseInput dose(int productId, DateTime at, double servings) => DoseInput(
    at: at,
    productId: productId,
    kind: DoseKind.extra,
    servings: servings,
    packVersion: 'test',
    lines: const [
      IntakeLine(nutrientId: 'vitC', source: IntakeSource.supplement, form: '', amounts: {'vitC': 2000}),
    ],
    expiredBoxes: ExpiredBoxChoice.deduct,
  );

  test('đổi số đơn vị mỗi khẩu phần: lịch và lần đã uống giữ số viên; lượng chất, trừ kho, hộp không đổi', () async {
    await withClock(Clock.fixed(now), () async {
      final repo = memoryJournalRepository();
      // Điền nhầm 1 viên mỗi khẩu phần; lịch 2 viên, đã uống 2 viên hôm qua.
      final pid = await repo.addProduct('Vitamin C', CountUnit.tablet, 1);
      final other = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
      await repo.addBox(pid, 60);
      await repo.addSchedule(pid, 480, 2, validFrom: yesterday);
      await repo.addSchedule(other, 480, 1, validFrom: yesterday);
      expect(await repo.recordDose(dose(pid, DateTime(2026, 12, 15, 8), 2)), isA<DoseRecorded>());
      expect(await repo.recordDose(dose(other, DateTime(2026, 12, 15, 8), 1)), isA<DoseRecorded>());
      final before = (await repo.dosesOn(yesterday)).firstWhere((d) => d.productId == pid);
      expect((await repo.productDetail(pid)).boxes.single.remaining, 58);

      await repo.updateProduct(pid, name: 'Vitamin C', countUnit: CountUnit.tablet, unitsPerServing: 2);

      final schedule = (await repo.schedulesOn(today)).firstWhere((s) => s.productId == pid);
      expect(schedule.servings * 2, 2, reason: 'lịch vẫn 2 viên');
      final after = (await repo.dosesOn(yesterday)).firstWhere((d) => d.productId == pid);
      expect(after.servings * 2, 2, reason: 'lần đã uống vẫn 2 viên');
      expect(after.lines.single.amounts, before.lines.single.amounts, reason: 'lượng chất đã ghi không đổi');
      expect(after.deductions.single.amount, before.deductions.single.amount, reason: 'dòng trừ kho không đổi');
      expect((await repo.productDetail(pid)).boxes.single.remaining, 58, reason: 'hộp không đổi');

      // Sản phẩm khác không bị quy đổi.
      expect((await repo.schedulesOn(today)).firstWhere((s) => s.productId == other).servings, 1);
      expect((await repo.dosesOn(yesterday)).firstWhere((d) => d.productId == other).servings, 1);

      // Lần uống tới: 2 viên là 1 khẩu phần, trừ 2 viên.
      expect(await repo.recordDose(dose(pid, DateTime(2026, 12, 16, 8), schedule.servings)), isA<DoseRecorded>());
      expect((await repo.productDetail(pid)).boxes.single.remaining, 56);
      await repo.close();
    });
  });

  test('chỉ đổi tên, đơn vị đếm hay giữ số cũ: không quy đổi', () async {
    await withClock(Clock.fixed(now), () async {
      final repo = memoryJournalRepository();
      final pid = await repo.addProduct('Dầu cá', CountUnit.tablet, 2);
      await repo.addSchedule(pid, 480, 1.5, validFrom: today);
      await repo.updateProduct(pid, name: 'Dầu cá 1000', countUnit: CountUnit.softgel, unitsPerServing: 2);
      expect((await repo.schedulesOn(today)).single.servings, 1.5);
      expect((await repo.productDetail(pid)).product.countUnit, CountUnit.softgel);
      await repo.close();
    });
  });

  test('productInUse: có hộp, lịch hoặc lần uống', () async {
    await withClock(Clock.fixed(now), () async {
      final repo = memoryJournalRepository();
      final boxed = await repo.addProduct('A', CountUnit.tablet, 1);
      final scheduled = await repo.addProduct('B', CountUnit.tablet, 1);
      final taken = await repo.addProduct('C', CountUnit.tablet, 1);
      final unused = await repo.addProduct('D', CountUnit.tablet, 1);
      await repo.addBox(boxed, 10);
      await repo.addSchedule(scheduled, 480, 1, validFrom: today);
      await repo.recordDose(dose(taken, DateTime(2026, 12, 16, 8), 1));
      expect(await repo.productInUse(boxed), isTrue);
      expect(await repo.productInUse(scheduled), isTrue);
      expect(await repo.productInUse(taken), isTrue);
      expect(await repo.productInUse(unused), isFalse);
      await repo.close();
    });
  });

  test('sản phẩm không có: báo lỗi, không đổi gì', () async {
    await withClock(Clock.fixed(now), () async {
      final repo = memoryJournalRepository();
      final pid = await repo.addProduct('Vitamin C', CountUnit.tablet, 1);
      await repo.addSchedule(pid, 480, 2, validFrom: today);
      await expectLater(
        repo.updateProduct(pid + 99, name: 'x', countUnit: CountUnit.tablet, unitsPerServing: 4),
        throwsA(anything),
      );
      expect((await repo.schedulesOn(today)).single.servings, 2);
      await repo.close();
    });
  });
}
