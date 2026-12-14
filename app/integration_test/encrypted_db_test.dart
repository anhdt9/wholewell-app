// Chạy trên máy Android (máy ảo trong release.yml): CSDL mã hóa với Android Keystore thật, sqlite3mc thật, sao lưu
// Argon2id trên máy. Dùng alias khóa và thư mục riêng của test, không đụng khóa, CSDL của app.
//
// Chỉ chạy trên máy ảo mới hoặc máy ảo bản dev: `flutter test integration_test` cài đè app và có thể gỡ app khi chữ ký
// khác. Không chạy trên máy có dữ liệu thật.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wholewell/platform/android_db_key_store.dart';

const _keys = AndroidDbKeyStore(alias: 'wholewell_it_wrap_v1', fileName: 'wholewell_it_key.bin');
const _consent = ConsentInput(contentVersion: 'it-1', ageYears: 35, caution: false);

String _day(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

Future<DbOpener> _opener() async {
  final base = await getTemporaryDirectory();
  final dir = Directory('${base.path}/it_db_${clock.now().microsecondsSinceEpoch}');
  final opener = DbOpener(files: DbFiles(dir), keys: _keys);
  addTearDown(() async {
    await opener.wipeAll();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return opener;
}

Future<DriftJournalRepository> _created(DbOpener opener) async {
  final r = await opener.createNew(_consent);
  expect(r, isA<Opened>());
  return (r as Opened).repository;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // Khóa còn sót của lần chạy trước (test dừng giữa chừng).
    try {
      await _keys.deleteDbKey();
    } on Object {
      // Chưa có khóa.
    }
  });

  test('máy đã mở khóa: kho khóa báo mở khóa', () async {
    expect(await _keys.isDeviceUnlocked(), isTrue);
  });

  test('tạo, đọc, xóa khóa trên Android Keystore', () async {
    final key = await _keys.createDbKey();
    final read = await _keys.readDbKey();
    expect(read, isA<KeyPresent>());
    expect((read as KeyPresent).key, key);
    await _keys.deleteDbKey();
    expect(await _keys.readDbKey(), isA<KeyAbsent>());
  });

  test('tạo CSDL mã hóa, ghi, đóng rồi mở lại vẫn đọc được', () async {
    final opener = await _opener();
    final now = clock.now();
    final repo = await _created(opener);
    await repo.addWater(now, 250);
    await repo.close();

    expect(looksLikePlainSqlite(opener.files.db), isFalse);
    expect(await _keys.readDbKey(), isA<KeyPresent>());

    final again = await opener.open();
    expect(again, isA<Opened>());
    final reopened = (again as Opened).repository;
    expect((await reopened.waterOn(_day(now))).map((w) => w.ml), [250]);
    await reopened.close();
  });

  test('sao lưu, xóa toàn bộ, khôi phục: sai mã thì từ chối, đúng mã thì đủ dữ liệu', () async {
    final opener = await _opener();
    final now = clock.now();
    final repo = await _created(opener);
    await repo.addWater(now, 300);
    final secret = BackupCodec.generateRecoveryKey();
    final backup = await opener.exportBackup(openRepository: repo, secret: secret);

    await opener.wipeAll(openRepository: repo);
    expect(await _keys.readDbKey(), isA<KeyAbsent>());
    expect(await opener.open(), isA<Welcome>());

    final wrong = await opener.restoreFromBackup(backupBytes: backup, secret: BackupCodec.generateRecoveryKey());
    expect(wrong, isA<RestoreWrongSecret>());

    final restored = await opener.restoreFromBackup(backupBytes: backup, secret: secret);
    expect(restored, isA<RestoreSucceeded>());
    final outcome = (restored as RestoreSucceeded).openOutcome;
    expect(outcome, isA<Opened>());
    final back = (outcome as Opened).repository;
    expect((await back.waterOn(_day(now))).map((w) => w.ml), [300]);
    expect(looksLikePlainSqlite(opener.files.db), isFalse);
    await back.close();
  });
}
