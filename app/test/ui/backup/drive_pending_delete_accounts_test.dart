// Drive: cờ chờ xóa bản sao lưu khi đổi tài khoản Google.
// (Đổi tên từ `audit_fixes_d_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
// Sửa lỗi kiểm toán 02/12/2026, phần D (docs/specs/audit-fixes-2026-12.md): xóa bản trên Drive đúng tài khoản. Hai
// tài khoản giả độc lập, mỗi tài khoản một kho bản sao lưu.
import 'dart:io';
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/services/drive_service.dart';
import 'package:wholewell/domain/models/pending_delete_outcome.dart';
import 'package:wholewell/ui/common/pending_drive_delete_card.dart';

import '../../helpers/pump_app.dart';

const _a = GoogleAuthAccount(id: 'id-a', email: 'a@example.com');
const _b = GoogleAuthAccount(id: 'id-b', email: 'b@example.com');

/// Bản sao lưu của tài khoản đang đăng nhập.
class _PerAccountBackups implements DriveBackupFiles {
  _PerAccountBackups(this.auth);

  final FakeGoogleAuth auth;
  final byId = {_a.id: FakeDriveBackupFiles(), _b.id: FakeDriveBackupFiles()};

  Future<FakeDriveBackupFiles> get _current async => byId[(await auth.currentUser())!.id]!;

  @override
  Future<List<CloudBackupInfo>> listBackups() async => (await _current).listBackups();

  @override
  Future<CloudBackupInfo> upload(Uint8List bytes) async => (await _current).upload(bytes);

  @override
  Future<Uint8List> download(String id) async => (await _current).download(id);

  @override
  Future<void> deleteAll() async => (await _current).deleteAll();
}

