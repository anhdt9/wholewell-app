// JournalDbService (ADR 0015, refactor-plan 3.4, PR 5a-2): một stream `changes` cố định qua mọi kết nối.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/session_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';

DbOpener _opener([FakeSecureKeyStore? keys]) {
  final dir = Directory.systemTemp.createTempSync('wholewell_jdb_');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return DbOpener(
    files: DbFiles(dir),
    keys: keys ?? FakeSecureKeyStore(),
    executorFactory: sameIsolateExecutor,
    retryDelay: Duration.zero,
  );
}

/// Từ lần đọc thứ [failFromRead], ba lần đọc liền trả `KeyUnavailable`.
class _FlakyKeyStore extends FakeSecureKeyStore {
  int? failFromRead;

  @override
  Future<KeyReadResult> readDbKey() {
    if (failFromRead != null && reads + 1 == failFromRead) unavailableReads = 3;
    return super.readDbKey();
  }
}

/// Nguồn sự kiện tối thiểu cho hub: hàm ghi tăng `lastChangeSeq` ngay khi trả về, sự kiện tới sau (như hợp đồng của
/// `JournalRepository`, mà drift không bảo đảm thứ tự đồng bộ để kiểm). Hub chỉ dùng `changes` và `lastChangeSeq`.
class _ChangeSource implements JournalRepository {
  final _controller = StreamController<JournalChange>.broadcast();
  int _seq = 0;

  Future<void> write(String table) async {
    _seq++;
    _controller.add(JournalChange(_seq, {table}));
  }

  @override
  Stream<JournalChange> get changes => _controller.stream;

  @override
  int get lastChangeSeq => _seq;

  @override
  Object? noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

List<JournalChange> _collect(Stream<JournalChange> s) {
  final out = <JournalChange>[];
  final sub = s.listen(out.add);
  addTearDown(sub.cancel);
  return out;
}

void main() {
  // Nhóm này kiểm thứ tự seq của hub với nguồn sự kiện tối thiểu (phát ngay khi hàm ghi trả về). CSDL drift phát sự
  // kiện muộn hơn, sự kiện của kết nối cũ bị bỏ đúng như thiết kế; nhóm DriftJournalDbService bên dưới kiểm với drift.
  group('JournalChangeHub', () {
    test('seq tăng liên tục qua các thế hệ; gắn kết nối thì phát "mọi bảng" mang số base', () async {
      final hub = JournalChangeHub();
      addTearDown(hub.dispose);
      final events = _collect(hub.changes);
      final a = _ChangeSource();
      hub.attach(a);
      expect(hub.lastChangeSeq, 1);
      await a.write(JournalTables.waterEntries);
      expect(hub.lastChangeSeq, 2, reason: 'đọc đồng bộ: đã tăng khi hàm ghi trả về');

      final b = _ChangeSource();
      hub.attach(b);
      expect(hub.lastChangeSeq, 3);
      await b.write(JournalTables.workoutEntries);
      expect(hub.lastChangeSeq, 4);
      await pumpEventQueue();

      expect([for (final e in events) e.seq], [1, 2, 3, 4]);
      expect(events[0].tables, JournalTables.all);
      expect(events[1].tables, {JournalTables.waterEntries});
      expect(events[2].tables, JournalTables.all);
      expect(events[3].tables, {JournalTables.workoutEntries});
    });

    test('bỏ sự kiện của thế hệ cũ, kể cả sự kiện tới muộn sau khi đã thay kết nối', () async {
      final hub = JournalChangeHub();
      addTearDown(hub.dispose);
      final events = _collect(hub.changes);
      final a = _ChangeSource();
      hub.attach(a);
      await pumpEventQueue();
      // Ghi vào kết nối cũ (seq 2) rồi thay ngay, trước khi sự kiện kịp tới: sự kiện đó bị bỏ, "mọi bảng" của
      // thế hệ mới mang số 3 và bao trùm nó.
      final write = a.write(JournalTables.waterEntries);
      hub.attach(_ChangeSource());
      await write;
      await a.write(JournalTables.waterEntries);
      await pumpEventQueue();
      expect([for (final e in events) (e.seq, e.tables == JournalTables.all)], [(1, true), (3, true)]);
      expect(hub.lastChangeSeq, 3, reason: 'ghi vào kết nối cũ sau khi thay không đổi lastChangeSeq');
    });

    test('kết nối null (xóa toàn bộ): phát "mọi bảng", không còn kết nối', () async {
      final hub = JournalChangeHub();
      addTearDown(hub.dispose);
      final events = _collect(hub.changes);
      hub.attach(_ChangeSource());
      hub.attach(null);
      expect(hub.current, isNull);
      expect(hub.lastChangeSeq, 2);
      await pumpEventQueue();
      expect(events.last.seq, 2);
      expect(events.last.tables, JournalTables.all);
    });

    test('refresh (đổi múi giờ): phát "mọi bảng" cho chính kết nối đó, vẫn nhận lần ghi sau', () async {
      final hub = JournalChangeHub();
      addTearDown(hub.dispose);
      final events = _collect(hub.changes);
      final a = _ChangeSource();
      hub.attach(a);
      await a.write(JournalTables.waterEntries);
      hub.refresh();
      expect(hub.current, same(a));
      await a.write(JournalTables.workoutEntries);
      await pumpEventQueue();
      expect(
        [for (final e in events) (e.seq, e.tables == JournalTables.all)],
        [(1, true), (2, false), (3, true), (4, false)],
      );
      expect(hub.lastChangeSeq, 4);
    });

    test('lần ghi của kết nối trước khi gắn thuộc về sự kiện "mọi bảng"', () async {
      final hub = JournalChangeHub();
      addTearDown(hub.dispose);
      final events = _collect(hub.changes);
      final a = _ChangeSource();
      final early = a.write(JournalTables.waterEntries);
      hub.attach(a);
      await early;
      expect(hub.lastChangeSeq, 1, reason: 'lần ghi trước khi gắn không tính thêm');
      await a.write(JournalTables.waterEntries);
      expect(hub.lastChangeSeq, 2);
      await pumpEventQueue();
      expect([for (final e in events) e.seq], [1, 2]);
    });
  });

  group('DriftJournalDbService', () {
    test('tạo, ghi, xóa toàn bộ, mở lại: thứ tự thay kết nối và seq', () async {
      final service = DriftJournalDbService(_opener());
      addTearDown(service.dispose);
      final events = _collect(service.changes);

      expect(await service.open(), isA<Welcome>());
      expect(service.journal, isNull);

      final created = await service.createNew(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
      );
      expect(created, isA<Opened>());
      final journal = service.journal!;
      final seqAfterCreate = service.lastChangeSeq;

      await journal.saveHideCalories(true);
      expect(service.lastChangeSeq, seqAfterCreate + 1, reason: 'đã tăng khi hàm ghi trả về');
      await pumpEventQueue();

      await service.startOver();
      expect(service.journal, isNull);
      expect(service.lastChangeSeq, seqAfterCreate + 2);
      expect(await service.open(), isA<Welcome>());
      await pumpEventQueue();

      final seqs = [for (final e in events) e.seq];
      expect(seqs, List.generate(seqs.length, (i) => i + 1), reason: 'seq liên tục, không lặp');
      expect(events.firstWhere((e) => e.seq == seqAfterCreate + 1).tables, {JournalTables.settings});
      expect(events.firstWhere((e) => e.seq == seqAfterCreate + 2).tables, JournalTables.all);
    });

    test('mở lại khi đang có kết nối: đóng kết nối cũ trước', () async {
      final opener = _opener();
      final service = DriftJournalDbService(opener);
      addTearDown(service.dispose);
      await service.createNew(const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false));
      final old = service.journal!;
      final reopened = await service.open();
      expect(reopened, isA<Opened>());
      expect(service.journal, isNot(same(old)));
      await expectLater(old.loadHideCalories(), throwsA(anything), reason: 'kết nối cũ đã đóng');
      await service.journal!.close();
    });
  });

