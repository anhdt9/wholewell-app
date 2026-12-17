// Bản sao lưu quá lớn.
// (Tách từ `audit_logic_dsld_backup_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/drive_service.dart';
import 'package:wholewell/ui/backup/view_models/backup_view_model.dart';
import 'package:wholewell/ui/backup/widgets/create_backup_screen.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('Mục 4: bản sao lưu quá lớn', () {
    test('vượt giới hạn: không mở chỗ lưu, không tải lên Drive, không ghi mốc sao lưu', () async {
      final dir = Directory.systemTemp.createTempSync('ww_backup_limit_');
      final keys = FakeSecureKeyStore();
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      DbOpener opener() =>
          DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);
      final created = await opener().createNew(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
      );
      final seed = (created as Opened).repository;
      await seed.saveOnboardingStep(OnboardingStep.done);
      await seed.addWater(DateTime(2026, 11, 24, 9), 250);
      await seed.close();
      final files = FakeBackupFileService();
      final app = testAppWithOpener(opener(), backupFiles: files);
      await app.start();
      addTearDown(() async {
        await app.journalDb.journal?.close();
        app.dispose();
      });
      final journal = app.journalDb.journal!;
      final drive = FakeDriveBackupFiles();
      final driveService = DriveService(
        auth: FakeGoogleAuth(),
        backups: drive,
        pending: InMemoryDrivePendingDeleteStore(),
      );
      addTearDown(driveService.dispose);
      await driveService.signIn();
      final repo = JournalBackupRepository(
        db: app.journalDb,
        files: files,
        drive: driveService,
        lifecycle: app,
        memoryKiB: 256,
        iterations: 1,
        maxBackupFileBytes: 64,
      );

      final file = await repo.createFileBackup('secret-1234');
      expect((file as Err<String?>).error, isA<BackupSizeLimitExceeded>());
      expect(files.savedFiles, isEmpty);
      final driveRes = await repo.createDriveBackup('secret-1234');
      expect(driveRes, isA<Err<void>>());
      expect((driveRes as Err<void>).error, isA<BackupSizeLimitExceeded>());
      expect(await drive.listBackups(), isEmpty);
      expect(await journal.getUiState(UiStateKeys.lastFileBackupAt), isNull);
      expect(await journal.getUiState(UiStateKeys.lastDriveBackupAt), isNull);

      // Trong giới hạn thì tạo được như cũ.
      final ok = JournalBackupRepository(
        db: app.journalDb,
        files: files,
        drive: app.drive,
        lifecycle: app,
        memoryKiB: 256,
        iterations: 1,
      );
      expect(await ok.createFileBackup('secret-1234'), isA<Ok<String?>>());
      expect(files.savedFiles, hasLength(1));

      // Mật khẩu đặt có khoảng trắng cuối: khôi phục được khi gõ đúng như vậy, và gõ thừa khoảng trắng vẫn mở được bản
      // có mật khẩu không khoảng trắng (rà soát luồng màn hình 17/12/2026, mục 2.1).
      await ok.createFileBackup('mat khau ');
      Future<RestoreResult> restore(int i, String secret) async =>
          (await ok.restoreFromFile(files.savedFiles[i].bytes, secret) as Ok<RestoreResult>).value;
      expect(await restore(1, 'mat khau'), RestoreResult.wrongSecretOrCorrupted);
      expect(await restore(1, 'mat khau '), RestoreResult.succeeded);
      expect(await restore(0, ' secret-1234 '), RestoreResult.succeeded);
    });

    testWidgets('màn Tạo tệp sao lưu: quá lớn thì hiện hộp thoại "Chưa lưu được" có nút Đóng', (tester) async {
      final backup = FakeBackupRepository()..createFileResult = const Result.error(BackupSizeLimitExceeded());
      final vm = BackupViewModel(backup: backup, settings: FakeSettingsRepository(SettingsData.empty));
      addTearDown(vm.dispose);
      await pumpScreen(tester, CreateBackupScreen(viewModel: vm), settle: false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tôi đã lưu mã này ở nơi an toàn.'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Tạo tệp'));
      await tester.pumpAndSettle();
      const msg = 'Nhật ký quá lớn để sao lưu vào một tệp. Dữ liệu trên máy vẫn nguyên.';
      expect(find.text(msg), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text(msg)), findsOneWidget);
      expect(find.text('Chưa lưu được'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Đóng'));
      await tester.pumpAndSettle();
      expect(find.text(msg), findsNothing);
    });
  });
}
