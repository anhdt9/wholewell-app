// DriveService bị hủy khi đang đọc trạng thái.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/services/drive_service.dart';

import '../../helpers/pump_app.dart';

/// Cờ chờ xóa Drive đọc chậm: [gate] mở thì trả "còn cờ".
class _GatedPendingStore extends InMemoryDrivePendingDeleteStore {
  final gate = Completer<void>();

  @override
  Future<bool> hasPendingDelete() async {
    await gate.future;
    return true;
  }
}

void main() {
  test('9.1: DriveService đang đọc trạng thái thì bị hủy: xong sau đó không báo người nghe', () async {
    final pending = _GatedPendingStore();
    final drive = DriveService(auth: FakeGoogleAuth(), backups: FakeDriveBackupFiles(), pending: pending);
    final check = drive.checkState();
    drive.dispose();
    pending.gate.complete();
    // Trước khi sửa: báo người nghe sau khi hủy, bản debug ném "used after being disposed".
    await expectLater(check, completes);
  });
}
