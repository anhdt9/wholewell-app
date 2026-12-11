// Service và repository bản thật của PR 6.9b: Google Drive, thư viện DSLD, onboarding qua SessionLifecycle. Luồng qua
// màn (sao lưu, khôi phục, rút đồng ý) nằm ở test/backup_privacy_test.dart.
import 'package:app_core/app_core.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/dsld_repository.dart';
import 'package:wholewell/data/repositories/onboarding_repository.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/data/services/drive_service.dart';
import 'package:wholewell/data/services/dsld_library_service.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/data/services/session_lifecycle.dart';
import 'package:wholewell/domain/models/pending_delete_outcome.dart';
import 'package:wholewell/data/services/drive/drive_backup_files.dart';
import 'package:wholewell/data/services/drive/drive_pending_delete_store.dart';
import 'package:wholewell/data/services/drive/google_auth.dart';

class _FakeLifecycle implements SessionLifecycle {
  final calls = <String>[];
  bool created = true;

  @override
  final ValueNotifier<int> journalLoads = ValueNotifier(0);

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<bool> createForConsent(ConsentInput input) async {
    calls.add('create:${input.ageYears}:${input.sex?.name}:${input.caution}');
    return created;
  }

  @override
  Future<bool> upgradeConsent({required int ageYears, required Sex sex, required bool caution}) async {
    calls.add('upgrade:$ageYears:${sex.name}');
    return true;
  }

  @override
  Future<void> completeOnboarding() async => calls.add('completeOnboarding');

  @override
  Future<RestoreOutcome> restore(Uint8List bytes, String secret) => throw UnimplementedError();

  @override
  Future<void> checkAgeBump() async => calls.add('ageBump');

  @override
  Future<void> clear() async => calls.add('clear');
}

DriveService _drive(FakeGoogleAuth auth, FakeDriveBackupFiles backups, InMemoryDrivePendingDeleteStore pending) =>
    DriveService(auth: auth, backups: backups, pending: pending);

void main() {
  test(
    'Drive: xóa bản trên Drive khi chưa đăng nhập được thì ghi cờ chờ xóa; đăng nhập lại thì xóa và bỏ cờ',
    () async {
      final auth = FakeGoogleAuth()..silentRevoked = true;
      final backups = FakeDriveBackupFiles();
      final pending = InMemoryDrivePendingDeleteStore();
      final drive = _drive(auth, backups, pending);
      addTearDown(drive.dispose);
      await backups.upload(Uint8List.fromList([1, 2, 3]));

      expect(await drive.deleteAllRemote(), isFalse);
      expect((drive.pendingDelete, drive.needsReauth, await pending.hasPendingDelete()), (true, true, true));

      // Quay lại tiền cảnh khi đã biết cần đăng nhập lại: không thử lặng lẽ nữa.
      final silentBefore = auth.signInSilentlyCalls;
      await drive.checkState(fromResume: true);
      expect(auth.signInSilentlyCalls, silentBefore);

      // Lúc ghi cờ chưa biết tài khoản: đăng nhập lại phải xác nhận đúng tài khoản rồi mới xóa (kiểm toán 02/12/2026).
      expect((await drive.resolvePendingDelete(interactiveSignIn: true)).status, PendingDeleteStatus.needsConfirm);
      expect((await drive.confirmPendingDelete(confirm: true)).isDeleted, isTrue);
      expect((drive.pendingDelete, drive.account), (false, null));
      expect(await backups.listBackups(), isEmpty);
    },
  );

  test('Drive: đăng nhập, đổi tài khoản, ngắt kết nối giữ bản trên Drive', () async {
    final auth = FakeGoogleAuth();
    final backups = FakeDriveBackupFiles();
    final drive = _drive(auth, backups, InMemoryDrivePendingDeleteStore());
    addTearDown(drive.dispose);
    expect(await drive.signIn(), isA<GoogleAuthSignedIn>());
    expect((drive.account?.email, await drive.hasSession()), ('test@example.com', true));
    await drive.switchAccount();
    expect(auth.signOutCalls, 1);
    await backups.upload(Uint8List.fromList([1]));
    await drive.disconnect();
    expect((drive.account, (await backups.listBackups()).length), (null, 1));
  });

  test('DSLD: mở một lần; mở lỗi thì hỏng; repository đọc thư viện đã mở', () async {
    final service = DsldLibraryService();
    addTearDown(service.dispose);
    final repo = LibraryDsldRepository(service);
    expect(await repo.searchByName('x'), isEmpty);

    var opens = 0;
    await service.ensureOpen(() async {
      opens++;
      return FakeDsldLibraryRepository();
    });
    await service.ensureOpen(() async => throw StateError('không mở lại'));
    expect((opens, repo.available, repo.broken, repo.preparing), (1, true, false, false));

    final broken = DsldLibraryService();
    addTearDown(broken.dispose);
    await broken.ensureOpen(() async => throw const DsldLibraryIntegrityException('sai mã băm'));
    expect((LibraryDsldRepository(broken).broken, broken.library), (true, null));
  });

  test('onboarding: đồng ý, hồ sơ cơ thể rồi sang màn chính; xóa dữ liệu kèm Drive', () async {
    final journal = InMemoryJournalRepository();
    final lifecycle = _FakeLifecycle();
    final auth = FakeGoogleAuth(
      initialUser: const GoogleAuthAccount(id: '1', email: 'a@example.com'),
    );
    final drive = _drive(auth, FakeDriveBackupFiles(), InMemoryDrivePendingDeleteStore());
    addTearDown(drive.dispose);
    final repo = JournalOnboardingRepository(
      db: MemoryJournalDbService(journal),
      drive: drive,
      lifecycle: lifecycle,
      minProfileAge: 18,
    );

    expect(await repo.completeFirstConsent(ageYears: 30, sex: Sex.male, caution: true), isA<Ok<void>>());
    lifecycle.created = false;
    expect(await repo.completeFirstConsent(ageYears: 30, sex: Sex.female, caution: false), isA<Err<void>>());

    const profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);
    expect(await repo.saveBodyProfile(profile), isA<Ok<void>>());
    expect((await journal.loadProfile())?.heightCm, 170);
    expect(await journal.loadHideCalories(), isFalse);
    // Người cài mới: thẻ Vận động tuần này bật sẵn (đặc tả activity-weekly, câu hỏi 2).
    expect(await journal.getUiState(UiStateKeys.todayActivityCard), '1');

    final wiped = await repo.withdrawConsentAndReset(deleteDriveBackup: true);
    expect((wiped as Ok<bool>).value, isTrue);
    expect(lifecycle.calls, ['create:30:male:true', 'create:30:female:false', 'completeOnboarding', 'clear']);
  });
}
