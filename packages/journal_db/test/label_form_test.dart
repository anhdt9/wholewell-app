// Dạng trên nhãn (v12; docs/specs/label-reading-accuracy.md): lưu cùng thành phần, đi theo dòng của lần uống,
// nâng lược đồ từ v11, sao lưu và xuất JSON giữ chữ dạng.
import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final _now = testNow();

const _drafts = [
  IngredientDraft(
    nutrientId: 'calcium',
    form: 'carbonate',
    amountPerServing: 500,
    unit: 'mg',
    labelAmount: 500,
    labelUnit: 'mg',
    labelForm: 'calcium carbonate',
  ),
  IngredientDraft(nutrientId: 'vitD', amountPerServing: 25, unit: 'ug', labelAmount: 1000, labelUnit: 'iu'),
];

DoseInput _dose() => DoseInput(
  at: DateTime(2026, 12, 13, 8),
  name: 'Canxi D',
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: 'p',
  lines: const [
    IntakeLine(
      nutrientId: 'vitB1',
      source: IntakeSource.supplement,
      amounts: {'vitB1': 1.2},
      labelForm: 'thiamine HCl',
    ),
    IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 8}),
  ],
);

Future<void> _expectSaved(JournalRepository repo, int productId, String name) async {
  final ings = (await repo.productDetail(productId)).ingredients;
  expect(ings.map((i) => i.labelForm), ['calcium carbonate', null], reason: name);
  final lines = (await repo.dosesOn('2026-12-13')).single.lines;
  expect(lines.map((l) => l.labelForm), ['thiamine HCl', null], reason: name);
}

void main() {
  test('lưu chữ dạng cùng thành phần và dòng của lần uống; dòng không có dạng để trống', () async {
    final memory = InMemoryJournalRepository();
    final drift = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now));
    for (final (repo, name) in [(memory, 'bộ nhớ'), (drift, 'CSDL')]) {
      await withClock(Clock.fixed(_now), () async {
        final id = await repo.addProduct('Canxi D', CountUnit.tablet, 1);
        await repo.saveProductIngredients(id, _drafts);
        await repo.recordDose(_dose());
        await _expectSaved(repo, id, name);
      });
    }
    await drift.close();
  });

  test('IntakeLine.scaled giữ chữ dạng', () {
    const line = IntakeLine(
      nutrientId: 'vitB1',
      source: IntakeSource.supplement,
      amounts: {'vitB1': 1.2},
      labelForm: 'thiamine HCl',
    );
    expect(line.scaled(2).labelForm, 'thiamine HCl');
  });

  test('nâng lược đồ v11 lên v12: CSDL cũ mở được, dòng cũ không có dạng, dòng mới lưu được dạng', () async {
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore(), now: () => _now);
    final repo = await createdRepo(o);
    final old = await repo.addProduct('Cũ', CountUnit.tablet, 1);
    for (final sql in [...dropLabelFormColumns, 'UPDATE meta SET schema_version = 11']) {
      await repo.db.customStatement(sql);
    }
    // Ghi thành phần bằng SQL thẳng vì bản v11 chưa có cột label_form.
    await repo.db.customStatement(
      'INSERT INTO ingredients (product_id, nutrient_id, form, amount_per_serving, unit, label_amount, label_unit, '
      "is_compound, origin, confirmed) VALUES ($old, 'zinc', 'unknown', 8, 'mg', 8, 'mg', 0, 'manual', 1)",
    );
    await repo.close();

    final migrated = await reopened(o);
    final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
    expect(v.data['schema_version'], currentSchemaVersion);
    expect((await migrated.productDetail(old)).ingredients.single.labelForm, isNull);
    await withClock(Clock.fixed(_now), () async {
      final id = await migrated.addProduct('Canxi D', CountUnit.tablet, 1);
      await migrated.saveProductIngredients(id, _drafts);
      await migrated.recordDose(_dose());
      await _expectSaved(migrated, id, 'sau nâng cấp');
    });
    await migrated.close();
  });

  test('sao lưu rồi khôi phục giữ chữ dạng; xuất JSON có cột label_form', () async {
    final opener = testOpener(tempDir(), FakeSecureKeyStore(), now: () => _now);
    final repo1 = await createdRepo(opener);
    late int id;
    await withClock(Clock.fixed(_now), () async {
      id = await repo1.addProduct('Canxi D', CountUnit.tablet, 1);
      await repo1.saveProductIngredients(id, _drafts);
      await repo1.recordDose(_dose());
    });
    final json = await repo1.exportReadableJson();
    final tables = json['tables']! as Map<String, Object?>;
    expect((tables['ingredients']! as List).first, containsPair('label_form', 'calcium carbonate'));
    expect((tables['intake_lines']! as List).first, containsPair('label_form', 'thiamine HCl'));

    final bytes = await opener.exportBackup(openRepository: repo1, secret: 'pass-1', memoryKiB: 256, iterations: 1);
    final res = await opener.restoreFromBackup(backupBytes: bytes, secret: 'pass-1', openRepository: repo1);
    final repo2 = ((res as RestoreSucceeded).openOutcome as Opened).repository;
    await _expectSaved(repo2, id, 'sau khôi phục');
    await repo2.close();
  });
}
