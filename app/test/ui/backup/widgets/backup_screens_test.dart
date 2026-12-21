// Màn Sao lưu (PR 6.2): dựng với ViewModel dùng bản giả repository. Luồng có chuyển màn (router) nằm ở
// test/backup_privacy_test.dart.
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/models/pending_delete_outcome.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/backup/view_models/backup_view_model.dart';
import 'package:wholewell/ui/backup/widgets/backup_restore_screen.dart';
import 'package:wholewell/ui/backup/widgets/create_backup_screen.dart';
import 'package:wholewell/ui/backup/widgets/drive_consent_screen.dart';
import 'package:wholewell/ui/backup/widgets/restore_backup_screen.dart';
import 'package:wholewell/ui/backup/widgets/restore_drive_backup_screen.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import '../../../../testing/fakes/fake_backup_repository.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

BackupViewModel _vm(FakeBackupRepository backup, [SettingsData settings = SettingsData.empty]) {
  final vm = BackupViewModel(backup: backup, settings: FakeSettingsRepository(settings));
  addTearDown(vm.dispose);
  return vm;
}

/// Nút chữ đứng riêng có biểu tượng đầu nút (ui-dong-bo, "Nhận ra chỗ bấm được").
void _expectTextButtonIcon(String label, IconData icon) => expect(
  find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.bySubtype<TextButton>()),
    matching: find.byIcon(icon),
  ),
  findsOneWidget,
  reason: label,
);

