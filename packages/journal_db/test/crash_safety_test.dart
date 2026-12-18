// An toàn tệp nhật ký và sao lưu khi bị ngắt giữa chừng: nâng lược đồ, khôi phục, nhập tệp, giao dịch. Bị ngắt giả lập
// ở từng bước bằng cách dựng đúng tệp còn lại sau bước đó. (Mục C của kiểm toán 02/12/2026,
// docs/specs/audit-fixes-2026-12.md; đổi tên từ `audit_fixes_c_test.dart` 15/12/2026.)
import 'dart:async';
import 'dart:io';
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

    group('tái kiểm 2462660: bị ngắt giữa lúc khôi phục, lần khởi động sau tự mở được dữ liệu', () {
      /// CSDL cũ (`hide = true`, khóa riêng) ở [dir] và bản khôi phục (`hide = false`) đã mã hóa bằng khóa mới, đặt ở
      /// `restore-ready`; kho khóa đã đổi sang khóa mới (nhánh khôi phục tạo khóa mới).
      Future<(DbOpener, DbFiles)> readyWithNewKey(Directory dir) async {
        final keys = FakeSecureKeyStore();
        await _dbWith(testOpener(dir, keys), hide: true);
        final otherDir = tempDir();
        final newKeys = FakeSecureKeyStore();
        await _dbWith(testOpener(otherDir, newKeys), hide: false);
        final files = DbFiles(dir);
        DbFiles(otherDir).db.copySync(files.restoreReady.path);
        files.restoreTmp.writeAsBytesSync([1, 2, 3]); // bản tạm chữ rõ còn sót: phải bị xóa
        keys.key = newKeys.key;
        return (testOpener(dir, keys), files);
      }

      test('đổi khóa, ngắt sau khi bản khôi phục đã mã hóa bằng khóa mới, trước khi thay: mở bản khôi phục', () async {
        final dir = tempDir();
        final (o, files) = await readyWithNewKey(dir);
        final r = await reopened(o);
        expect(await r.loadHideCalories(), isFalse, reason: 'bản khôi phục');
        expect([files.restoreReady, files.restoreTmp, files.previous].where((f) => f.existsSync()), isEmpty);
      });

      test('kiểm lại f2ccbf7: đổi khóa, ngắt khi bản mã hóa xong còn tên .restore-tmp: mở bản khôi phục', () async {
        final dir = tempDir();
        final (o, files) = await readyWithNewKey(dir);
        files.restoreReady.renameSync(files.restoreTmp.path);
        final r = await reopened(o);
        expect(await r.loadHideCalories(), isFalse, reason: 'bản khôi phục');
        expect([files.restoreReady, files.restoreTmp, files.previous].where((f) => f.existsSync()), isEmpty);
      });

      test('bản tạm còn nhật ký rollback (mã hóa dở) hoặc là chữ rõ: xóa ngay, mở CSDL cũ', () async {
        for (final journal in [true, false]) {
          final dir = tempDir();
          final keys = FakeSecureKeyStore();
          final o = testOpener(dir, keys);
          await _dbWith(o, hide: true);
          final files = DbFiles(dir);
          if (journal) {
            files.db.copySync(files.restoreTmp.path); // mã hóa cùng khóa nhưng lần mã hóa chưa xong
            files.restoreTmpJournal.writeAsBytesSync([0]);
          } else {
            files.restoreTmp.writeAsBytesSync('SQLite format 3\u0000'.codeUnits + List.filled(4096, 0));
          }
          final r = await reopened(o);
          expect(await r.loadHideCalories(), isTrue, reason: 'journal=$journal');
          await r.close();
          expect(files.backupRestoreTempFiles().where((f) => f.existsSync()), isEmpty, reason: 'journal=$journal');
        }
      });

      test('đổi khóa, ngắt giữa hai lần đổi tên (CSDL cũ đã thành .old): mở bản khôi phục', () async {
        final dir = tempDir();
        final (o, files) = await readyWithNewKey(dir);
        files.db.renameSync(files.previous.path);
        final r = await reopened(o);
        expect(await r.loadHideCalories(), isFalse);
        expect([files.restoreReady, files.previous].where((f) => f.existsSync()), isEmpty);
      });

      test(
        'giữ khóa, bản mới đã vào tên chính, cần nâng lược đồ và nâng lỗi: mở lại CSDL cũ, hai lần đều được',
        () async {
          final dir = tempDir();
          final keys = FakeSecureKeyStore();
          final files = DbFiles(dir);
          // Bản sao lưu ở lược đồ hiện tại, cùng khóa (`hide = false`).
          await _dbWith(testOpener(dir, keys), hide: false);
          final backupCopy = File('${dir.path}/backup-copy.db');
          files.db.copySync(backupCopy.path);
          // CSDL trên máy đã nâng lên lược đồ mới, `hide = true`.
          final upgraded = await reopened(
            testOpener(
              dir,
              keys,
              schemaVersion: currentSchemaVersion + 1,
              migrations: {currentSchemaVersion: (db) => db.execute('CREATE TABLE extra (x)')},
            ),
          );
          await upgraded.saveHideCalories(true);
          await upgraded.close();
          // Trạng thái khi bị ngắt: CSDL cũ là `.old`, bản khôi phục ở tên chính và bản sao trước khi nâng lỗi.
          files.db.renameSync(files.previous.path);
          backupCopy.copySync(files.db.path);
          backupCopy.renameSync(files.preMigrationCopy(currentSchemaVersion).path);

          final o = testOpener(
            dir,
            keys,
            schemaVersion: currentSchemaVersion + 1,
            migrations: {currentSchemaVersion: (db) => db.execute('KHÔNG PHẢI SQL')},
          );
          for (var i = 0; i < 2; i++) {
            final r = await reopened(o);
            expect(await r.loadHideCalories(), isTrue, reason: 'CSDL cũ, lần mở ${i + 1}');
            await r.close();
          }
          expect(files.previous.existsSync(), isFalse);
          expect([...files.preMigrationCopies(), ...files.preMigrationTempCopies()], isEmpty);
        },
      );
    });

    group('tái kiểm 03/12/2026: nhánh tạo khóa mới bị ngắt sau khi đổi khóa, trước khi mã hóa bản tạm', () {
      /// CSDL cũ (`hide = true`) ở [dir]; bản khôi phục (`hide = false`) là SQLite chữ rõ đã kiểm ở `restore-tmp`, còn dấu
      /// đổi khóa. [keyState]: `new` khóa mới đã tạo, `absent` khóa cũ đã xóa mà chưa tạo khóa mới, `lost` chưa kịp xóa
      /// khóa cũ hỏng, `old` chưa kịp xóa khóa cũ đọc được.
      Future<(DbOpener, DbFiles, FakeSecureKeyStore)> interrupted(String keyState) async {
        final dir = tempDir();
        final keys = FakeSecureKeyStore();
        await _dbWith(testOpener(dir, keys), hide: true);
        final files = DbFiles(dir);
        final dec = await BackupCodec.decryptSnapshot(
          backupBytes: await _backupWith(hide: false, secret: _secret),
          secret: _secret,
        );
        files.restoreTmp.writeAsBytesSync(dec.plainSqliteBytes);
        files.restoreKeySwapMarker.writeAsBytesSync(const []);
        switch (keyState) {
          case 'new':
            keys.key = generateDbKey();
          case 'absent':
            keys.key = null;
          case 'lost':
            keys.lost = true;
        }
        return (testOpener(dir, keys), files, keys);
      }

      List<File> leftovers(DbFiles files) => [
        ...files.backupRestoreTempFiles(),
        files.restoreReady,
        files.restoreKeySwapMarker,
        files.previous,
      ].where((f) => f.existsSync()).toList();

      for (final state in ['new', 'absent', 'lost', 'old']) {
        test('khóa $state: lần mở sau mã hóa nốt, mở bản khôi phục; mở lần nữa vẫn được', () async {
          final (o, files, _) = await interrupted(state);
          final r = await reopened(o);
          expect(await r.loadHideCalories(), isFalse, reason: 'bản khôi phục');
          await r.close();
          expect(leftovers(files), isEmpty);
          expect(looksLikePlainSqlite(files.db), isFalse);
          final again = await reopened(o);
          expect(await again.loadHideCalories(), isFalse);
        });
      }

      test('máy đang khóa: giữ bản tạm và dấu; mở khóa máy thì mở bản khôi phục', () async {
        final (o, files, keys) = await interrupted('new');
        keys
          ..unavailableReads = -1
          ..unlocked = false;
        expect(await o.open(), isA<WaitingForUnlock>());
        expect(files.restoreTmp.existsSync(), isTrue);
        expect(files.restoreKeySwapMarker.existsSync(), isTrue);
        keys
          ..unavailableReads = 0
          ..unlocked = true;
        final r = await reopened(o);
        expect(await r.loadHideCalories(), isFalse);
        expect(leftovers(files), isEmpty);
      });

      test(
        'bị ngắt giữa lúc mã hóa tại chỗ (đầu tệp đã mã hóa): làm lại từ bản sao chữ rõ, mở bản khôi phục',
        () async {
          final (o, files, _) = await interrupted('new');
          files.restoreTmp.copySync(files.restorePlainCopy.path);
          // Đầu tệp không còn là SQLite chữ rõ, như khi trang đầu đã được mã hóa.
          final bytes = files.restoreTmp.readAsBytesSync();
          bytes.setRange(0, 16, List.filled(16, 0x5a));
          files.restoreTmp.writeAsBytesSync(bytes);
          files.restoreTmpJournal.writeAsBytesSync(List.filled(512, 1));
          final r = await reopened(o);
          expect(await r.loadHideCalories(), isFalse, reason: 'bản khôi phục');
          await r.close();
          expect(leftovers(files), isEmpty, reason: 'không còn bản sao chữ rõ');
        },
      );

      test('bản tạm hỏng: bỏ bản tạm và dấu như trước, không còn tệp chữ rõ', () async {
        final (o, files, _) = await interrupted('new');
        files.restoreTmp.writeAsBytesSync('SQLite format 3\u0000'.codeUnits + List.filled(4096, 7));
        expect(await o.open(), isA<CannotOpen>());
        expect(files.backupRestoreTempFiles().where((f) => f.existsSync()), isEmpty);
        expect(files.restoreKeySwapMarker.existsSync(), isFalse);
      });

      test('nhánh tạo khóa mới chạy hết: không còn dấu đổi khóa', () async {
        final backup = await _backupWith(hide: false, secret: _secret);
        final dir = tempDir();
        final o = testOpener(dir, FakeSecureKeyStore());
        final out = await o.restoreFromBackup(backupBytes: backup, secret: _secret);
        expect(out, isA<RestoreSucceeded>());
        addTearDown(((out as RestoreSucceeded).openOutcome as Opened).repository.close);
        expect(DbFiles(dir).restoreKeySwapMarker.existsSync(), isFalse);
        expect(DbFiles(dir).restorePlainCopy.existsSync(), isFalse, reason: 'bản sao chữ rõ dọn sau khi xong');
      });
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
