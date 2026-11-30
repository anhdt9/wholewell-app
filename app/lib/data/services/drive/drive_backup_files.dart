/// Tệp sao lưu đã mã hóa trên Google Drive `appDataFolder` (phần trong của `DriveService`): interface, bản giả.
/// Bản thật `GoogleDriveBackupFiles` ở `google_drive.dart`.
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

class CloudBackupInfo {
  final String id;
  final String name;
  final DateTime modifiedAt;
  final int sizeBytes;

  const CloudBackupInfo({
    required this.id,
    this.name = 'wholewell.wwbackup',
    required this.modifiedAt,
    required this.sizeBytes,
  });
}

/// Tệp sao lưu trong thư mục ẩn `appDataFolder` của Google Drive.
abstract interface class DriveBackupFiles {
  Future<List<CloudBackupInfo>> listBackups();
  Future<CloudBackupInfo?> latestBackup();
  Future<CloudBackupInfo> upload(Uint8List encryptedBackupBytes);
  Future<Uint8List> download(String id);
  Future<void> deleteAll();
}

class _FakeBackupRecord {
  final CloudBackupInfo info;
  final Uint8List bytes;
  const _FakeBackupRecord(this.info, this.bytes);
}

class FakeDriveBackupFiles implements DriveBackupFiles {
  static const int maxRetainedBackups = 3;

  final List<_FakeBackupRecord> _records = [];
  int _seq = 1;
  Object? errorOnList;
  Object? errorOnUpload;
  Object? errorOnDownload;
  Object? errorOnDelete;
  int deleteAllCalls = 0;

  void seedBackup({required Uint8List bytes, DateTime? modifiedAt, String? id, String? name}) {
    final idx = _seq++;
    final info = CloudBackupInfo(
      id: id ?? 'fake-cloud-$idx',
      name: name ?? 'wholewell-backup-$idx.wwbackup',
      modifiedAt: modifiedAt ?? clock.now(),
      sizeBytes: bytes.length,
    );
    _records.insert(0, _FakeBackupRecord(info, Uint8List.fromList(bytes)));
    _records.sort((a, b) => b.info.modifiedAt.compareTo(a.info.modifiedAt));
  }

  @override
  Future<List<CloudBackupInfo>> listBackups() async {
    if (errorOnList != null) Error.throwWithStackTrace(errorOnList!, StackTrace.current);
    return [for (final r in _records) r.info];
  }

  @override
  Future<CloudBackupInfo?> latestBackup() async {
    final list = await listBackups();
    return list.isEmpty ? null : list.first;
  }

  @override
  Future<CloudBackupInfo> upload(Uint8List encryptedBackupBytes) async {
    if (errorOnUpload != null) Error.throwWithStackTrace(errorOnUpload!, StackTrace.current);
    final copy = Uint8List.fromList(encryptedBackupBytes);
    final idx = _seq++;
    final info = CloudBackupInfo(
      id: 'fake-cloud-$idx',
      name: 'wholewell-backup-$idx.wwbackup',
      modifiedAt: clock.now().add(Duration(milliseconds: idx)),
      sizeBytes: copy.length,
    );
    _records.insert(0, _FakeBackupRecord(info, copy));
    if (_records.length > maxRetainedBackups) {
      _records.removeRange(maxRetainedBackups, _records.length);
    }
    return info;
  }

  @override
  Future<Uint8List> download(String id) async {
    if (errorOnDownload != null) Error.throwWithStackTrace(errorOnDownload!, StackTrace.current);
    final rec = _records.cast<_FakeBackupRecord?>().firstWhere((r) => r?.info.id == id, orElse: () => null);
    if (rec == null) throw StateError('No cloud backup with id $id');
    return Uint8List.fromList(rec.bytes);
  }

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    if (errorOnDelete != null) Error.throwWithStackTrace(errorOnDelete!, StackTrace.current);
    _records.clear();
  }
}