void main() {
  testWidgets('Sao lưu và khôi phục: tệp trên máy và Google Drive là hai thẻ riêng, mỗi thẻ đủ việc của nó', (
    tester,
  ) async {
    await pumpScreen(tester, BackupRestoreScreen(viewModel: _vm(FakeBackupRepository())));
    Finder cardOf(String text) => find.ancestor(of: find.text(text), matching: find.byType(AppCard));
    final local = cardOf('Tệp mã hóa trên máy');
    final cloud = cardOf('Google Drive (tùy chọn)');
    expect(local, findsOneWidget);
    expect(cloud, findsOneWidget);
    expect(tester.widget(local), isNot(same(tester.widget(cloud))));
    for (final (title, actions) in [
      (local, ['Tạo tệp sao lưu', 'Khôi phục từ tệp']),
      (cloud, ['Kết nối Drive', 'Khôi phục từ Drive']),
    ]) {
      for (final action in actions) {
        expect(
          find.descendant(of: title, matching: find.text(action)),
          findsOneWidget,
          reason: action,
        );
      }
    }
    expect(tester.getRect(local).bottom, lessThan(tester.getRect(cloud).top));
  });

  testWidgets('Sao lưu và khôi phục: trạng thái tệp và Drive, thẻ chờ xóa, ngắt Drive chưa xóa được', (tester) async {
    final backup = FakeBackupRepository()
      ..driveAccount = const GoogleAuthAccount(id: 'u1', email: 'a@example.com')
      ..setPendingDelete(active: true, needsReauth: true)
      ..disconnectResult = const Result.ok(false);
    final settings = SettingsData(driveConsent: HealthConsentStatus('mvp-1', DateTime(2026, 11, 29)));
    await pumpScreen(tester, BackupRestoreScreen(viewModel: _vm(backup, settings)));

    expect(find.text('Chưa sao lưu qua tệp'), findsOneWidget);
    expect(find.text('Tài khoản: a@example.com · Chưa sao lưu lên Drive'), findsOneWidget);
    expect(find.text('Chưa xóa được bản trên Google Drive do hết phiên đăng nhập.'), findsOneWidget);

    // Thẻ chờ xóa: đăng nhập lại chưa xóa được -> báo lỗi trong thẻ.
    backup.resolveResult = const Result.ok(PendingDeleteOutcome.failed);
    await tester.tap(find.text('Đăng nhập để xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa xóa được bản trên Google Drive. Kiểm tra mạng hoặc thử lại.'), findsOneWidget);

    final disconnect = find.widgetWithText(TextButton, 'Ngắt kết nối');
    await tester.scrollUntilVisible(disconnect, 200);
    await tester.pumpAndSettle();
    await tester.tap(disconnect);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa cả bản sao lưu trên Google Drive'));
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: disconnect));
    await tester.pumpAndSettle();
    expect(backup.calls.last, 'disconnectDrive:true');
    expect(find.text('Chưa xóa được bản trên Google Drive. App sẽ thử lại khi có mạng.'), findsWidgets);
  });

  testWidgets('Tạo tệp sao lưu: hủy chọn nơi lưu thì báo nhanh, lỗi ghi hiện hộp thoại', (tester) async {
    final backup = FakeBackupRepository()..createFileResult = const Result.ok(null);
    await pumpScreen(tester, CreateBackupScreen(viewModel: _vm(backup)));
    expect(find.text(backup.recoveryKey), findsOneWidget);

    await tester.tap(find.text('Tôi đã lưu mã này ở nơi an toàn.'));
    await tester.pump();
    final create = find.widgetWithText(TextButton, 'Tạo tệp');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(backup.calls.single, 'createFileBackup:${backup.recoveryKey}');
    expect(find.text('Chưa lưu được tệp sao lưu.'), findsOneWidget);

    backup.createFileResult = const Result.error(UnknownException('x', cause: 'Bad state: chưa mở'));
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Chưa tạo được tệp sao lưu. Thử lại, hoặc chọn chỗ lưu khác.'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Bad state'), findsNothing, reason: 'không hiện lỗi kỹ thuật');
  });

  testWidgets('Khôi phục từ tệp: sai mã báo lỗi; lỗi đọc tệp báo lỗi; đã có dữ liệu thì hiện lưu ý', (tester) async {
    final backup = FakeBackupRepository()
      ..pickResult = Result.ok(PickedBackupFile(name: 'a.wwbackup', bytes: Uint8List(4)))
      ..restoreResult = const Result.ok(RestoreResult.wrongSecretOrCorrupted);
    await pumpScreen(tester, RestoreBackupScreen(viewModel: _vm(backup), hasExistingData: false));
    expect(find.text('Khôi phục sẽ thay dữ liệu hiện tại trên máy này.'), findsNothing);

    await tester.tap(find.text('Chọn tệp sao lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Tệp: a.wwbackup'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' sai ');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Khôi phục'));
    await tester.pumpAndSettle();
    // Gửi đúng chữ đã gõ; repository tự thử lại bản cắt khoảng trắng.
    expect(backup.calls.last, 'restoreFromFile:4: sai ');
    expect(find.text('Mã khôi phục hoặc mật khẩu không đúng, hoặc tệp đã bị hỏng.'), findsOneWidget);

    backup.pickResult = const Result.error(StorageException('không đọc được'));
    await tester.tap(find.text('Chọn tệp sao lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa đọc được tệp sao lưu.'), findsOneWidget);
    // Chọn tệp khác mà đọc lỗi: bỏ tệp cũ, không khôi phục bằng a.wwbackup.
    expect(find.text('Tệp: a.wwbackup'), findsNothing);
    final callsBefore = backup.calls.length;
    await tester.tap(find.widgetWithText(TextButton, 'Khôi phục'));
    await tester.pumpAndSettle();
    expect(backup.calls.length, callsBefore, reason: 'không gọi khôi phục khi chưa có tệp đọc được');
    expect(find.text('Chưa đọc được tệp sao lưu.'), findsOneWidget);

    await pumpScreen(tester, RestoreBackupScreen(viewModel: _vm(FakeBackupRepository()), hasExistingData: true));
    expect(find.text('Khôi phục sẽ thay dữ liệu hiện tại trên máy này.'), findsOneWidget);
  });

  testWidgets('Đồng ý Drive: đăng nhập lỗi, lỗi mạng, hủy, lưu đồng ý lỗi', (tester) async {
    final backup = FakeBackupRepository()..signInResult = const Result.ok(DriveSignInResult.failed);
    await pumpScreen(tester, DriveConsentScreen(viewModel: _vm(backup)));
    await tester.tap(find.text('Tôi hiểu và đồng ý bật sao lưu qua Google Drive.'));
    await tester.pump();

    Future<void> tapContinue() async {
      await tester.tap(find.text('Tiếp tục với Google'));
      await tester.pumpAndSettle();
    }

    await tapContinue();
    expect(find.text('Không đăng nhập được Google Drive. Kiểm tra tài khoản Google hoặc thử lại.'), findsOneWidget);

    backup.signInResult = const Result.ok(DriveSignInResult.networkError);
    await tapContinue();
    expect(find.text('Chưa kết nối được Google Drive. Kiểm tra mạng và thử lại.'), findsOneWidget);

    backup
      ..signInResult = const Result.ok(DriveSignInResult.signedIn)
      ..grantConsentResult = const Result.error(StorageException('đầy'));
    await tapContinue();
    expect(find.text('Chưa lưu được đồng ý. Thử lại.'), findsOneWidget);
    expect(backup.calls.last, 'grantDriveConsent');
  });

  testWidgets('Khôi phục từ Drive: đã đăng nhập thì tải danh sách; trống thì báo', (tester) async {
    final backup = FakeBackupRepository()
      ..driveAccount = const GoogleAuthAccount(id: 'u1', email: 'a@example.com')
      ..listResult = Result.ok([CloudBackupInfo(id: 'b1', modifiedAt: DateTime(2026, 11, 29, 8, 5), sizeBytes: 2049)]);
    await pumpScreen(tester, RestoreDriveBackupScreen(viewModel: _vm(backup), hasExistingData: false));
    expect(backup.calls, ['listDriveBackups']);
    expect(find.text('29/11/2026 08:05 (3 KB)'), findsOneWidget);
    _expectTextButtonIcon('Đổi tài khoản', AppIcons.switchAccount);

    backup.listResult = const Result.ok([]);
    await tester.tap(find.text('Đổi tài khoản'));
    await tester.pumpAndSettle();
    expect(backup.calls.sublist(1), ['signInDrive:true', 'listDriveBackups']);
    expect(find.text('Chưa có bản sao lưu nào trên tài khoản Google này.'), findsOneWidget);
  });

  testWidgets('Khôi phục từ Drive: tải danh sách lần đầu hỏng thì có "Thử lại"', (tester) async {
    final backup = FakeBackupRepository()
      ..driveAccount = const GoogleAuthAccount(id: 'u1', email: 'a@example.com')
      ..listResult = const Result.error(UnknownException('x'));
    await pumpScreen(tester, RestoreDriveBackupScreen(viewModel: _vm(backup), hasExistingData: false));
    _expectTextButtonIcon('Thử lại', AppIcons.retry);
  });

  testWidgets('Khôi phục từ Drive: đổi tài khoản mà tải hỏng thì bỏ danh sách của tài khoản cũ, "Thử lại" tải lại', (
    tester,
  ) async {
    final backup = FakeBackupRepository()
      ..driveAccount = const GoogleAuthAccount(id: 'u1', email: 'a@example.com')
      ..listResult = Result.ok([CloudBackupInfo(id: 'b1', modifiedAt: DateTime(2026, 11, 29, 8, 5), sizeBytes: 2049)]);
    await pumpScreen(tester, RestoreDriveBackupScreen(viewModel: _vm(backup), hasExistingData: false));
    expect(find.text('29/11/2026 08:05 (3 KB)'), findsOneWidget);

    backup
      ..accountAfterSignIn = const GoogleAuthAccount(id: 'u2', email: 'b@example.com')
      ..listResult = const Result.error(UnknownException('x'));
    await tester.tap(find.text('Đổi tài khoản'));
    await tester.pumpAndSettle();
    expect(find.text('Tài khoản: b@example.com'), findsOneWidget);
    expect(find.text('29/11/2026 08:05 (3 KB)'), findsNothing);
    expect(find.byType(TextField), findsNothing, reason: 'ô mã khôi phục đi cùng danh sách');
    expect(find.text('Chưa kết nối được Google Drive. Kiểm tra mạng và thử lại.'), findsOneWidget);

    // Bấm "Khôi phục" lúc này không khôi phục bản của tài khoản cũ.
    await tester.tap(find.widgetWithText(TextButton, 'Khôi phục'));
    await tester.pumpAndSettle();
    expect(backup.calls.last, 'listDriveBackups');

    backup.listResult = Result.ok([CloudBackupInfo(id: 'b2', modifiedAt: DateTime(2026, 12, 1, 9), sizeBytes: 1024)]);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('01/12/2026 09:00 (1 KB)'), findsOneWidget);
  });
}
