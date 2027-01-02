// Số viên người dùng uống mỗi lần (v19; đặc tả so-vien-thuc-uong).
import 'package:clock/clock.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const today = '2026-11-24';

  test('mỗi lần uống tách khỏi số trên nhãn: lưu, sửa, để trống; số khẩu phần điền sẵn', () async {
    final repo = memoryJournalRepository();
    final id = await repo.addProduct('Canxi', CountUnit.capsule, 1, usualUnits: 2);
    var p = await repo.productById(id);
    expect((p.unitsPerServing, p.usualUnits, p.doseUnitsPrefill, p.servingsPrefill), (1, 2, 2, 2));

    await repo.updateProduct(id, name: 'Canxi', countUnit: CountUnit.capsule, unitsPerServing: 4, usualUnits: 2);
    p = await repo.productById(id);
    expect((p.usualUnits, p.servingsPrefill), (2, 0.5), reason: 'sửa số trên nhãn thì vẫn 2 viên');

    await repo.updateProduct(id, name: 'Canxi', countUnit: CountUnit.capsule, unitsPerServing: 4);
    p = await repo.productById(id);
    expect((p.usualUnits, p.doseUnitsPrefill, p.servingsPrefill), (null, 4, 1), reason: 'trống thì theo nhãn');
    await repo.close();
  });

  test('giữ số khác nhãn: nhớ tới khi đổi số trên nhãn, đơn vị đếm, mã vạch hay thành phần', () async {
    final repo = memoryJournalRepository();
    final id = await repo.addProduct('Canxi', CountUnit.capsule, 4, barcode: '1');
    Future<bool> checked() async => (await repo.productById(id)).servingChecked;
    Future<void> update({
      String name = 'Canxi',
      CountUnit unit = CountUnit.capsule,
      double units = 4,
      String code = '1',
      double? usual,
    }) => repo.updateProduct(id, name: name, countUnit: unit, unitsPerServing: units, barcode: code, usualUnits: usual);

    expect(await checked(), isFalse);
    await repo.confirmProductServing(id);
    await update(name: 'Canxi D', usual: 2);
    expect(await checked(), isTrue, reason: 'đổi tên, số viên của mình: không nhắc lại');

    for (final change in <Future<void> Function()>[
      () => update(units: 2),
      () => update(unit: CountUnit.tablet),
      () => update(code: '2'),
      () => repo.saveProductIngredients(id, const [IngredientDraft(nutrientId: 'calcium', amountPerServing: 200)]),
    ]) {
      await update();
      await repo.confirmProductServing(id);
      expect(await checked(), isTrue);
      await change();
      expect(await checked(), isFalse);
    }
    await repo.close();
  });

  test('nâng lược đồ v18 lên v19: sản phẩm, lịch giữ nguyên, số viên mỗi lần để trống', () async {
    await withClock(Clock.fixed(testNow()), () async {
      final o = testOpener(tempDir(), FakeSecureKeyStore());
      final repo = await createdRepo(o);
      final id = await repo.addProduct('Magie', CountUnit.capsule, 2, barcode: '733739012876');
      await repo.addSchedule(id, 600, 0.5, validFrom: today);
      for (final sql in [...dropProductUsualUnits, 'UPDATE meta SET schema_version = 18']) {
        await repo.db.customStatement(sql);
      }
      await repo.close();

      final migrated = await reopened(o);
      final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
      expect(v.data['schema_version'], currentSchemaVersion);
      final p = await migrated.productById(id);
      expect((p.name, p.unitsPerServing, p.barcode), ('Magie', 2, '733739012876'));
      expect((p.usualUnits, p.servingsPrefill, p.servingChecked), (null, 1, false));
      expect((await migrated.schedulesOn(today)).single.servings, 0.5);
      await migrated.close();
    });
  });
}
