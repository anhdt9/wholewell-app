/// Mã hóa / giải mã tệp sao lưu `.wwbackup` bằng Argon2id + ChaCha20-Poly1305 (chạy trong Isolate.run).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class BackupWrongSecretException implements Exception {
  const BackupWrongSecretException();
  @override
  String toString() => 'BackupWrongSecretException';
}

class BackupCorruptedException implements Exception {
  final String reason;
  const BackupCorruptedException([this.reason = 'corrupted']);
  @override
  String toString() => 'BackupCorruptedException($reason)';
}

/// Bản sao lưu vượt giới hạn mà chính app khôi phục được (đặc tả audit-logic-2026-12, mục 4): báo ngay lúc tạo, không
/// tạo tệp. [limit] là `file` (tệp `.wwbackup`) hoặc `plain` (SQLite trước khi nén).
class BackupTooLargeException implements Exception {
  final String limit;
  const BackupTooLargeException(this.limit);
  @override
  String toString() => 'BackupTooLargeException($limit)';
}

class BackupSchemaTooNewException implements Exception {
  final int foundVersion;
  final int supportedVersion;
  const BackupSchemaTooNewException(this.foundVersion, this.supportedVersion);
  @override
  String toString() => 'BackupSchemaTooNewException($foundVersion > $supportedVersion)';
}

class DecryptedBackupSnapshot {
  final Uint8List plainSqliteBytes;
  final int schemaVersion;
  const DecryptedBackupSnapshot({required this.plainSqliteBytes, required this.schemaVersion});
}

/// Định dạng nhị phân `.wwbackup`:
/// - `0..8`: Magic `WWBKUP01`
/// - `8..10`: formatVersion (uint16 = 1)
/// - `10..12`: schemaVersion (uint16)
/// - `12..16`: argon2 memoryKiB (uint32)
/// - `16..20`: argon2 iterations (uint32)
/// - `20..22`: argon2 parallelism (uint16)
/// - `22..38`: salt (16 bytes)
/// - `38..50`: nonce (12 bytes)
/// - `50..end-16`: ciphertext gzip(sqlite)
/// - `end-16..end`: Poly1305 MAC tag (16 bytes)
class BackupCodec {
  BackupCodec._();

  static const _magic = [0x57, 0x57, 0x42, 0x4B, 0x55, 0x50, 0x30, 0x31]; // WWBKUP01
  static const int formatVersion = 1;
  static const int headerLength = 50;
  static const int _saltLength = 16;
  static const int _nonceLength = 12;
  static const int _macLength = 16;

  static const int defaultMemoryKiB = 19456; // ~19 MiB (OWASP khuyến nghị cho di động)

  /// Giới hạn tham số Argon2id khi nhập tệp (kiểm trước khi dẫn xuất khóa): tệp đòi nhiều hơn coi là hỏng. Bản đã phát
  /// hành dùng [defaultMemoryKiB] / [defaultIterations] / [defaultParallelism].
  static const int maxMemoryKiB = 262144; // 256 MiB
  static const int maxIterations = 10;
  static const int maxParallelism = 4;

  /// Giới hạn dung lượng SQLite sau giải nén (512 MiB); quá thì coi là hỏng. Lúc tạo bản sao lưu cũng kiểm số này.
  static const int defaultMaxPlainBytes = 512 * 1024 * 1024;

  /// Giới hạn tệp `.wwbackup` (50 MiB): bộ chọn tệp Android đọc tới mức này (`FileAccessApi.pickFile`), lúc tạo và lúc
  /// khôi phục (cả từ Drive) cùng dùng số này.
  static const int maxBackupFileBytes = 50 * 1024 * 1024;
  static const int defaultIterations = 2;
  static const int defaultParallelism = 1;

  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const _recoveryKeyLength = 24;

  /// Sinh mã khôi phục 24 ký tự (120 bit entropy), nhóm 4 ký tự bằng dấu `-`.
  static String generateRecoveryKey() {
    final rng = Random.secure();
    final chars = List<String>.generate(_recoveryKeyLength, (_) => _alphabet[rng.nextInt(_alphabet.length)]);
    return _groupRecoveryKey(chars.join());
  }

  static String _groupRecoveryKey(String chars) =>
      [for (var i = 0; i < _recoveryKeyLength; i += 4) chars.substring(i, i + 4)].join('-');

