/// Google Drive: tài khoản đang đăng nhập, cờ chờ xóa bản trên Drive, tải lên, tải về, xóa (PR 6.9b).
///
/// Dùng chung cho sao lưu (`BackupRepository`) và xóa toàn bộ dữ liệu (`OnboardingRepository`). Báo người nghe khi
/// tài khoản hoặc cờ chờ xóa đổi.
library;

import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';

import 'drive/drive_backup_files.dart';
import 'drive/drive_pending_delete_store.dart';
import 'drive/google_auth.dart';

class DriveService extends ChangeNotifier {
  DriveService({required GoogleAuth auth, required DriveBackupFiles backups, required DrivePendingDeleteStore pending})
    : _auth = auth,
      _backups = backups,
      _pending = pending;

  final GoogleAuth _auth;
  final DriveBackupFiles _backups;
  final DrivePendingDeleteStore _pending;

  GoogleAuthAccount? _account;
  bool _pendingDelete = false;
  bool _needsReauth = false;
  bool _checking = false;

  /// Tài khoản Google đang đăng nhập (null: chưa đăng nhập).
  GoogleAuthAccount? get account => _account;

  /// Còn bản trên Drive chưa xóa được (mất mạng hoặc hết phiên).
  bool get pendingDelete => _pendingDelete;

  /// Cần đăng nhập lại mới xóa được bản trên Drive.
  bool get needsReauth => _needsReauth;

  /// Đọc cờ chờ xóa và tài khoản hiện tại; còn cờ thì thử xóa lặng lẽ (trừ khi quay lại tiền cảnh mà đã biết cần đăng
  /// nhập lại).
  Future<void> checkState({bool fromResume = false}) async {
    if (_checking) return;
    _checking = true;
    try {
      final pending = await _pending.hasPendingDelete();
      _pendingDelete = pending;
      if (pending) {
        if (!(fromResume && _needsReauth)) await _attemptSilentPendingDelete();
        notifyListeners();
        return;
      }
      _needsReauth = false;
      _account = _account ?? await _auth.currentUser();
      notifyListeners();
    } finally {
      _checking = false;
    }
  }

  Future<bool> _attemptSilentPendingDelete() async {
    try {
      final acc = await _auth.signInSilently();
      if (acc == null) {
        _account = null;
        _needsReauth = true;
        return false;
      }
      _account = acc;
      await _backups.deleteAll();
      await _auth.disconnect();
      await _pending.clearPendingDelete();
      _account = null;
      _pendingDelete = false;
      _needsReauth = false;
      return true;
    } on SocketException {
      _needsReauth = false;
      return false;
    } on Object {
      // Lỗi mạng/tạm thời khác: giữ cờ chờ để thử lại; không khẳng định hết phiên nếu chỉ lỗi I/O.
      _needsReauth = false;
      return false;
    }
  }

  /// Xóa mọi bản trên Drive (khi xóa toàn bộ dữ liệu hoặc ngắt Drive kèm xóa); chưa xóa được thì ghi cờ chờ xóa và
  /// trả `false`.
  Future<bool> deleteAllRemote() async {
    try {
      var acc = _account ?? await _auth.currentUser();
      acc ??= await _auth.signInSilently();
      if (acc == null) {
        await _pending.markPendingDelete();
        _pendingDelete = true;
        _needsReauth = true;
        _account = null;
        notifyListeners();
        return false;
      }
      await _backups.deleteAll();
      try {
        await _auth.disconnect();
      } on Object {
        // Đã xóa dữ liệu Drive mà thu hồi token lỗi tạm: bỏ qua.
      }
      await _pending.clearPendingDelete();
      _account = null;
      _pendingDelete = false;
      _needsReauth = false;
      notifyListeners();
      return true;
    } on Object {
      await _pending.markPendingDelete();
      _pendingDelete = true;
      _needsReauth = false;
      notifyListeners();
      return false;
    }
  }

  Future<GoogleAuthOutcome> signIn() async {
    final res = await _auth.signIn();
    if (res is GoogleAuthSignedIn) {
      _account = res.account;
      notifyListeners();
    }
    return res;
  }

  /// Đăng xuất rồi đăng nhập lại để chọn tài khoản khác.
  Future<GoogleAuthOutcome> switchAccount() async {
    try {
      await _auth.signOut();
    } on Object {
      // Vẫn thử đăng nhập lại.
    }
    _account = null;
    notifyListeners();
    return signIn();
  }

  /// Còn phiên đăng nhập dùng được (không cần hỏi người dùng).
  Future<bool> hasSession() async => await _auth.authHeaders() != null;

  Future<CloudBackupInfo> upload(Uint8List bytes) => _backups.upload(bytes);

  Future<List<CloudBackupInfo>> list() => _backups.listBackups();

  Future<Uint8List> download(String id) => _backups.download(id);

  /// Ngắt kết nối trên máy (không xóa bản trên Drive).
  Future<void> disconnect() async {
    try {
      await _auth.disconnect();
    } on Object {
      // Bỏ qua khi đang offline.
    }
    _account = null;
    notifyListeners();
  }

  /// Cờ chờ xóa: [interactiveSignIn] đăng nhập lại để xóa; không thì bỏ cờ (người dùng tự xóa). Trả `true` khi xong.
  Future<bool> resolvePendingDelete({required bool interactiveSignIn}) async {
    if (!interactiveSignIn) {
      await _pending.clearPendingDelete();
      _pendingDelete = false;
      _needsReauth = false;
      notifyListeners();
      return true;
    }
    final auth = await _auth.signIn();
    if (auth is! GoogleAuthSignedIn) return false;
    try {
      await _backups.deleteAll();
      await _auth.disconnect();
      await _pending.clearPendingDelete();
      _account = null;
      _pendingDelete = false;
      _needsReauth = false;
      notifyListeners();
      return true;
    } on Object {
      notifyListeners();
      return false;
    }
  }
}
