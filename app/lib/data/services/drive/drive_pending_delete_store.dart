/// Cờ "còn bản trên Drive chưa xóa được", lưu ngoài CSDL mã hóa (phần trong của `DriveService`).
library;

import 'dart:convert';
import 'dart:io';

/// Cờ chờ xóa bản sao lưu Drive nằm ngoài CSDL đã mã hóa (đồng bộ khi xóa sạch cục bộ).
abstract interface class DrivePendingDeleteStore {
  Future<bool> hasPendingDelete();
  Future<void> markPendingDelete();
  Future<void> clearPendingDelete();
}

class InMemoryDrivePendingDeleteStore implements DrivePendingDeleteStore {
  bool _pending = false;

  @override
  Future<bool> hasPendingDelete() async => _pending;

  @override
  Future<void> markPendingDelete() async {
    _pending = true;
  }

  @override
  Future<void> clearPendingDelete() async {
    _pending = false;
  }
}

class FileDrivePendingDeleteStore implements DrivePendingDeleteStore {
  final File file;

  const FileDrivePendingDeleteStore(this.file);

  @override
  Future<bool> hasPendingDelete() async {
    if (!file.existsSync()) return false;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      return decoded is Map && decoded['pendingDelete'] == true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> markPendingDelete() async {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode({'pendingDelete': true}), flush: true);
  }

  @override
  Future<void> clearPendingDelete() async {
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}