  test('khôi phục lỗi sau khi đã đóng kết nối cũ (kiểm toán 02/12/2026): gắn lại CSDL cũ đã mở lại', () async {
    final src = _opener();
    final srcRepo = (await src.createNew(
      const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
    ) as Opened).repository;
    await srcRepo.saveHideCalories(false);
    final backup = await src.exportBackup(
      openRepository: srcRepo,
      secret: 'mat-khau-thu-1234',
      memoryKiB: 256,
      iterations: 1,
    );
    await srcRepo.close();

    final keys = _FlakyKeyStore();
    final service = DriftJournalDbService(_opener(keys));
    addTearDown(service.dispose);
    await service.createNew(const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false));
    await service.journal!.saveHideCalories(true);
    final old = service.journal!;

    // Lần đọc khóa của bước khôi phục được; bước mở bản mới đọc khóa lỗi 3 lần; lần mở lại CSDL cũ đọc được.
    keys.failFromRead = keys.reads + 2;
    final out = await service.restoreFromBackup(backupBytes: backup, secret: 'mat-khau-thu-1234');
    expect(out, isA<RestoreFailed>());
    expect(service.journal, isNot(same(old)));
    expect(await service.journal!.loadHideCalories(), isTrue, reason: 'dữ liệu cũ còn nguyên, kết nối dùng được');
    await service.journal!.close();
  });

  group('JournalSessionRepository', () {
    test('Chào mừng → tạo ở bước Đồng ý → Hồ sơ cơ thể; xóa toàn bộ về Chào mừng', () async {
      final service = DriftJournalDbService(_opener());
      addTearDown(service.dispose);
      final session = JournalSessionRepository(service);
      addTearDown(session.dispose);
      expect(session.status, DataStatus.loading);

      var ready = 0;
      await session.start(onReady: () async => ready++);
      expect((session.status, session.stage, ready), (DataStatus.welcome, SessionStage.welcome, 0));

      final ok = await session.ensureCreatedForConsent(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
        onAlreadyExists: () async => fail('chưa có dữ liệu'),
      );
      expect(ok, isTrue);
      expect((session.status, session.stage), (DataStatus.ready, SessionStage.onboardingBodyProfile));

      var cleared = false;
      await session.startOver(onCleared: () => cleared = true);
      expect(
        (session.status, session.stage, cleared, service.journal),
        (DataStatus.welcome, SessionStage.welcome, true, null),
      );
    });

    test('nhật ký có sẵn (không có kho CSDL): sẵn sàng ngay, không mở', () async {
      final service = MemoryJournalDbService(memoryJournalRepository());
      addTearDown(service.dispose);
      final session = JournalSessionRepository(service);
      addTearDown(session.dispose);
      expect((session.status, session.stage), (DataStatus.ready, SessionStage.ready));
      var ready = 0;
      await session.start(onReady: () async => ready++);
      expect(ready, 1);
      await expectLater(service.open(), throwsStateError);
    });
  });
}
