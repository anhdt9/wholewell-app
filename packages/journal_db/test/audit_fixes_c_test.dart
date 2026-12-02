// Sửa lỗi kiểm toán 02/12/2026, phần C (docs/specs/audit-fixes-2026-12.md): an toàn tệp nhật ký và sao lưu. Bị ngắt
// giả lập ở từng bước bằng cách dựng đúng tệp còn lại sau bước đó.
import 'dart:async';
import 'dart:typed_data';

import 'package:journal_db/journal_db.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Từ lần đọc thứ [failFromRead], [unavailable] lần đọc liền trả `KeyUnavailable` (giả lập kho khóa tạm lỗi).
class _FlakyKeyStore extends FakeSecureKeyStore {
  int? failFromRead;
  int unavailable = 3;

  @override
  Future<KeyReadResult> readDbKey() {
    if (failFromRead != null && reads + 1 == failFromRead) unavailableReads = unavailable;
    return super.readDbKey();
  }
}

/// CSDL có `hideCalories = [hide]`, đã đóng.
Future<void> _dbWith(DbOpener o, {required bool hide}) async {
  final repo = await createdRepo(o);
  await repo.saveHideCalories(hide);
  await repo.close();
}

/// Bản sao lưu của một CSDL có `hideCalories = [hide]` (thư mục riêng, tham số Argon2 nhẹ).
Future<Uint8List> _backupWith({required bool hide, required String secret}) async {
  final o = testOpener(tempDir(), FakeSecureKeyStore());
  final repo = await createdRepo(o);
  await repo.saveHideCalories(hide);
  return o.exportBackup(openRepository: repo, secret: secret, memoryKiB: 256, iterations: 1);
}

const _secret = 'mat-khau-thu-1234';