void main() {
  late FakeGoogleAuth auth;
  late _PerAccountBackups backups;
  late InMemoryDrivePendingDeleteStore pending;
  late DriveService drive;

  setUp(() async {
    auth = FakeGoogleAuth(initialUser: _a);
    backups = _PerAccountBackups(auth);
    pending = InMemoryDrivePendingDeleteStore();
    drive = DriveService(auth: auth, backups: backups, pending: pending);
    addTearDown(drive.dispose);
    await backups.byId[_a.id]!.upload(Uint8List.fromList([1]));
    await backups.byId[_b.id]!.upload(Uint8List.fromList([2]));
  });

  Future<void> aLosesNetworkWhileDeleting() async {
    backups.byId[_a.id]!.errorOnDelete = const SocketException('offline');
    expect(await drive.deleteAllRemote(), isFalse);
    expect(await pending.pendingAccountId(), _a.id);
    backups.byId[_a.id]!.errorOnDelete = null;
  }

  test('A mất mạng khi xóa, B đăng nhập để thử lại: bản của B còn nguyên, cờ của A vẫn chờ', () async {
    await aLosesNetworkWhileDeleting();
    auth.nextSignInAccount = _b;
    final out = await drive.resolvePendingDelete(interactiveSignIn: true);
    expect(out.status, PendingDeleteStatus.wrongAccount);
    expect(await backups.byId[_b.id]!.listBackups(), hasLength(1));
    expect(await backups.byId[_a.id]!.listBackups(), hasLength(1));
    expect((await pending.hasPendingDelete(), await pending.pendingAccountId()), (true, _a.id));
    expect(await auth.currentUser(), isNull, reason: 'đăng xuất tài khoản vừa đăng nhập nhầm');

    // Đăng nhập lại đúng A thì xóa bản của A, bỏ cờ.
    auth.nextSignInAccount = _a;
    expect((await drive.resolvePendingDelete(interactiveSignIn: true)).isDeleted, isTrue);
    expect(await backups.byId[_a.id]!.listBackups(), isEmpty);
    expect(await backups.byId[_b.id]!.listBackups(), hasLength(1));
    expect(await pending.hasPendingDelete(), isFalse);
  });

  test('thử lại im lặng khi phiên đang là B: không xóa gì, cờ của A còn', () async {
    await aLosesNetworkWhileDeleting();
    await auth.signOut();
    auth.nextSignInAccount = _b;
    await auth.signIn(); // phiên im lặng của máy giờ là B
    await drive.checkState();
    expect(backups.byId[_b.id]!.deleteAllCalls, 0);
    expect(await backups.byId[_b.id]!.listBackups(), hasLength(1));
    expect((drive.pendingDelete, drive.needsReauth), (true, true));
    expect(await pending.pendingAccountId(), _a.id);
    expect(await auth.currentUser(), isNull, reason: 'phiên B bị đăng xuất, không lệnh Drive nào chạy trên B');
    expect(drive.account, isNull);
    expect(drive.wrongAccount, isTrue, reason: 'thẻ báo sai tài khoản cả ở nhánh im lặng');

    // Đăng nhập lại đúng A: xóa, bỏ cờ sai tài khoản.
    auth.nextSignInAccount = _a;
    expect((await drive.resolvePendingDelete(interactiveSignIn: true)).isDeleted, isTrue);
    expect(drive.wrongAccount, isFalse);
  });

  // Rà soát logic các luồng 17/12/2026, mục 1.
  group('tạo bản sao lưu mới khi còn cờ chờ xóa', () {
    final fresh = Uint8List.fromList([9, 9]);

    test('cùng tài khoản: xóa bản cũ, bỏ cờ rồi mới tải lên; quay lại app thì bản mới còn nguyên', () async {
      await aLosesNetworkWhileDeleting();
      await drive.signIn();
      final info = await drive.upload(fresh);
      expect((await drive.list()).map((b) => b.id), [info.id], reason: 'bản cũ đã yêu cầu xóa thì xóa');
      expect((drive.pendingDelete, await pending.hasPendingDelete()), (false, false));

      await drive.checkState(fromResume: true);
      await drive.checkState();
      expect((await drive.list()).map((b) => b.id), [info.id]);
      expect(await drive.download(info.id), fresh);
      expect(await auth.currentUser(), isNotNull, reason: 'vẫn giữ phiên để sao lưu tiếp');
    });

    test('chưa xóa được bản cũ: báo lỗi, không tải lên, cờ còn', () async {
      await aLosesNetworkWhileDeleting();
      backups.byId[_a.id]!.errorOnDelete = const SocketException('offline');
      await expectLater(drive.upload(fresh), throwsA(isA<SocketException>()));
      expect(await backups.byId[_a.id]!.listBackups(), hasLength(1));
      expect(await pending.hasPendingDelete(), isTrue);
    });

    test('tài khoản khác: tải lên bình thường, không xóa gì, cờ của A còn', () async {
      await aLosesNetworkWhileDeleting();
      auth.nextSignInAccount = _b;
      await drive.switchAccount();
      await drive.upload(fresh);
      expect(await backups.byId[_b.id]!.listBackups(), hasLength(2));
      expect(await backups.byId[_a.id]!.listBackups(), hasLength(1));
      expect(await pending.pendingAccountId(), _a.id);

      await drive.checkState(fromResume: true);
      expect(await backups.byId[_b.id]!.listBackups(), hasLength(2));
    });

    test('người dùng đã bỏ cờ: giữ bản cũ và bản mới', () async {
      await aLosesNetworkWhileDeleting();
      await drive.resolvePendingDelete(interactiveSignIn: false);
      await drive.upload(fresh);
      await drive.checkState(fromResume: true);
      expect(await drive.list(), hasLength(2));
    });

    test('quay lại app đúng lúc đang tải lên: xóa cũ không xen vào, bản mới còn', () async {
      await aLosesNetworkWhileDeleting();
      await Future.wait([drive.upload(fresh), drive.checkState(fromResume: true)]);
      expect(await drive.list(), hasLength(1));
      expect(await drive.download((await drive.list()).single.id), fresh);
    });
  });

  testWidgets('thẻ chờ xóa: sau lần thử im lặng gặp tài khoản khác thì báo ngay, nút Đăng nhập lại', (tester) async {
    await pumpApp(
      tester,
      testApp(),
      Scaffold(
        body: SingleChildScrollView(
          child: PendingDriveDeleteCard(
            needsReauth: true,
            wrongAccount: true,
            onRetry: () async => PendingDeleteOutcome.wrongAccount,
            onConfirm: (_) async => PendingDeleteOutcome.cancelled,
            onDismiss: () async {},
          ),
        ),
      ),
    );
    expect(find.text('Đây không phải tài khoản đã yêu cầu xóa. Chưa xóa gì trên tài khoản này.'), findsOneWidget);
    expect(find.text('Đăng nhập lại'), findsOneWidget);
  });

  test('cờ cũ: phiên đổi sang tài khoản khác trong lúc hộp xác nhận mở thì không xóa', () async {
    await pending.markPendingDelete();
    auth.nextSignInAccount = _b;
    final ask = await drive.resolvePendingDelete(interactiveSignIn: true);
    expect((ask.status, ask.email), (PendingDeleteStatus.needsConfirm, _b.email));
    // Phiên đổi sang A (vd. đăng nhập lại ở chỗ khác) trước khi người dùng bấm xác nhận cho B.
    await auth.signOut();
    auth.nextSignInAccount = _a;
    await auth.signIn();

    final out = await drive.confirmPendingDelete(confirm: true);
    expect(out.status, PendingDeleteStatus.wrongAccount);
    expect(backups.byId[_a.id]!.deleteAllCalls, 0);
    expect(backups.byId[_b.id]!.deleteAllCalls, 0);
    expect(await pending.hasPendingDelete(), isTrue);
    expect(await auth.currentUser(), isNull);
  });

  test('cờ cũ không ghi tài khoản: đăng nhập hỏi xác nhận kèm email; hủy thì không xóa, xác nhận thì xóa', () async {
    await pending.markPendingDelete();
    auth.nextSignInAccount = _b;
    final ask = await drive.resolvePendingDelete(interactiveSignIn: true);
    expect((ask.status, ask.email), (PendingDeleteStatus.needsConfirm, _b.email));
    expect((await drive.confirmPendingDelete(confirm: false)).status, PendingDeleteStatus.cancelled);
    expect(await backups.byId[_b.id]!.listBackups(), hasLength(1));
    expect(await pending.hasPendingDelete(), isTrue);

    // Thử lại im lặng với cờ cũ: không xóa.
    auth.nextSignInAccount = _b;
    await auth.signIn();
    await drive.checkState();
    expect(backups.byId[_b.id]!.deleteAllCalls, 0);

    auth.nextSignInAccount = _b;
    expect((await drive.resolvePendingDelete(interactiveSignIn: true)).status, PendingDeleteStatus.needsConfirm);
    expect((await drive.confirmPendingDelete(confirm: true)).isDeleted, isTrue);
    expect(await backups.byId[_b.id]!.listBackups(), isEmpty);
    expect(await pending.hasPendingDelete(), isFalse);
  });

  test('cờ trên tệp ghi mã tài khoản (không email); cờ cũ vẫn đọc được', () async {
    final dir = Directory.systemTemp.createTempSync('ww_pending_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/drive_pending.json');
    final store = FileDrivePendingDeleteStore(file);
    await store.markPendingDelete(accountId: _a.id);
    expect(file.readAsStringSync(), isNot(contains('@')));
    expect(await store.pendingAccountId(), _a.id);
    await store.markPendingDelete(); // lần lỗi sau không biết tài khoản: giữ mã cũ
    expect(await store.pendingAccountId(), _a.id);
    file.writeAsStringSync('{"pendingDelete":true}');
    expect((await store.hasPendingDelete(), await store.pendingAccountId()), (true, null));
  });

  testWidgets('thẻ chờ xóa: cần xác nhận thì hiện hộp kèm email; nhầm tài khoản thì báo và đổi nút', (tester) async {
    final calls = <String>[];
    var next = const PendingDeleteOutcome(PendingDeleteStatus.needsConfirm, email: 'b@example.com');
    await pumpApp(
      tester,
      testApp(),
      Scaffold(
        body: SingleChildScrollView(
          child: PendingDriveDeleteCard(
            needsReauth: true,
            onRetry: () async {
              calls.add('retry');
              return next;
            },
            onConfirm: (c) async {
              calls.add('confirm:$c');
              return c ? PendingDeleteOutcome.deleted : PendingDeleteOutcome.cancelled;
            },
            onDismiss: () async {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Đăng nhập để xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa bản sao lưu trên Google Drive?'), findsOneWidget);
    expect(find.textContaining('Tài khoản: b@example.com.'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(calls, ['retry', 'confirm:false']);

    next = PendingDeleteOutcome.wrongAccount;
    await tester.tap(find.text('Đăng nhập để xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Đây không phải tài khoản đã yêu cầu xóa. Chưa xóa gì trên tài khoản này.'), findsOneWidget);
    expect(find.text('Đăng nhập lại'), findsOneWidget);
  });

  test('Result của repository giữ kết quả (không còn bool)', () {
    const r = Result<PendingDeleteOutcome>.ok(PendingDeleteOutcome.wrongAccount);
    expect(r, isA<Ok<PendingDeleteOutcome>>());
  });
}
