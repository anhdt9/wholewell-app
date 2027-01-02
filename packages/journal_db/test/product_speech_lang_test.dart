// Giọng đọc tên sản phẩm (lược đồ v20, đặc tả doc-to-nhac-uong).
import 'package:clock/clock.dart';
import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('mặc định tự nhận; chọn rồi đổi lại tự nhận; sửa sản phẩm không làm mất', () async {
    final repo = memoryJournalRepository();
    final id = await repo.addProduct('Nature Zinc', CountUnit.tablet, 1);
    Future<NameLanguage?> lang() async => (await repo.productById(id)).speechLang;
    expect(await lang(), isNull);

    await repo.setProductSpeechLang(id, NameLanguage.fr);
    expect(await lang(), NameLanguage.fr);
    await repo.updateProduct(id, name: 'Zinc', countUnit: CountUnit.tablet, unitsPerServing: 2);
    expect(await lang(), NameLanguage.fr);

    await repo.setProductSpeechLang(id, null);
    expect(await lang(), isNull);
  });

  test('CSDL v19 nâng lên: sản phẩm cũ là tự nhận', () async {
    await withClock(Clock.fixed(testNow()), () async {
      final o = testOpener(tempDir(), FakeSecureKeyStore());
      final repo = await createdRepo(o);
      final id = await repo.addProduct('Magie', CountUnit.capsule, 2);
      for (final sql in [...dropProductSpeechLang, 'UPDATE meta SET schema_version = 19']) {
        await repo.db.customStatement(sql);
      }
      await repo.close();

      final migrated = await reopened(o);
      final v = await migrated.db.customSelect('SELECT schema_version FROM meta').getSingle();
      expect(v.data['schema_version'], currentSchemaVersion);
      final p = await migrated.productById(id);
      expect((p.name, p.unitsPerServing, p.speechLang), ('Magie', 2, null));
      await migrated.close();
    });
  });
}
