// Tải bản sao lưu từ Drive: giới hạn cỡ tệp.
// (Tách từ `audit_chat_luong_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/data/services/drive/google_drive.dart' show readBackupStream;
import 'package:wholewell/data/services/drive_service.dart';

import '../../helpers/pump_app.dart';

void main() {
  final pack = testPack;

  group('mục 6: tải bản sao lưu từ Drive', () {
    test('luồng lớn hơn 50 MiB: dừng đọc ngay khi vượt, báo như tệp hỏng', () async {
      const mib = 1024 * 1024;
      var read = 0;
      final chunk = List<int>.filled(mib, 0);
      Stream<List<int>> sixtyMib() async* {
        for (var i = 0; i < 60; i++) {
          read++;
          yield chunk;
        }
      }

      await expectLater(
        readBackupStream(sixtyMib()),
        throwsA(isA<BackupCorruptedException>().having((e) => e.reason, 'reason', 'too_large')),
      );
      expect(read, 51, reason: 'ngừng đọc ngay ở khối vượt 50 MiB');
      expect(BackupCodec.maxBackupFileBytes, 50 * mib);
    });

    test('Drive báo trước cỡ tệp vượt giới hạn: không đọc khối nào', () async {
      var listened = false;
      final source = StreamController<List<int>>(onListen: () => listened = true);
      // Không ai nghe nên close() không xong: không chờ.
      addTearDown(() => unawaited(source.close()));
      await expectLater(
        readBackupStream(source.stream, declaredLength: 51 * 1024 * 1024),
        throwsA(isA<BackupCorruptedException>()),
      );
      expect(listened, isFalse);
    });

    test('tệp trong giới hạn: đọc đủ', () async {
      final bytes = await readBackupStream(
        Stream.fromIterable([
          [1, 2],
          [3],
        ]),
        maxBytes: 3,
      );
      expect(bytes, [1, 2, 3]);
    });

    test('khôi phục từ Drive khi tệp quá lớn: báo "sai mã hoặc tệp hỏng" như bộ giải mã, không lỗi lạ', () async {
      final app = testApp(pack: pack);
      addTearDown(app.dispose);
      final drive = FakeDriveBackupFiles()..errorOnDownload = const BackupCorruptedException('too_large');
      final driveService = DriveService(
        auth: FakeGoogleAuth(),
        backups: drive,
        pending: InMemoryDrivePendingDeleteStore(),
      );
      addTearDown(driveService.dispose);
      final repo = JournalBackupRepository(
        db: app.journalDb,
        files: FakeBackupFileService(),
        drive: driveService,
        lifecycle: app,
      );
      final r = await repo.restoreFromDrive('b1', 'secret-1234');
      expect((r as Ok<RestoreResult>).value, RestoreResult.wrongSecretOrCorrupted);
    });
  });
}
