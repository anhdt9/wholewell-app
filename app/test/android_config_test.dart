import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/platform/android_db_key_store.dart';

// Cấu hình Android và phụ thuộc của CSDL mã hóa (docs/specs/encrypted-db.md, Tiêu chí đạt).
void main() {
  const domains = [
    'root',
    'file',
    'database',
    'sharedpref',
    'external',
    'device_root',
    'device_file',
    'device_database',
    'device_sharedpref',
  ];

  test('AndroidManifest tắt sao lưu tự động, dùng quy tắc loại khỏi sao lưu và chuyển máy', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m, contains('android:allowBackup="false"'));
    expect(m, contains('android:fullBackupContent="false"'));
    expect(m, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
  });

  test(
    'AndroidManifest bật cử chỉ quay lại kiểu mới (Predictive Back, Android 14+; rà soát Flutter 08/12, mục 4.3)',
    () {
      final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(m, contains('android:enableOnBackInvokedCallback="true"'));
    },
  );

  test('data_extraction_rules loại mọi miền cho cả sao lưu đám mây và chuyển máy', () {
    final x = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
    for (final section in ['cloud-backup', 'device-transfer']) {
      final body = RegExp('<$section>(.*?)</$section>', dotAll: true).firstMatch(x)?.group(1);
      expect(body, isNotNull, reason: 'thiếu <$section>');
      for (final d in domains) {
        expect(body, contains('<exclude domain="$d" />'), reason: '$section thiếu $d');
      }
      expect(body, isNot(contains('<include')));
    }
  });

  test('alias và tên tệp khóa của WholeWell không bao giờ đổi (đổi là mất CSDL trên máy đã cài)', () {
    // Giá trị từ DbKeyStore.kt trước PR 4a; plugin platform_bridge nhận chúng làm tham số.
    expect(wholewellKeyAlias, 'wholewell_db_wrap_v1');
    expect(wholewellKeyFileName, 'wholewell_db_key.bin');
    final src = File('lib/platform/android_db_key_store.dart').readAsStringSync();
    expect(
      src,
      contains('const AndroidDbKeyStore({this.alias = wholewellKeyAlias, this.fileName = wholewellKeyFileName})'),
    );
    expect(src, contains('PbKeyStoreConfig(alias: alias, fileName: fileName)'));
    expect(const AndroidDbKeyStore().alias, wholewellKeyAlias);
    expect(const AndroidDbKeyStore().fileName, wholewellKeyFileName);
    // App luôn dùng alias, tên tệp mặc định; chỉ integration_test truyền tên riêng.
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in RegExp(r'AndroidDbKeyStore\(([^)]*)\)').allMatches(f.readAsStringSync())) {
        if (m.group(0)!.startsWith('AndroidDbKeyStore({')) continue;
        expect(m.group(1)!.trim(), isEmpty, reason: f.path);
      }
    }
  });

  test('minSdk = 28 (setUnlockedDeviceRequired)', () {
    final g = File('android/app/build.gradle.kts').readAsStringSync();
    expect(RegExp(r'^\s*minSdk = 28\s*$', multiLine: true).hasMatch(g), isTrue);
  });

  test('khóa Android dùng setUnlockedDeviceRequired, không dùng flutter_secure_storage', () {
    final kt = File(
      '../packages/platform_bridge/android/src/main/kotlin/dev/platformbridge/platform_bridge/SecureKeyHost.kt',
    ).readAsStringSync();
    expect(kt, contains('setUnlockedDeviceRequired(true)'));
    expect(kt, contains('noBackupFilesDir'));
    expect(kt, isNot(contains('Log.')));
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('flutter_secure_storage')));
    expect(pubspec, isNot(contains('sqlite3_flutter_libs')));
    // Workspace: pub chỉ đọc hooks.user_defines ở pubspec gốc; lock chung cũng ở gốc.
    final root = File('../pubspec.yaml').readAsStringSync();
    expect(RegExp(r'sqlite3:\s*\n\s*source: sqlite3mc').hasMatch(root), isTrue);
    final lock = File('../pubspec.lock').readAsStringSync();
    expect(lock, isNot(contains('flutter_secure_storage')));
    expect(lock, isNot(contains('sqlite3_flutter_libs')));
  });
}
