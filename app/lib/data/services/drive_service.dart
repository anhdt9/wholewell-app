/// Google Drive: tài khoản đang đăng nhập, cờ chờ xóa bản trên Drive, tải lên, tải về, xóa (PR 6.9b).
///
/// Dùng chung cho sao lưu (`BackupRepository`) và xóa toàn bộ dữ liệu (`OnboardingRepository`). Báo người nghe khi
/// tài khoản hoặc cờ chờ xóa đổi.
library;

import 'dart:async';
import 'dart:io' show SocketException;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../domain/models/pending_delete_outcome.dart';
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

  /// Đã hủy (`AppBootstrap.dispose`): việc đang chờ Drive hay đăng nhập xong sau đó thì không báo đổi nữa (rà soát
  /// 09/12/2026, mục 9.1).
  bool _disposed = false;

  GoogleAuthAccount? _account;

  /// Tài khoản vừa đăng nhập để xóa theo cờ chưa ghi tài khoản, đang chờ người dùng xác nhận.
  GoogleAuthAccount? _awaitingConfirm;
  bool _pendingDelete = false;
  bool _needsReauth = false;
  bool _wrongAccount = false;
  bool _checking = false;

  /// Việc đang xóa hay tải lên Drive; null khi không có. Các việc này làm lần lượt: yêu cầu xóa cũ không được chạy xen
  /// vào lúc đang tải bản mới lên.
  Future<void>? _driveJob;

  Future<T> _exclusive<T>(Future<T> Function() action) async {
    while (_driveJob != null) {
      await _driveJob;
    }
    final done = Completer<void>();
    _driveJob = done.future;
    try {
      return await action();
    } finally {
      _driveJob = null;
      done.complete();
    }
  }

  /// Tài khoản Google đang đăng nhập (null: chưa đăng nhập).
  GoogleAuthAccount? get account => _account;

  /// Còn bản trên Drive chưa xóa được (mất mạng hoặc hết phiên).
  bool get pendingDelete => _pendingDelete;

  /// Cần đăng nhập lại mới xóa được bản trên Drive.
  bool get needsReauth => _needsReauth;

  /// Lần thử xóa gần nhất (kể cả thử lại im lặng) gặp tài khoản Google khác tài khoản đã yêu cầu xóa.
  bool get wrongAccount => _wrongAccount;

  /// Đọc cờ chờ xóa và tài khoản hiện tại; còn cờ thì thử xóa lặng lẽ (trừ khi quay lại tiền cảnh mà đã biết cần đăng
  /// nhập lại).
  Future<void> checkState({bool fromResume = false}) async {
    if (_checking) return;
    _checking = true;
    // Chỉ báo khi trạng thái thật sự đổi: trước đây lần nào quay lại app cũng báo, làm Hôm nay dựng lại cả trang (rà
    // soát 03/12, H4).
    final before = (_pendingDelete, _needsReauth, _wrongAccount, _account?.id);
    try {
      final pending = await _pending.hasPendingDelete();
      _pendingDelete = pending;
      if (pending) {
        if (!(fromResume && _needsReauth)) {
          await _exclusive(() async {
            // Lượt tải lên vừa xong có thể đã xử lý cờ trong lúc chờ.
            _pendingDelete = await _pending.hasPendingDelete();
            if (_pendingDelete) await _attemptSilentPendingDelete();
          });
        }
        return;
      }
      _needsReauth = false;
      _wrongAccount = false;
      _account = _account ?? await _auth.currentUser();
    } finally {
      _checking = false;
      if ((_pendingDelete, _needsReauth, _wrongAccount, _account?.id) != before) notifyListeners();
    }
  }

  Future<bool> _attemptSilentPendingDelete() async {
    try {
      final target = await _pending.pendingAccountId();
      final acc = await _auth.signInSilently();
      // Không có phiên, cờ chưa ghi tài khoản (cần người dùng xác nhận), hoặc phiên là tài khoản khác: không xóa. Còn
      // phiên của tài khoản khác thì đăng xuất luôn, để không lệnh Drive nào sau đó chạy trên tài khoản ấy.
      if (acc == null || target == null || acc.id != target) {
        if (acc != null) await _signOutQuietly();
        _account = null;
        _needsReauth = true;
        _wrongAccount = acc != null && target != null;
        return false;
      }
      _account = acc;
      await _backups.deleteAll();
      await _auth.disconnect();
      await _pending.clearPendingDelete();
      _account = null;
      _pendingDelete = false;
      _wrongAccount = false;
      _needsReauth = false;
      return true;
    } on SocketException {
      _needsReauth = false;
      return false;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_service');
      // Lỗi mạng/tạm thời khác: giữ cờ chờ để thử lại; không khẳng định hết phiên nếu chỉ lỗi I/O.
      _needsReauth = false;
      return false;
    }
  }

  /// Xóa mọi bản trên Drive (khi xóa toàn bộ dữ liệu hoặc ngắt Drive kèm xóa); chưa xóa được thì ghi cờ chờ xóa và
  /// trả `false`.
  Future<bool> deleteAllRemote() => _exclusive(_deleteAllRemote);

  Future<bool> _deleteAllRemote() async {
    GoogleAuthAccount? acc;
    try {
      acc = _account ?? await _auth.currentUser();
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
      } on Object catch (e, st) {
        ErrorReporter.report(e, st, source: 'drive_service');
        // Đã xóa dữ liệu Drive mà thu hồi token lỗi tạm: bỏ qua.
      }
      await _pending.clearPendingDelete();
      _account = null;
      _pendingDelete = false;
      _wrongAccount = false;
      _needsReauth = false;
      notifyListeners();
      return true;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_service');
      // Ghi kèm tài khoản đích để lần thử lại chỉ xóa trên đúng tài khoản này.
      await _pending.markPendingDelete(accountId: acc?.id);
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
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_service');
      // Vẫn thử đăng nhập lại.
    }
    _account = null;
    notifyListeners();
    return signIn();
  }

  /// Còn phiên đăng nhập dùng được (không cần hỏi người dùng).
  Future<bool> hasSession() async => await _auth.authHeaders() != null;

  /// Tải bản sao lưu mới lên. Còn yêu cầu xóa của đúng tài khoản này thì xóa các bản cũ và bỏ cờ trước: để cờ lại thì
  /// lần mở app sau xóa luôn bản vừa tải (rà soát logic các luồng 17/12/2026, mục 1). Chưa xóa được thì lỗi, không tải.
  Future<CloudBackupInfo> upload(Uint8List bytes) => _exclusive(() async {
    await _finishPendingDelete();
    return _backups.upload(bytes);
  });

  Future<void> _finishPendingDelete() async {
    if (!await _pending.hasPendingDelete()) return;
    final target = await _pending.pendingAccountId();
    // Cờ chưa ghi tài khoản không bao giờ xóa im lặng (chỉ xóa sau khi người dùng xác nhận đúng email): giữ cờ.
    if (target == null) return;
    final acc = await _auth.currentUser() ?? await _auth.signInSilently();
    if (acc == null) throw StateError('Drive account unknown while a delete request is pending');
    // Cờ của tài khoản khác: không đụng tới bản trên tài khoản đang dùng.
    if (acc.id != target) return;
    await _backups.deleteAll();
    await _pending.clearPendingDelete();
    _pendingDelete = false;
    _wrongAccount = false;
    _needsReauth = false;
    notifyListeners();
  }

  Future<List<CloudBackupInfo>> list() => _backups.listBackups();

  Future<Uint8List> download(String id) => _backups.download(id);

  /// Ngắt kết nối trên máy (không xóa bản trên Drive).
  Future<void> disconnect() async {
    try {
      await _auth.disconnect();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_service');
      // Bỏ qua khi đang offline.
    }
    _account = null;
    notifyListeners();
  }

  /// Cờ chờ xóa: [interactiveSignIn] đăng nhập lại để xóa; không thì bỏ cờ (người dùng tự xóa).
  ///
  /// Chỉ xóa khi tài khoản vừa đăng nhập đúng là tài khoản đã yêu cầu xóa; khác thì đăng xuất, giữ cờ, trả
  /// [PendingDeleteStatus.wrongAccount]. Cờ chưa ghi tài khoản thì trả [PendingDeleteStatus.needsConfirm] kèm email để
  /// người dùng xác nhận qua [confirmPendingDelete].
  Future<PendingDeleteOutcome> resolvePendingDelete({required bool interactiveSignIn}) async {
    _awaitingConfirm = null;
    _wrongAccount = false;
    if (!interactiveSignIn) {
      await _pending.clearPendingDelete();
      _pendingDelete = false;
      _wrongAccount = false;
      _needsReauth = false;
      notifyListeners();
      return PendingDeleteOutcome.deleted;
    }
    final target = await _pending.pendingAccountId();
    final auth = await _auth.signIn();
    if (auth is! GoogleAuthSignedIn) return PendingDeleteOutcome.failed;
    final acc = auth.account;
    if (target == null) {
      _awaitingConfirm = acc;
      return PendingDeleteOutcome(PendingDeleteStatus.needsConfirm, email: acc.email);
    }
    if (acc.id != target) {
      await _signOutQuietly();
      _needsReauth = true;
      _wrongAccount = true;
      notifyListeners();
      return PendingDeleteOutcome.wrongAccount;
    }
    return _exclusive(() => _deleteWith(acc));
  }

  /// Người dùng trả lời hộp xác nhận của [PendingDeleteStatus.needsConfirm]: [confirm] thì xóa trên tài khoản vừa đăng
  /// nhập; không thì đăng xuất, giữ cờ.
  Future<PendingDeleteOutcome> confirmPendingDelete({required bool confirm}) async {
    final acc = _awaitingConfirm;
    _awaitingConfirm = null;
    if (acc == null) return PendingDeleteOutcome.failed;
    if (!confirm) {
      await _signOutQuietly();
      notifyListeners();
      return PendingDeleteOutcome.cancelled;
    }
    return _exclusive(() => _deleteWith(acc));
  }

  /// Xóa trên [acc]. Lớp Drive lấy quyền từ phiên hiện hành, nên kiểm phiên đúng là [acc] ngay trước khi xóa; phiên đã
  /// đổi (vd. trong lúc hộp xác nhận đang mở) thì không xóa, đăng xuất, giữ cờ.
  Future<PendingDeleteOutcome> _deleteWith(GoogleAuthAccount acc) async {
    try {
      final current = await _auth.currentUser();
      if (current?.id != acc.id) {
        await _signOutQuietly();
        _needsReauth = true;
        _wrongAccount = true;
        notifyListeners();
        return PendingDeleteOutcome.wrongAccount;
      }
      await _backups.deleteAll();
      await _auth.disconnect();
      await _pending.clearPendingDelete();
      _account = null;
      _pendingDelete = false;
      _wrongAccount = false;
      _needsReauth = false;
      notifyListeners();
      return PendingDeleteOutcome.deleted;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_service');
      notifyListeners();
      return PendingDeleteOutcome.failed;
    }
  }

  Future<void> _signOutQuietly() async {
    try {
      await _auth.signOut();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_service');
      // Bỏ qua: không xóa gì trên tài khoản này.
    }
    _account = null;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
