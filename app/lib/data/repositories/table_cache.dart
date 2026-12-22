/// Cache theo tập bảng đọc, dùng chung cho các repository (ADR 0015, refactor-plan 3.4, PR 5a-3b).
///
/// - Mỗi khóa (vd. một ngày) là một mục. Mục chỉ sống khi còn người nghe ([TableCache.listen]); người nghe cuối rời
///   đi thì bỏ mục. Chỗ chỉ đọc một lần thì dùng [TableCache.read], truy vấn thẳng, không vào cache.
/// - Mục nhớ `JournalDbService.lastChangeSeq` đọc ngay trước khi truy vấn. Có sự kiện đổi một bảng trong `reads` mà
///   `seq` lớn hơn số đã nhớ thì làm mới; sự kiện cũ hơn (vd. của lần ghi mà lần làm mới đã đọc) thì bỏ. Các sự kiện
///   tới cùng một lượt gộp thành một lần làm mới.
/// - Mỗi mục chỉ một truy vấn tại một thời điểm: sự kiện tới giữa lúc truy vấn chỉ đánh dấu "cần làm lại", truy vấn
///   xong thì chạy lại đúng một lần.
/// - [CacheHandle.refresh] chỉ trả về khi một truy vấn **bắt đầu sau lời gọi** đã xong. Mục bị bỏ giữa chừng thì kết
///   quả không ghi vào cache, không báo ai, không chạy lại; lời gọi làm mới đang chờ vẫn trả về bằng một truy vấn
///   riêng.
/// - Không có kết nối (chưa mở, đã xóa toàn bộ): giá trị rỗng, không truy vấn.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:journal_db/journal_db.dart';

import '../services/journal_db_service.dart';

typedef CacheLoader<K, V> = Future<V> Function(JournalRepository journal, K key);

class TableCache<K, V> {
  TableCache({required this.db, required this.reads, required this.load, required this.empty}) {
    _sub = db.changes.listen(_onChange);
  }

  final JournalDbService db;

  /// Bảng mà [load] đọc (`JournalTables`).
  final Set<String> reads;
  final CacheLoader<K, V> load;

  /// Giá trị khi không có kết nối hoặc chưa tải xong lần đầu.
  final V empty;

  final _entries = <K, _Entry<K, V>>{};
  StreamSubscription<JournalChange>? _sub;
  int _pendingSeq = 0;
  bool _scheduled = false;

  /// Số mục đang giữ (để test).
  @visibleForTesting
  int get entryCount => _entries.length;

  /// Nghe mục [key]; tải lần đầu nếu mục mới. [onChange] được gọi mỗi khi giá trị hoặc lỗi của mục đổi.
  CacheHandle<V> listen(K key, VoidCallback onChange) {
    final e = _entries.putIfAbsent(key, () => _Entry(this, key));
    final h = CacheHandle<V>._(e, onChange);
    e.handles.add(h);
    if (!e.started) e.run();
    return h;
  }

  /// Đọc một lần: truy vấn thẳng, không vào cache.
  Future<V> read(K key) {
    final j = db.journal;
    return j == null ? Future.value(empty) : load(j, key);
  }

  void _onChange(JournalChange e) {
    if (!e.tables.any(reads.contains)) return;
    if (e.seq > _pendingSeq) _pendingSeq = e.seq;
    if (_scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      for (final entry in _entries.values.toList()) {
        if (entry.seq < _pendingSeq) entry.invalidate();
      }
    });
  }

  void _remove(_Entry<K, V> e) {
    if (identical(_entries[e.key], e)) _entries.remove(e.key);
    e.dispose();
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
    for (final e in _entries.values.toList()) {
      e.dispose();
    }
    _entries.clear();
  }
}

/// Một người nghe của một mục.
class CacheHandle<V> {
  CacheHandle._(this._entry, this._onChange) {
    _live++;
  }

  static int _live = 0;

  /// Số người nghe chưa rời, của mọi cache (để test: đóng màn thì về như trước khi mở).
  @visibleForTesting
  static int get debugLiveCount => _live;

  final _Entry<Object?, V> _entry;
  final VoidCallback _onChange;
  bool _cancelled = false;

  V get value => _entry.value;

  /// Đã có kết quả của ít nhất một lần truy vấn.
  bool get loaded => _entry.loaded;

