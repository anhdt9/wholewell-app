import 'package:app_core/app_core.dart';
import 'package:flutter/services.dart';
import 'package:journal_db/journal_db.dart';
import 'package:platform_bridge/platform_bridge.dart';

/// Alias khóa trong Android Keystore và tên tệp bản khóa trong `noBackupFilesDir` của WholeWell.
/// **Không bao giờ đổi:** đổi là mất CSDL trên máy đã cài (refactor-plan ADR 0009, PR 4a).
const wholewellKeyAlias = 'wholewell_db_wrap_v1';
const wholewellKeyFileName = 'wholewell_db_key.bin';

/// [SecureKeyStore] trên Android qua plugin `platform_bridge` (Keystore với `setUnlockedDeviceRequired`).
///
/// Khóa không được ghi ra log; lỗi kênh không mang khóa. App luôn dùng [alias], [fileName] mặc định; chỉ test trên máy
/// (`integration_test`) truyền tên khác để không đụng khóa của app.
class AndroidDbKeyStore implements SecureKeyStore {
  const AndroidDbKeyStore({this.alias = wholewellKeyAlias, this.fileName = wholewellKeyFileName});

  final String alias;
  final String fileName;

  PbKeyStoreConfig get _config => PbKeyStoreConfig(alias: alias, fileName: fileName);

  @override
  Future<KeyReadResult> readDbKey() async {
    try {
      final r = await SecureKeyApi().read(_config);
      return switch (r.status) {
        PbKeyStatus.present when r.key != null => KeyPresent(r.key!),
        PbKeyStatus.absent => const KeyAbsent(),
        PbKeyStatus.lost => const KeyLost(),
        _ => const KeyUnavailable(),
      };
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'android_db_key_store');
      return const KeyUnavailable();
    }
  }

  @override
  Future<Uint8List> createDbKey() async {
    final key = generateDbKey();
    try {
      await SecureKeyApi().create(_config, key);
    } on PlatformException catch (e) {
      if (e.code == 'exists') throw const KeyAlreadyExistsException();
      throw StateError('Không tạo được khóa (${e.code}: ${e.message})');
    }
    return key;
  }

  @override
  Future<void> deleteDbKey() async {
    try {
      await SecureKeyApi().delete(_config);
    } on PlatformException catch (e) {
      throw StateError('Không xóa được khóa (${e.code})');
    }
  }

  @override
  Future<bool> isDeviceUnlocked() async {
    try {
      return await SecureKeyApi().isDeviceUnlocked();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'android_db_key_store');
      return false;
    }
  }
}