  /// Mã khôi phục gõ khác cách hiển thị (chữ thường, thiếu dấu gạch, thay bằng dấu cách hay gạch dài của bàn phím):
  /// đưa về đúng dạng đã sinh; null khi [input] không gồm đúng 24 ký tự của mã (rà soát UX 04/12/2026, mục 1).
  static String? canonicalRecoveryKey(String input) {
    // Dấu gạch thường và các gạch dài, dấu trừ (U+2010–U+2015, U+2212).
    final chars = input.replaceAll(RegExp(r'[\s\-‐-―−]'), '').toUpperCase();
    if (chars.length != _recoveryKeyLength || chars.split('').any((c) => !_alphabet.contains(c))) return null;
    return _groupRecoveryKey(chars);
  }

  static Future<Uint8List> encryptSnapshot({
    required Uint8List plainSqliteBytes,
    required int schemaVersion,
    required String secret,
    int memoryKiB = defaultMemoryKiB,
    int iterations = defaultIterations,
    int parallelism = defaultParallelism,
    int maxPlainBytes = defaultMaxPlainBytes,
    int maxFileBytes = maxBackupFileBytes,
  }) async {
    if (secret.isEmpty) {
      throw ArgumentError.value(secret, 'secret', 'Không được rỗng');
    }
    // Bản khôi phục từ chối SQLite lớn hơn [maxPlainBytes]: không tạo bản không khôi phục được.
    if (plainSqliteBytes.length > maxPlainBytes) throw const BackupTooLargeException('plain');
    final rng = Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(_saltLength, (_) => rng.nextInt(256)));
    final nonce = Uint8List.fromList(List<int>.generate(_nonceLength, (_) => rng.nextInt(256)));

