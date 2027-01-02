// Cách đọc tên sản phẩm: giọng (lược đồ v20), tên ngắn (v21); đặc tả doc-to-nhac-uong.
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

    await repo.setProductSpeech(id, lang: NameLanguage.fr, name: null);
    expect(await lang(), NameLanguage.fr);
    await repo.updateProduct(id, name: 'Zinc', countUnit: CountUnit.tablet, unitsPerServing: 2);
    expect(await lang(), NameLanguage.fr);

    await repo.setProductSpeech(id, lang: null, name: null);
    expect(await lang(), isNull);
  });

  test('tên ngắn: bỏ khoảng trắng hai đầu, trống là đọc tên sản phẩm; sửa sản phẩm không làm mất', () async {
    final repo = memoryJournalRepository();
    final id = await repo.addProduct('Life Extension Calcium Citrate', CountUnit.capsule, 1);
    expect((await repo.productById(id)).spokenName, 'Life Extension Calcium Citrate');

    await repo.setProductSpeech(id, lang: NameLanguage.vi, name: '  Canxi ');
    await repo.updateProduct(id, name: 'Calcium Citrate', countUnit: CountUnit.capsule, unitsPerServing: 1);
    final p = await repo.productById(id);
    expect((p.name, p.speechName, p.spokenName, p.speechLang), ('Calcium Citrate', 'Canxi', 'Canxi', NameLanguage.vi));

    await repo.setProductSpeech(id, lang: NameLanguage.vi, name: '  ');
    final cleared = await repo.productById(id);
    expect((cleared.speechName, cleared.spokenName, cleared.speechLang), (null, 'Calcium Citrate', NameLanguage.vi));
  });

  test('CSDL v20 nâng lên: giữ giọng đã chọn, chưa có tên ngắn', () async {
    await withClock(Clock.fixed(testNow()), () async {
      final o = testOpener(tempDir(), FakeSecureKeyStore());
      final repo = await createdRepo(o);
      final id = await repo.addProduct('Magie', CountUnit.capsule, 2);
      await repo.setProductSpeech(id, lang: NameLanguage.de, name: 'Mg');
      for (final sql in [...dropProductSpeechName, 'UPDATE meta SET schema_version = 20']) {
        await repo.db.customStatement(sql);
      }
      await repo.close();

      final migrated = await reopened(o);
      final p = await migrated.productById(id);
      expect((p.name, p.speechLang, p.speechName), ('Magie', NameLanguage.de, null));
      await migrated.setProductSpeech(id, lang: null, name: 'Magiê');
      expect((await migrated.productById(id)).spokenName, 'Magiê');
      await migrated.close();
    });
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