  /// Lỗi của lần truy vấn gần nhất (giá trị cũ giữ nguyên); null khi lần gần nhất thành công.
  Object? get error => _entry.error;

  /// Làm mới và trả giá trị của một truy vấn bắt đầu sau lời gọi này (vd. sau khi ghi, để so cờ vượt giới hạn).
  Future<V> refresh() => _entry.refresh();

  /// Rời mục; người nghe cuối rời đi thì bỏ mục khỏi cache.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _live--;
    _entry.handles.remove(this);
    if (_entry.handles.isEmpty) _entry.cache._remove(_entry);
  }
}

class _Entry<K, V> {
  _Entry(this.cache, this.key) : value = cache.empty;

  final TableCache<K, V> cache;
  final K key;
  final handles = <CacheHandle<V>>[];

  V value;
  bool loaded = false;
  Object? error;

  /// `lastChangeSeq` đọc ngay trước truy vấn gần nhất.
  int seq = -1;
  bool started = false;
  bool running = false;
  bool dirty = false;
  bool disposed = false;

  /// Lời gọi làm mới đang chờ một truy vấn bắt đầu sau chúng.
  var _waiting = <Completer<V>>[];

  void invalidate() {
    if (disposed) return;
    if (running) {
      dirty = true;
    } else {
      run();
    }
  }

  Future<V> refresh() {
    if (disposed) return cache.read(key);
    final c = Completer<V>();
    _waiting.add(c);
    if (running) {
      dirty = true;
    } else {
      run();
    }
    return c.future;
  }

  void run() {
    started = true;
    running = true;
    dirty = false;
    final waiters = _waiting;
    _waiting = [];
    seq = cache.db.lastChangeSeq;
    final j = cache.db.journal;
    unawaited(_query(j, waiters));
  }

  Future<void> _query(JournalRepository? j, List<Completer<V>> waiters) async {
    try {
      final v = j == null ? cache.empty : await cache.load(j, key);
      for (final w in waiters) {
        w.complete(v);
      }
      if (disposed) return;
      value = v;
      loaded = true;
      error = null;
      _notify();
    } on Object catch (e, st) {
      for (final w in waiters) {
        w.completeError(e, st);
      }
      // Lỗi lập trình: ném lại để bộ bắt lỗi toàn cục ghi log (`PlatformDispatcher.onError`, rà soát Flutter 08/12/2026,
      // mục 1); app chạy tiếp, lời gọi đang chờ đã nhận lỗi ở trên.
      if (e is Error) rethrow;
      if (disposed) return;
      error = e;
      _notify();
    } finally {
      running = false;
      if (!disposed && (dirty || _waiting.isNotEmpty)) run();
    }
  }

  void _notify() {
    for (final h in handles.toList()) {
      if (!h._cancelled) h._onChange();
    }
  }

  void dispose() {
    if (disposed) return;
    disposed = true;
    // Lời gọi làm mới đang chờ không được treo: trả bằng một truy vấn riêng, không ghi vào cache.
    final waiters = _waiting;
    _waiting = [];
    if (waiters.isEmpty) return;
    unawaited(
      cache
          .read(key)
          .then(
            (v) {
              for (final w in waiters) {
                w.complete(v);
              }
            },
            onError: (Object e, StackTrace st) {
              for (final w in waiters) {
                w.completeError(e, st);
              }
            },
          ),
    );
  }
}

/// Lần đọc đầu của một trong [handles] bị lỗi (chưa có giá trị nào để hiện): màn hiện lỗi kèm "Thử lại" thay vì vòng
/// tải mãi (rà soát sâu 09/12/2026, P1-1). Handle đã có giá trị cũ thì vẫn hiện giá trị đó.
bool anyFirstLoadFailed(Iterable<CacheHandle<Object?>?> handles) =>
    handles.any((h) => h != null && !h.loaded && h.error != null);

/// Đọc lại các handle đang lỗi trong [handles]; lỗi mới giữ trong handle, màn vẫn hiện "Thử lại".
Future<void> retryFailedLoads(Iterable<CacheHandle<Object?>?> handles) async {
  for (final h in handles) {
    if (h == null || h.error == null) continue;
    try {
      await h.refresh();
    } on Exception {
      // Giữ trong `h.error`.
    }
  }
}