    // Nén cũng chạy trên isolate (rà soát P1-7); bản chữ rõ gửi sang được xóa trắng ở đó sau khi nén.
    final plain = plainSqliteBytes;
    final out = await Isolate.run(
      () => _encryptInIsolate(
        compressedPayload: _gzipAndWipe(plain),
        schemaVersion: schemaVersion,
        secretBytes: Uint8List.fromList(utf8.encode(secret)),
        memoryKiB: memoryKiB,
        iterations: iterations,
        parallelism: parallelism,
        salt: salt,
        nonce: nonce,
      ),
    );
    if (out.length > maxFileBytes) throw const BackupTooLargeException('file');
    return out;
  }

  /// Thử [secret] đúng như người dùng gõ (mật khẩu phân biệt hoa thường); sai mà đó là mã khôi phục gõ khác cách thì
  /// thử lại dạng đã sinh ([canonicalRecoveryKey]).
  static Future<DecryptedBackupSnapshot> decryptSnapshot({
    required Uint8List backupBytes,
    required String secret,
    int maxPlainBytes = defaultMaxPlainBytes,
    int maxFileBytes = maxBackupFileBytes,
  }) async {
    if (secret.isEmpty) throw const BackupWrongSecretException();
    if (backupBytes.length > maxFileBytes) throw const BackupCorruptedException('too_large');
    Future<DecryptedBackupSnapshot> attempt(String value) {
      final secretBytes = Uint8List.fromList(utf8.encode(value));
      return Isolate.run(
        () => _decryptInIsolate(backupBytes: backupBytes, secretBytes: secretBytes, maxPlainBytes: maxPlainBytes),
      );
    }

    try {
      return await attempt(secret);
    } on BackupWrongSecretException {
      final key = canonicalRecoveryKey(secret);
      if (key == null || key == secret) rethrow;
      return attempt(key);
    }
  }

  static Future<Uint8List> _encryptInIsolate({
    required Uint8List compressedPayload,
    required int schemaVersion,
    required Uint8List secretBytes,
    required int memoryKiB,
    required int iterations,
    required int parallelism,
    required Uint8List salt,
    required Uint8List nonce,
  }) async {
    final header = Uint8List(headerLength);
    header.setRange(0, 8, _magic);
    final bd = ByteData.sublistView(header);
    bd.setUint16(8, formatVersion);
    bd.setUint16(10, schemaVersion);
    bd.setUint32(12, memoryKiB);
    bd.setUint32(16, iterations);
    bd.setUint16(20, parallelism);
    header.setRange(22, 38, salt);
    header.setRange(38, 50, nonce);

    final kdf = Argon2id(memory: memoryKiB, iterations: iterations, parallelism: parallelism, hashLength: 32);
    final key = await kdf.deriveKey(secretKey: SecretKey(secretBytes), nonce: salt);
    secretBytes.fillRange(0, secretBytes.length, 0);

    final aead = Chacha20.poly1305Aead();
    final box = await aead.encrypt(compressedPayload, secretKey: key, nonce: nonce, aad: header);
    final out = Uint8List(headerLength + box.cipherText.length + _macLength);
    out.setRange(0, headerLength, header);
    out.setRange(headerLength, headerLength + box.cipherText.length, box.cipherText);
    out.setRange(headerLength + box.cipherText.length, out.length, box.mac.bytes);
    return out;
  }

  static Future<DecryptedBackupSnapshot> _decryptInIsolate({
    required Uint8List backupBytes,
    required Uint8List secretBytes,
    required int maxPlainBytes,
  }) async {
    if (backupBytes.length < headerLength + _macLength + 1) {
      throw const BackupCorruptedException('too_short');
    }
    for (var i = 0; i < 8; i++) {
      if (backupBytes[i] != _magic[i]) {
        throw const BackupCorruptedException('bad_magic');
      }
    }
    final header = Uint8List.sublistView(backupBytes, 0, headerLength);
    final bd = ByteData.sublistView(header);
    final fmtVer = bd.getUint16(8);
    if (fmtVer != formatVersion) {
      throw const BackupCorruptedException('unsupported_format');
    }
    final schemaVer = bd.getUint16(10);
    final memoryKiB = bd.getUint32(12);
    final iterations = bd.getUint32(16);
    final parallelism = bd.getUint16(20);
    if (memoryKiB < 8 ||
        iterations < 1 ||
        parallelism < 1 ||
        memoryKiB > maxMemoryKiB ||
        iterations > maxIterations ||
        parallelism > maxParallelism) {
      throw const BackupCorruptedException('bad_params');
    }
    final salt = Uint8List.sublistView(header, 22, 38);
    final nonce = Uint8List.sublistView(header, 38, 50);
    final cipherEnd = backupBytes.length - _macLength;
    final cipherText = Uint8List.sublistView(backupBytes, headerLength, cipherEnd);
    final macBytes = Uint8List.sublistView(backupBytes, cipherEnd);

    final kdf = Argon2id(memory: memoryKiB, iterations: iterations, parallelism: parallelism, hashLength: 32);
    final key = await kdf.deriveKey(secretKey: SecretKey(secretBytes), nonce: salt);
    secretBytes.fillRange(0, secretBytes.length, 0);

    final aead = Chacha20.poly1305Aead();
    final List<int> compressed;
    try {
      compressed = await aead.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: key,
        aad: header,
      );
    } on SecretBoxAuthenticationError {
      throw const BackupWrongSecretException();
    }

    try {
      final plain = _gunzipLimited(compressed, maxPlainBytes);
      return DecryptedBackupSnapshot(plainSqliteBytes: plain, schemaVersion: schemaVer);
    } on BackupCorruptedException {
      rethrow;
    } on Object {
      throw const BackupCorruptedException('bad_gzip');
    }
  }

  /// Giải nén theo từng khúc, dừng ngay khi quá [maxBytes] (không cấp phát cả phần giải nén trước khi biết cỡ).
  static Uint8List _gunzipLimited(List<int> compressed, int maxBytes) {
    final out = BytesBuilder(copy: false);
    final sink = _LimitedSink(out, maxBytes);
    final conv = gzip.decoder.startChunkedConversion(sink);
    const chunk = 64 * 1024;
    for (var i = 0; i < compressed.length; i += chunk) {
      conv.add(compressed.sublist(i, min(i + chunk, compressed.length)));
    }
    conv.close();
    return out.takeBytes();
  }
}

/// Nhận phần giải nén; quá [_max] byte thì ném [BackupCorruptedException].
class _LimitedSink implements Sink<List<int>> {
  _LimitedSink(this._out, this._max);

  final BytesBuilder _out;
  final int _max;

  @override
  void add(List<int> data) {
    if (_out.length + data.length > _max) throw const BackupCorruptedException('too_large');
    _out.add(data);
  }

  @override
  void close() {}
}

/// Nén [plain] rồi xóa trắng nó (chạy trên isolate của [BackupCodec.encryptSnapshot]).
Uint8List _gzipAndWipe(Uint8List plain) {
  try {
    return Uint8List.fromList(gzip.encode(plain));
  } finally {
    plain.fillRange(0, plain.length, 0);
  }
}
