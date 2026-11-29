// BackupViewModel (PR 6.2): trạng thái từ repository và cache cài đặt, thao tác qua Command.
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/backup/view_models/backup_view_model.dart';

import '../../../../testing/fakes/fake_backup_repository.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';

void main() {
  final file = DateTime.utc(2026, 11, 28, 20);
  final drive = DateTime.utc(2026, 11, 29, 6, 15);

  ({BackupViewModel vm, FakeBackupRepository backup, FakeSettingsRepository settings}) make([
    SettingsData data = SettingsData.empty,
  ]) {
    final backup = FakeBackupRepository();
    final settings = FakeSettingsRepository(data);
    final vm = BackupViewModel(backup: backup, settings: settings);
    addTearDown(vm.dispose);
    return (vm: vm, backup: backup, settings: settings);
  }

  test('đọc lần sao lưu tệp, Drive và đồng ý Drive từ cài đặt; chưa có thì null / chưa bật', () {
    expect(make().vm.driveEnabled, isFalse);
    expect(make().vm.lastFileBackupAt, isNull);

    final (:vm, backup: _, settings: _) = make(
      SettingsData(
        driveConsent: HealthConsentStatus('mvp-1', drive),
        uiState: {
          UiStateKeys.lastFileBackupAt: '${file.millisecondsSinceEpoch}',
          UiStateKeys.lastDriveBackupAt: '${drive.millisecondsSinceEpoch}',
        },
      ),
    );
    expect(vm.driveEnabled, isTrue);
    expect(vm.lastFileBackupAt, file.toLocal());
    expect(vm.lastDriveBackupAt, drive.toLocal());
  });

  test('trạng thái Drive đổi ở repository thì báo người nghe', () {
    final (:vm, :backup, settings: _) = make();
    var notified = 0;
    vm.addListener(() => notified++);
    backup.driveAccount = const GoogleAuthAccount(id: 'u1', email: 'a@example.com');
    backup.setPendingDelete(active: true, needsReauth: true);
    expect(notified, 2);
    expect(vm.driveAccount?.email, 'a@example.com');
    expect(vm.pendingDriveDelete, isTrue);
    expect(vm.pendingDriveDeleteNeedsReauth, isTrue);
  });

  test('Command chuyển đối số và trả kết quả của repository, kể cả lỗi', () async {
    final (:vm, :backup, settings: _) = make();
    expect(vm.newRecoveryKey(), backup.recoveryKey);

    await vm.createFileBackup.execute('mat-khau-1');
    expect(okValue(vm.createFileBackup), 'wholewell.wwbackup');

    backup.restoreResult = const Result.ok(RestoreResult.wrongSecretOrCorrupted);
    await vm.restoreFromFile.execute((bytes: Uint8List(3), secret: 'sai'));
    expect(okValue(vm.restoreFromFile), RestoreResult.wrongSecretOrCorrupted);

    await vm.restoreFromDrive.execute((backupId: 'b1', secret: 'dung'));
    await vm.signInDrive.execute(true);
    await vm.disconnectDrive.execute(true);
    await vm.resolvePendingDriveDelete.execute(false);
    expect(backup.calls, [
      'createFileBackup:mat-khau-1',
      'restoreFromFile:3:sai',
      'restoreFromDrive:b1:dung',
      'signInDrive:true',
      'disconnectDrive:true',
      'resolvePendingDriveDelete:false',
    ]);

    backup.createDriveResult = const Result.error(UnavailableException('mất mạng'));
    await vm.createDriveBackup.execute('k');
    expect(vm.createDriveBackup.error, isTrue);
  });

  test('dispose thôi nghe repository và cài đặt', () {
    final backup = FakeBackupRepository();
    final settings = FakeSettingsRepository();
    BackupViewModel(backup: backup, settings: settings).dispose();
    expect(settings.watchers, 0);
    expect(backup.listening, isFalse);
  });
}

T? okValue<T>(Command<T> c) => switch (c.result) {
  Ok<T>(:final value) => value,
  _ => null,
};
