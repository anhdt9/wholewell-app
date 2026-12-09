// TableCache (ADR 0015, refactor-plan 3.4, PR 5a-3b).
import 'dart:async';
import 'dart:io' show FileSystemException;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show WorkoutEntry;
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/table_cache.dart';
import 'package:wholewell/data/services/journal_db_service.dart';

/// Truy vấn giả: giá trị là số thứ tự của lần truy vấn; có thể chặn để giữ truy vấn "đang chạy".
class _Loader {
  int calls = 0;
  bool block = false;
  final gates = <Completer<void>>[];

  Future<int> call(JournalRepository journal, String key) async {
    final n = ++calls;
    if (block) {
      final c = Completer<void>();
      gates.add(c);
      await c.future;
    }
    return n;
  }

  void releaseAll() {
    for (final g in gates) {
      if (!g.isCompleted) g.complete();
    }
  }
}

typedef _Setup = ({
  InMemoryJournalRepository journal,
  MemoryJournalDbService db,
  _Loader loader,
  TableCache<String, int> cache,
});

_Setup _setup() {
  final journal = InMemoryJournalRepository();
  final db = MemoryJournalDbService(journal);
  final loader = _Loader();
  final cache = TableCache<String, int>(db: db, reads: {JournalTables.waterEntries}, load: loader.call, empty: 0);
  addTearDown(() async {
    loader.releaseAll();
    await cache.dispose();
    await db.dispose();
  });
  return (journal: journal, db: db, loader: loader, cache: cache);
}

Future<void> _settle() => pumpEventQueue();

void main() {
  test('nghe lần đầu thì tải; người nghe cuối rời đi thì bỏ mục', () async {
    final s = _setup();
    var notified = 0;
    final a = s.cache.listen('k', () => notified++);
    final b = s.cache.listen('k', () {});
    await _settle();
    expect((a.value, a.loaded, s.loader.calls, notified), (1, true, 1, 1));
    a.cancel();
    expect(s.cache.entryCount, 1);
    b.cancel();
    expect(s.cache.entryCount, 0);
  });

  test('chỉ làm mới khi bảng mà nó đọc bị đổi; gộp các sự kiện tới cùng lượt', () async {
    final s = _setup();
    final h = s.cache.listen('k', () {});
    await _settle();
    await s.journal.addWorkout(clock.now(), const WorkoutEntry(activityCode: '12030', minutes: 10));
    await _settle();
    expect(s.loader.calls, 1, reason: 'buổi tập không thuộc bảng nó đọc');
    await Future.wait([s.journal.addWater(clock.now(), 100), s.journal.addWater(clock.now(), 200)]);
    await _settle();
    expect((s.loader.calls, h.value), (2, 2));
  });

  test(
    'bỏ sự kiện cũ: lần làm mới sau khi ghi đã đọc dữ liệu mới, sự kiện của lần ghi không gây truy vấn nữa',
    () async {
      final s = _setup();
      final h = s.cache.listen('k', () {});
      await _settle();
      await s.journal.addWater(clock.now(), 100);
      // Làm mới ngay sau khi ghi, trước khi sự kiện của lần ghi tới.
      final v = await h.refresh();
      await _settle();
      expect((v, s.loader.calls), (2, 2));
    },
  );

  test('sự kiện tới giữa lúc truy vấn: truy vấn xong thì chạy lại đúng một lần', () async {
    final s = _setup();
    s.loader.block = true;
    final h = s.cache.listen('k', () {});
    await s.journal.addWater(clock.now(), 100);
    await s.journal.addWater(clock.now(), 200);
    await _settle();
    expect(s.loader.calls, 1, reason: 'chưa chạy truy vấn thứ hai khi truy vấn đầu chưa xong');
    s.loader.block = false;
    s.loader.releaseAll();
    await _settle();
    expect((s.loader.calls, h.value), (2, 2));
  });

  test('lời gọi làm mới chờ đúng truy vấn bắt đầu sau nó', () async {
    final s = _setup();
    s.loader.block = true;
    final h = s.cache.listen('k', () {});
    await _settle();
    int? got;
    unawaited(h.refresh().then((v) => got = v));
    s.loader.gates.first.complete();
    await _settle();
    expect(got, isNull, reason: 'truy vấn 1 bắt đầu trước lời gọi, không dùng kết quả của nó');
    expect(h.value, 1);
    s.loader.releaseAll();
    await _settle();
    expect(got, 2);
  });

  test('mục bị bỏ giữa lúc truy vấn: không ghi vào cache, không báo, không chạy lại', () async {
    final s = _setup();
    s.loader.block = true;
    var notified = 0;
    final h = s.cache.listen('k', () => notified++);
    await s.journal.addWater(clock.now(), 100);
    await _settle();
    h.cancel();
    s.loader.releaseAll();
    await _settle();
    expect((notified, s.loader.calls, s.cache.entryCount), (0, 1, 0));
  });

  test('mục bị bỏ khi có lời gọi làm mới đang chờ: lời gọi vẫn trả số mới bằng một truy vấn riêng', () async {
    final s = _setup();
    s.loader.block = true;
    final h = s.cache.listen('k', () {});
    await _settle();
    final pending = h.refresh();
    h.cancel();
    s.loader.block = false;
    s.loader.releaseAll();
    expect(await pending, 2);
    await _settle();
    expect(s.loader.calls, 2, reason: 'mục đã bỏ không chạy lại');
  });

  test('không có kết nối (xóa toàn bộ): giá trị rỗng, không truy vấn', () async {
    final s = _setup();
    final h = s.cache.listen('k', () {});
    await _settle();
    await s.db.startOver();
    await _settle();
    expect((h.value, s.loader.calls), (0, 1));
    expect(await s.cache.read('k'), 0);
  });

  test('đọc một lần thì truy vấn thẳng, không tạo mục', () async {
    final s = _setup();
    expect(await s.cache.read('k'), 1);
    expect(s.cache.entryCount, 0);
  });

  test(
    'lần đọc đầu lỗi: anyFirstLoadFailed báo lỗi; retryFailedLoads đọc lại; có giá trị cũ thì không coi là lỗi',
    () async {
      final journal = InMemoryJournalRepository();
      final db = MemoryJournalDbService(journal);
      var fail = true;
      final cache = TableCache<String, int>(
        db: db,
        reads: {JournalTables.waterEntries},
        load: (_, _) async => fail ? throw const FileSystemException('đọc lỗi') : 7,
        empty: 0,
      );
      addTearDown(() async {
        await cache.dispose();
        await db.dispose();
      });
      final h = cache.listen('k', () {});
      await _settle();
      expect((h.loaded, anyFirstLoadFailed([h, null])), (false, true));

      fail = false;
      await retryFailedLoads([h]);
      expect((h.loaded, h.value, anyFirstLoadFailed([h])), (true, 7, false));

      fail = true;
      await expectLater(h.refresh(), throwsA(isA<FileSystemException>()));
      expect(h.error, isNotNull);
      expect(anyFirstLoadFailed([h]), isFalse, reason: 'còn giá trị cũ thì vẫn hiện giá trị đó');
    },
  );
}
