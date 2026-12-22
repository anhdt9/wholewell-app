/// Bản thật của đăng nhập Google (`google_sign_in`) và tệp sao lưu trên Drive `appDataFolder` (`googleapis`).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:journal_db/journal_db.dart' show BackupCodec, BackupCorruptedException;

import 'drive_backup_files.dart';
import 'google_auth.dart';

/// Scope tối thiểu chỉ truy cập thư mục ẩn `appDataFolder` của riêng app.
const driveAppDataScope = drive.DriveApi.driveAppdataScope;

/// Cài đặt [GoogleAuth] thật qua `google_sign_in` v7 (dùng 1 Google Cloud Project duy nhất).
class GoogleSignInAuth implements GoogleAuth {
  final String? serverClientId;
  Future<void>? _initFuture;
  GoogleSignInAccount? _account;

  GoogleSignInAuth({this.serverClientId});

  Future<void> _ensureInitialized() => _initFuture ??= GoogleSignIn.instance.initialize(serverClientId: serverClientId);

  static GoogleAuthAccount _toAccount(GoogleSignInAccount acc) => GoogleAuthAccount(id: acc.id, email: acc.email);

  @override
  Future<GoogleAuthAccount?> currentUser() async {
    await _ensureInitialized();
    final acc = _account;
    return acc == null ? null : _toAccount(acc);
  }

  @override
  Future<GoogleAuthOutcome> signIn() async {
    await _ensureInitialized();
    try {
      final acc = await GoogleSignIn.instance.authenticate(scopeHint: const [driveAppDataScope]);
      // Yêu cầu quyền scope drive.appdata ngay nếu chưa cấp.
      await acc.authorizationClient.authorizeScopes(const [driveAppDataScope]);
      _account = acc;
      return GoogleAuthSignedIn(_toAccount(acc));
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) {
        return const GoogleAuthCancelled();
      }
      final desc = (e.description ?? '').toLowerCase();
      final isNet = desc.contains('network') || desc.contains('socket') || desc.contains('timeout');
      return GoogleAuthFailed(isNetworkError: isNet);
    } on SocketException {
      return const GoogleAuthFailed(isNetworkError: true);
    } on Object {
      return const GoogleAuthFailed();
    }
  }

  @override
  Future<GoogleAuthAccount?> signInSilently() async {
    await _ensureInitialized();
    try {
      final cached = _account;
      if (cached != null) {
        final authz = await cached.authorizationClient.authorizationForScopes(const [driveAppDataScope]);
        if (authz != null) {
          return _toAccount(cached);
        }
      }
      final attempt = GoogleSignIn.instance.attemptLightweightAuthentication(reportAllExceptions: true);
      final acc = attempt == null ? null : await attempt;
      if (acc == null) {
        _account = null;
        return null;
      }
      final authz = await acc.authorizationClient.authorizationForScopes(const [driveAppDataScope]);
      if (authz == null) {
        _account = null;
        return null;
      }
      _account = acc;
      return _toAccount(acc);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted ||
          e.code == GoogleSignInExceptionCode.uiUnavailable) {
        return null;
      }
      final desc = (e.description ?? '').toLowerCase();
      if (desc.contains('network') || desc.contains('timeout') || desc.contains('connection')) {
        throw SocketException(e.description ?? e.code.name);
      }
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    _account = null;
    await GoogleSignIn.instance.signOut();
  }

  @override
  Future<void> disconnect() async {
    await _ensureInitialized();
    _account = null;
    await GoogleSignIn.instance.disconnect();
  }

  @override
  Future<Map<String, String>?> authHeaders({bool interactive = false}) async {
    await _ensureInitialized();
    final client = _account?.authorizationClient ?? GoogleSignIn.instance.authorizationClient;
    return client.authorizationHeaders(const [driveAppDataScope], promptIfNecessary: interactive);
  }
}

/// Đọc tệp sao lưu tải từ Drive, dừng ngay khi vượt [maxBytes] (cùng giới hạn với lúc giải mã) thay vì đọc hết vào RAM
/// rồi mới kiểm (rà soát chất lượng 08/12/2026, mục 6). Vượt thì ném `BackupCorruptedException('too_large')` như bộ
/// giải mã, nên người dùng thấy cùng lời báo.
@visibleForTesting
Future<Uint8List> readBackupStream(
  Stream<List<int>> stream, {
  int? declaredLength,
  int maxBytes = BackupCodec.maxBackupFileBytes,
}) async {
  if (declaredLength != null && declaredLength > maxBytes) throw const BackupCorruptedException('too_large');
  final builder = BytesBuilder(copy: false);
  await for (final chunk in stream) {
    if (builder.length + chunk.length > maxBytes) throw const BackupCorruptedException('too_large');
    builder.add(chunk);
  }
  return builder.takeBytes();
}

class _GoogleAuthHttpClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _GoogleAuthHttpClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Cài đặt [DriveBackupFiles] qua Google Drive API v3 (`spaces: 'appDataFolder'`), giữ tối đa 3 bản.
class GoogleDriveBackupFiles implements DriveBackupFiles {
  static const int maxRetainedBackups = 3;
  static const Duration requestTimeout = Duration(seconds: 30);
  static const Duration transferTimeout = Duration(seconds: 60);

  final GoogleAuth auth;

  const GoogleDriveBackupFiles({required this.auth});