void main() {
  group('C1 sao trước khi nâng lược đồ', () {
    test('bị ngắt khi đang sao (bản sao dở .tmp còn lại): mở lại đọc đủ nhật ký, xóa bản dở', () async {
      final dir = tempDir();
      final keys = FakeSecureKeyStore();
      final o = testOpener(dir, keys);
      await _dbWith(o, hide: true);
      final files = DbFiles(dir);
      final bytes = files.db.readAsBytesSync();
      files.preMigrationCopyTmp(currentSchemaVersion).writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 3));

      final r = await reopened(o);
      expect(await r.loadHideCalories(), isTrue);
      expect(files.preMigrationTempCopies(), isEmpty);
      expect(files.preMigrationCopies(), isEmpty);
    });

    test('di chuyển thành công: không còn bản sao hay bản tạm', () async {
      final dir = tempDir();
      final keys = FakeSecureKeyStore();
      await _dbWith(testOpener(dir, keys), hide: true);
      final next = testOpener(
        dir,
        keys,
        schemaVersion: currentSchemaVersion + 1,
        migrations: {currentSchemaVersion: (db) => db.execute('CREATE TABLE extra (x)')},
      );
      final r = await reopened(next);
      expect(await r.loadHideCalories(), isTrue);
      final files = DbFiles(dir);
      expect([...files.preMigrationCopies(), ...files.preMigrationTempCopies()], isEmpty);
    });
  });

  group('C2 khôi phục không có khoảng trống', () {
    test('ngắt sau khi đổi tên CSDL cũ, trước khi bản mới vào: lần mở sau trả CSDL cũ về', () async {
      final dir = tempDir();
      final keys = FakeSecureKeyStore();
      final o = testOpener(dir, keys);
      await _dbWith(o, hide: true);
      final files = DbFiles(dir);
      files.db.renameSync(files.previous.path);
      files.restoreTmp.writeAsBytesSync([1, 2, 3]);

      final r = await reopened(o);
      expect(await r.loadHideCalories(), isTrue);
      expect(files.previous.existsSync(), isFalse);
      expect(files.restoreTmp.existsSync(), isFalse);
    });

    test('ngắt sau khi bản mới đã vào, trước khi dọn: mở bản mới, rồi mới xóa CSDL cũ', () async {
      final dir = tempDir();
      final keys = FakeSecureKeyStore();
      final o = testOpener(dir, keys);
      await _dbWith(o, hide: false);
      final files = DbFiles(dir);
      files.db.copySync(files.previous.path);

      final r = await reopened(o);
      expect(await r.loadHideCalories(), isFalse);
      expect(files.previous.existsSync(), isFalse);
    });

    test('mở bản mới lỗi sau khi thay: báo thất bại, CSDL cũ được trả về và mở lại', () async {
      final backup = await _backupWith(hide: false, secret: _secret);
      final dir = tempDir();
      final keys = _FlakyKeyStore();
      final o = testOpener(dir, keys);
      final cur = await createdRepo(o);
      await cur.saveHideCalories(true);

      // Lần đọc khóa của bước khôi phục được; ba lần đọc của bước mở bản mới lỗi; lần mở lại CSDL cũ đọc được.
      keys
        ..reads = 0
        ..failFromRead = 2;
      final out = await o.restoreFromBackup(backupBytes: backup, secret: _secret, openRepository: cur);
      expect(out, isA<RestoreFailed>());
      final failed = out as RestoreFailed;
      expect(failed.reason, isA<KeyStuck>());
      final again = failed.reopened!.repository;
      addTearDown(again.close);
      expect(await again.loadHideCalories(), isTrue, reason: 'dữ liệu cũ còn nguyên');
      expect(DbFiles(dir).previous.existsSync(), isFalse);
    });

    test('bản sao lưu cũ cần nâng lược đồ nhưng nâng lỗi: báo thất bại, CSDL cũ được trả về và mở lại', () async {
      final backup = await _backupWith(hide: false, secret: _secret);
      final dir = tempDir();
      final keys = FakeSecureKeyStore();
      // CSDL trên máy đã ở lược đồ mới (nâng thành công); bản sao lưu ở lược đồ cũ, lần nâng của nó lỗi.
      await _dbWith(testOpener(dir, keys), hide: true);
      final upgraded = await reopened(
        testOpener(
          dir,
          keys,
          schemaVersion: currentSchemaVersion + 1,
          migrations: {currentSchemaVersion: (db) => db.execute('CREATE TABLE extra (x)')},
        ),
      );
      await upgraded.close();
      final o = testOpener(
        dir,
        keys,
        schemaVersion: currentSchemaVersion + 1,
        migrations: {currentSchemaVersion: (db) => db.execute('KHÔNG PHẢI SQL')},
      );
      final cur = await reopened(o);

      final out = await o.restoreFromBackup(backupBytes: backup, secret: _secret, openRepository: cur);
      expect(out, isA<RestoreFailed>());
      final again = (out as RestoreFailed).reopened!.repository;
      addTearDown(again.close);
      expect(await again.loadHideCalories(), isTrue, reason: 'dữ liệu cũ còn nguyên');
      final files = DbFiles(dir);
      expect(files.previous.existsSync(), isFalse);
      expect(files.backupRestoreTempFiles().where((f) => f.existsSync()), isEmpty);
    });

    test('khôi phục thành công: dùng bản mới, không còn CSDL cũ hay tệp tạm', () async {
      final backup = await _backupWith(hide: false, secret: _secret);
      final dir = tempDir();
      final o = testOpener(dir, FakeSecureKeyStore());
      final cur = await createdRepo(o);
      await cur.saveHideCalories(true);
      final out = await o.restoreFromBackup(backupBytes: backup, secret: _secret, openRepository: cur);
      expect(out, isA<RestoreSucceeded>());
      final repo = ((out as RestoreSucceeded).openOutcome as Opened).repository;
      addTearDown(repo.close);
      expect(await repo.loadHideCalories(), isFalse);
      final files = DbFiles(dir);
      expect(files.previous.existsSync(), isFalse);
      expect(files.backupRestoreTempFiles().where((f) => f.existsSync()), isEmpty);
    });
  });

  test('C3 bản giải mã không phải SQLite: báo hỏng và không còn tệp SQLite rõ ngay sau khi hàm trả về', () async {
    final junk = await BackupCodec.encryptSnapshot(
      plainSqliteBytes: Uint8List.fromList(List<int>.generate(4096, (i) => i % 251)),
      schemaVersion: currentSchemaVersion,
      secret: _secret,
      memoryKiB: 256,
      iterations: 1,
    );
    final dir = tempDir();
    final o = testOpener(dir, FakeSecureKeyStore());
    final out = await o.restoreFromBackup(backupBytes: junk, secret: _secret);
    expect(out, isA<RestoreCorrupted>());
    expect(DbFiles(dir).backupRestoreTempFiles().where((f) => f.existsSync()), isEmpty);
  });

  group('C4 giới hạn tài nguyên khi nhập tệp', () {
    Future<Uint8List> small() => BackupCodec.encryptSnapshot(
      plainSqliteBytes: Uint8List(2048),
      schemaVersion: currentSchemaVersion,
      secret: _secret,
      memoryKiB: 256,
      iterations: 1,
    );

    for (final (name, offset, bytes) in [
      ('memoryKiB quá 256 MiB', 12, 4),
      ('iterations quá 10', 16, 4),
      ('parallelism quá 4', 20, 2),
    ]) {
      test('$name: tệp hỏng trước khi dẫn xuất khóa', () async {
        final b = await small();
        final bd = ByteData.sublistView(b);
        if (bytes == 4) {
          bd.setUint32(offset, offset == 12 ? BackupCodec.maxMemoryKiB + 1 : BackupCodec.maxIterations + 1);
        } else {
          bd.setUint16(offset, BackupCodec.maxParallelism + 1);
        }
        await expectLater(
          BackupCodec.decryptSnapshot(backupBytes: b, secret: _secret),
          throwsA(isA<BackupCorruptedException>().having((e) => e.reason, 'reason', 'bad_params')),
        );
      });
    }

    test('giải nén quá giới hạn: tệp hỏng', () async {
      final b = await small();
      await expectLater(
        BackupCodec.decryptSnapshot(backupBytes: b, secret: _secret, maxPlainBytes: 1024),
        throwsA(isA<BackupCorruptedException>().having((e) => e.reason, 'reason', 'too_large')),
      );
      final ok = await BackupCodec.decryptSnapshot(backupBytes: b, secret: _secret, maxPlainBytes: 2048);
      expect(ok.plainSqliteBytes, hasLength(2048));
    });
  });

  group('C5 một thao tác là một giao dịch', () {
    test(
      'lỗi ở bước sau (thêm hộp): không còn sản phẩm dở, không phát thay đổi; thử lại không tạo bản trùng',
      () async {
        final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
        final changes = <JournalChange>[];
        final sub = repo.changes.listen(changes.add);
        addTearDown(sub.cancel);

        await expectLater(
          repo.transaction(() async {
            final id = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
            await repo.addBox(id, -1); // vi phạm CHECK (remaining >= 0)
          }),
          throwsA(isA<JournalStorageException>()),
        );
        await pumpEventQueue();
        expect(await repo.listProducts(), isEmpty);
        expect(changes, isEmpty);

        await repo.transaction(() async {
          final id = await repo.addProduct('Kẽm', CountUnit.tablet, 1);
          await repo.addBox(id, 30);
        });
        await pumpEventQueue();
        expect((await repo.listProducts()).map((p) => p.product.name), ['Kẽm']);
        expect(changes, hasLength(1), reason: 'phát một lần khi cả giao dịch xong');
      },
    );

    test(
      'lần ghi ngoài giao dịch chờ giao dịch xong, không khóa lẫn nhau; gọi lồng chạy trong giao dịch ngoài',
      () async {
        final repo = await createdRepo(testOpener(tempDir(), FakeSecureKeyStore()));
        final gate = Completer<void>();
        final tx = repo.transaction(() async {
          await repo.transaction(() => repo.addProduct('A', CountUnit.tablet, 1));
          await gate.future;
          await repo.addProduct('B', CountUnit.tablet, 1);
        });
        final outside = repo.saveHideCalories(true);
        await pumpEventQueue();
        gate.complete();
        await tx;
        await outside;
        expect((await repo.listProducts()).map((p) => p.product.name).toSet(), {'A', 'B'});
        expect(await repo.loadHideCalories(), isTrue);
      },
    );
  });
}
