/// Cờ "còn bản trên Drive chưa xóa được", lưu ngoài CSDL mã hóa (phần trong của `DriveService`).
///
/// Cờ ghi kèm mã tài khoản Google đích (`GoogleAuthAccount.id`, không phải email, không có dữ liệu sức khỏe) để lần thử
/// lại không xóa nhầm bản sao lưu của tài khoản khác (kiểm toán 02/12/2026, phần D).
library;

import 'dart:convert';
import 'dart:io';

import 'package:app_core/app_core.dart';

/// Cờ chờ xóa bản sao lưu Drive nằm ngoài CSDL đã mã hóa (đồng bộ khi xóa sạch cục bộ).
abstract interface class DrivePendingDeleteStore {
  Future<bool> hasPendingDelete();

  /// Mã tài khoản Google đích của yêu cầu đang chờ; null khi không có cờ hoặc cờ chưa ghi tài khoản (cờ cũ, hay lúc
  /// yêu cầu chưa biết tài khoản).
  Future<String?> pendingAccountId();

  /// Ghi cờ chờ xóa cho tài khoản [accountId]. [accountId] null thì giữ mã đã ghi trước đó (nếu có).
  Future<void> markPendingDelete({String? accountId});
  Future<void> clearPendingDelete();
}

class InMemoryDrivePendingDeleteStore implements DrivePendingDeleteStore {
  bool _pending = false;
  String? _accountId;

  @override
  Future<bool> hasPendingDelete() async => _pending;

  @override
  Future<String?> pendingAccountId() async => _pending ? _accountId : null;

  @override
  Future<void> markPendingDelete({String? accountId}) async {
    if (!_pending) _accountId = null;
    _pending = true;
    _accountId = accountId ?? _accountId;
  }

  @override
  Future<void> clearPendingDelete() async {
    _pending = false;
    _accountId = null;
  }
}

class FileDrivePendingDeleteStore implements DrivePendingDeleteStore {
  final File file;

  const FileDrivePendingDeleteStore(this.file);

  Map<Object?, Object?>? _read() {
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      return decoded is Map && decoded['pendingDelete'] == true ? decoded : null;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'drive_pending_delete_store');
      return null;
    }
  }

  @override
  Future<bool> hasPendingDelete() async => _read() != null;

  @override
  Future<String?> pendingAccountId() async {
    final id = _read()?['accountId'];
    return id is String && id.isNotEmpty ? id : null;
  }

  @override
  Future<void> markPendingDelete({String? accountId}) async {
    final id = accountId ?? await pendingAccountId();
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode({'pendingDelete': true, 'accountId': ?id}), flush: true);
  }

  @override
  Future<void> clearPendingDelete() async {
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}