  Future<T> _withDrive<T>(Future<T> Function(drive.DriveApi api) fn) async {
    final headers = await auth.authHeaders(interactive: false).timeout(requestTimeout);
    if (headers == null) {
      throw StateError('Chưa có quyền truy cập Google Drive.');
    }
    final client = _GoogleAuthHttpClient(headers);
    try {
      return await fn(drive.DriveApi(client));
    } finally {
      client.close();
    }
  }

  static CloudBackupInfo _toInfo(drive.File f) => CloudBackupInfo(
    id: f.id ?? '',
    modifiedAt: (f.modifiedTime ?? clock.now()).toLocal(),
    sizeBytes: int.tryParse(f.size ?? '') ?? 0,
  );

  @override
  Future<List<CloudBackupInfo>> listBackups() => _withDrive((api) async {
    final list = await api.files
        .list(
          spaces: 'appDataFolder',
          orderBy: 'modifiedTime desc',
          pageSize: 10,
          $fields: 'files(id, name, modifiedTime, size)',
        )
        .timeout(requestTimeout);
    final files = list.files ?? const <drive.File>[];
    return [
      for (final f in files)
        if (f.id != null) _toInfo(f),
    ];
  });

  @override
  Future<CloudBackupInfo> upload(Uint8List encryptedBackupBytes) => _withDrive((api) async {
    final n = clock.now().toUtc();
    String p2(int v) => v.toString().padLeft(2, '0');
    final fileName =
        'wholewell-${n.year}${p2(n.month)}${p2(n.day)}-${p2(n.hour)}${p2(n.minute)}${p2(n.second)}.wwbackup';
    final meta = drive.File()
      ..name = fileName
      ..parents = ['appDataFolder']
      ..mimeType = 'application/octet-stream';
    drive.File created;
    try {
      created = await api.files
          .create(
            meta,
            uploadMedia: drive.Media(Stream<List<int>>.value(encryptedBackupBytes), encryptedBackupBytes.length),
            $fields: 'id, name, modifiedTime, size',
          )
          .timeout(transferTimeout);
    } on Exception catch (e) {
      if (!_lostConnection(e)) rethrow;
      // Mất kết nối trước khi biết kết quả: Drive có thể đã nhận tệp. Tìm theo tên trước khi báo chưa tải được, để bấm
      // lại không tạo thêm bản (kiểm toán S24 22/12/2026, mục 7). Vẫn không tìm được thì báo lỗi ban đầu.
      final found = await _findByName(api, fileName);
      if (found == null) rethrow;
      created = found;
    }

    // Drive đã nhận tệp: tải lên đã xong. Dọn bản cũ là việc phụ; lỗi (kể cả mất mạng khi lấy danh sách) thì lần tải lên
    // sau dọn tiếp, không báo tải lên hỏng (kiểm toán S24 22/12/2026, mục 7).
    try {
      await _pruneOld(api, keepId: created.id);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'google_drive');
    }
    return _toInfo(created);
  });

  /// Lỗi đường truyền (không phải câu trả lời của Drive): không biết yêu cầu đã tới Drive hay chưa.
  static bool _lostConnection(Exception e) =>
      e is http.ClientException || e is SocketException || e is TimeoutException || e is HttpException;

  /// Tệp tên [name] trong `appDataFolder`; null khi không có hoặc chưa hỏi được Drive.
  static Future<drive.File?> _findByName(drive.DriveApi api, String name) async {
    try {
      final list = await api.files
          .list(
            spaces: 'appDataFolder',
            q: "name = '$name'",
            pageSize: 1,
            $fields: 'files(id, name, modifiedTime, size)',
          )
          .timeout(requestTimeout);
      return list.files?.where((f) => f.id != null).firstOrNull;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'google_drive');
      return null;
    }
  }

  /// Chỉ giữ [maxRetainedBackups] bản gần nhất (không xóa [keepId], bản vừa tải lên). Xóa một bản lỗi thì vẫn xóa tiếp
  /// các bản còn lại.
  static Future<void> _pruneOld(drive.DriveApi api, {required String? keepId}) async {
    final list = await api.files
        .list(spaces: 'appDataFolder', orderBy: 'modifiedTime desc', pageSize: 20, $fields: 'files(id, modifiedTime)')
        .timeout(requestTimeout);
    final existing = list.files ?? const <drive.File>[];
    if (existing.length <= maxRetainedBackups) return;
    for (final old in existing.skip(maxRetainedBackups)) {
      final oldId = old.id;
      if (oldId == null || oldId == keepId) continue;
      try {
        await api.files.delete(oldId).timeout(requestTimeout);
      } on Object catch (e, st) {
        ErrorReporter.report(e, st, source: 'google_drive');
      }
    }
  }

  @override
  Future<Uint8List> download(String id) => _withDrive((api) async {
    final res = await api.files.get(id, downloadOptions: drive.DownloadOptions.fullMedia).timeout(transferTimeout);
    if (res is! drive.Media) {
      throw StateError('Không tải được dữ liệu tệp sao lưu.');
    }
    return readBackupStream(res.stream, declaredLength: res.length).timeout(transferTimeout);
  });

  @override
  Future<void> deleteAll() => _withDrive((api) async {
    String? pageToken;
    do {
      final list = await api.files
          .list(spaces: 'appDataFolder', pageSize: 100, pageToken: pageToken, $fields: 'nextPageToken, files(id)')
          .timeout(requestTimeout);
      for (final f in list.files ?? const <drive.File>[]) {
        final id = f.id;
        if (id != null) {
          await api.files.delete(id).timeout(requestTimeout);
        }
      }
      pageToken = list.nextPageToken;
    } while (pageToken != null);
  });
}
