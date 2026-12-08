/// Giữ một đối tượng sống trong isolate nền và chạy lời gọi trên nó (ADR 0008, PR 5a-4).
///
/// Dùng cho thư viện chỉ đọc (món, DSLD): kiểm SHA-256, mở SQLite và tìm FTS chạy ở isolate nền, không chặn khung
/// hình. Lời gọi gửi sang isolate là closure; closure phải tạo ở hàm top-level hoặc static, chỉ giữ giá trị gửi được
/// (chuỗi, số, model thuần), không giữ `this` của lớp có `ReceivePort`.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:app_core/app_core.dart';

typedef BackgroundCall<T, R> = FutureOr<R> Function(T target);

class BackgroundHost<T> {
  BackgroundHost._(this._commands, this._isolate);

  final SendPort _commands;
  final Isolate _isolate;
  bool _closed = false;
  final _slots = <Object, _Slot>{};

  /// Tạo isolate nền và chạy [create] trong đó. Lỗi của [create] (vd. sai SHA-256) ném lại ở đây.
  static Future<BackgroundHost<T>> spawn<T>(FutureOr<T> Function() create, {String? debugName}) async {
    final ready = ReceivePort();
    final isolate = await Isolate.spawn<(SendPort, FutureOr<T> Function())>(
      _main<T>,
      (ready.sendPort, create),
      debugName: debugName,
      errorsAreFatal: false,
    );
    final first = await ready.first;
    ready.close();
    if (first is _Failure) {
      isolate.kill();
      Error.throwWithStackTrace(first.error, first.stackTrace);
    }
    return BackgroundHost._(first as SendPort, isolate);
  }

  /// Chạy [call] trên đối tượng trong isolate nền; lỗi trong isolate ném lại ở đây.
  Future<R> run<R>(BackgroundCall<T, R> call) async {
    if (_closed) throw StateError('BackgroundHost đã đóng');
    final reply = ReceivePort();
    _commands.send(_Command<T, R>(call, reply.sendPort));
    final res = await reply.first;
    reply.close();
    if (res is _Failure) Error.throwWithStackTrace(res.error, res.stackTrace);
    return res as R;
  }

  /// Như [run], nhưng mỗi [key] chỉ có một lời gọi chạy và một lời gọi chờ (rà soát 03/12, H7): gõ tìm nhanh thì lời
  /// gọi đang chờ bị thay bằng lời gọi mới và trả [superseded] ngay, không chạy truy vấn của chữ cũ. Lời gọi đang chạy
  /// thì chạy hết (isolate xử lý từng lệnh một).
  Future<R> runLatest<R>(Object key, BackgroundCall<T, R> call, {required R superseded}) {
    final slot = _slots.putIfAbsent(key, _Slot.new);
    if (!slot.busy) return _startSlot(slot, call);
    slot.dropQueued?.call();
    final done = Completer<R>();
    slot
      ..dropQueued = (() => done.complete(superseded))
      ..startQueued = (() => _startSlot(slot, call).then(done.complete, onError: done.completeError));
    return done.future;
  }

  Future<R> _startSlot<R>(_Slot slot, BackgroundCall<T, R> call) async {
    slot.busy = true;
    try {
      return await run(call);
    } finally {
      slot.busy = false;
      final next = slot.startQueued;
      slot
        ..startQueued = null
        ..dropQueued = null;
      if (next != null) unawaited(next());
    }
  }

  /// Chạy [dispose] (nếu có) trên đối tượng rồi dừng isolate.
  Future<void> close([BackgroundCall<T, void>? dispose]) async {
    if (_closed) return;
    try {
      if (dispose != null) await run(dispose);
    } finally {
      _closed = true;
      _isolate.kill();
    }
  }

  static Future<void> _main<T>((SendPort, FutureOr<T> Function()) args) async {
    final (ready, create) = args;
    final T target;
    try {
      target = await create();
    } on Object catch (e, st) {
      _Failure.sendTo(ready, e, st);
      return;
    }
    final commands = ReceivePort();
    ready.send(commands.sendPort);
    await for (final msg in commands) {
      if (msg is _Command<T, Object?>) await msg.execute(target);
    }
  }
}

/// Lời gọi theo khóa của [BackgroundHost.runLatest]: đang chạy hay chưa, lời gọi đang chờ (bắt đầu hoặc bỏ).
class _Slot {
  bool busy = false;
  Future<void> Function()? startQueued;
  void Function()? dropQueued;
}

class _Command<T, R> {
  _Command(this.call, this.reply);

  final BackgroundCall<T, R> call;
  final SendPort reply;

  Future<void> execute(T target) async {
    final Object? result;
    try {
      result = await call(target);
    } on Object catch (e, st) {
      _Failure.sendTo(reply, e, st);
      return;
    }
    try {
      reply.send(result);
    } on Object catch (e, st) {
      // Kết quả không gửi được qua isolate (lỗi lập trình): báo lỗi thay vì để bên gọi chờ mãi.
      _Failure.sendTo(reply, e, st);
    }
  }
}

class _Failure {
  _Failure(this.error, this.stackTrace);

  /// Lỗi gửi được qua isolate thì giữ nguyên kiểu (vd. `FoodLibraryIntegrityException`); không gửi được thì đổi
  /// thành `StateError` mang chuỗi mô tả.
  static void sendTo(SendPort port, Object e, StackTrace st) {
    final trace = StackTrace.fromString(st.toString());
    try {
      port.send(_Failure(e, trace));
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'background_host');
      port.send(_Failure(StateError(e.toString()), trace));
    }
  }

  final Object error;
  final StackTrace stackTrace;
}
