/// Nhận giọng nói tiếng Việt chỉ trên máy (đặc tả voice-input): điền chữ vào ô tìm, không lưu âm thanh, không gửi đi
/// đâu. Android dùng `SpeechRecognizer.createOnDeviceSpeechRecognizer` (từ Android 13, đã cài gói tiếng Việt).
library;

import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;

import '../../platform/messages.g.dart';

/// Một sự kiện khi đang nghe.
sealed class SpeechEvent {
  const SpeechEvent();
}

/// Chữ tạm, còn đổi.
class SpeechPartial extends SpeechEvent {
  const SpeechPartial(this.text);
  final String text;
}

/// Chữ cuối (rỗng khi không nghe ra chữ nào). Sau sự kiện này luồng đóng.
class SpeechFinal extends SpeechEvent {
  const SpeechFinal(this.text);
  final String text;
}

enum SpeechErrorKind {
  /// Không nghe thấy hay không nhận ra chữ.
  noMatch,

  /// Bộ nhận dạng đang bận, hay lỗi khác của máy.
  other,
}

/// Lỗi; sau sự kiện này luồng đóng.
class SpeechFailed extends SpeechEvent {
  const SpeechFailed(this.kind);
  final SpeechErrorKind kind;
}

abstract interface class SpeechInputService {
  /// Máy nhận được tiếng Việt trên máy. False thì không có nút micro.
  Future<bool> isAvailable();

  /// Có quyền micro (chưa có thì hỏi).
  Future<bool> ensurePermission();

  /// Bắt đầu nghe. Luồng đóng sau [SpeechFinal] hay [SpeechFailed], hay khi [cancel].
  Stream<SpeechEvent> listen();

  /// Thôi nghe, lấy chữ đã nghe được (tới qua [SpeechFinal]).
  Future<void> stop();

  /// Hủy, đóng luồng, không trả chữ.
  Future<void> cancel();
}

/// Bản Android qua Pigeon.
class PigeonSpeechInputService implements SpeechInputService, SpeechFlutterApi {
  PigeonSpeechInputService({SpeechHostApi? api}) : _api = api ?? SpeechHostApi();

  final SpeechHostApi _api;
  StreamController<SpeechEvent>? _events;
  bool _registered = false;

  /// Mã `SpeechRecognizer.ERROR_NO_MATCH`, `ERROR_SPEECH_TIMEOUT` của Android.
  static const _noMatchCodes = {7, 6};

  @override
  Future<bool> isAvailable() async {
    try {
      return await _api.isAvailable();
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> ensurePermission() async {
    try {
      return await _api.ensureMicPermission();
    } on PlatformException {
      return false;
    }
  }

  @override
  Stream<SpeechEvent> listen() {
    if (!_registered) {
      SpeechFlutterApi.setUp(this);
      _registered = true;
    }
    unawaited(_events?.close());
    final events = StreamController<SpeechEvent>();
    _events = events;
    unawaited(
      _api.startListening().catchError((Object _) {
        _finish(const SpeechFailed(SpeechErrorKind.other));
      }),
    );
    return events.stream;
  }

  @override
  Future<void> stop() async {
    try {
      await _api.stopListening();
    } on PlatformException {
      _finish(const SpeechFailed(SpeechErrorKind.other));
    }
  }

  @override
  Future<void> cancel() async {
    unawaited(_events?.close());
    _events = null;
    try {
      await _api.cancelListening();
    } on PlatformException {
      // Không còn gì để hủy.
    }
  }

  void _finish(SpeechEvent last) {
    final events = _events;
    _events = null;
    if (events == null) return;
    events.add(last);
    unawaited(events.close());
  }

  @override
  void onSpeechPartial(String text) => _events?.add(SpeechPartial(text));

  @override
  void onSpeechFinal(String text) => _finish(SpeechFinal(text));

  @override
  void onSpeechError(int code) =>
      _finish(SpeechFailed(_noMatchCodes.contains(code) ? SpeechErrorKind.noMatch : SpeechErrorKind.other));
}

/// Bản giả: test đặt [available], [permission] rồi phát sự kiện bằng [emit].
class FakeSpeechInputService implements SpeechInputService {
  FakeSpeechInputService({this.available = false, this.permission = true});

  bool available;
  bool permission;
  int listenCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;
  StreamController<SpeechEvent>? _events;

  /// Đang nghe.
  bool get listening => _events != null;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> ensurePermission() async => permission;

  @override
  Stream<SpeechEvent> listen() {
    listenCalls++;
    final events = StreamController<SpeechEvent>();
    _events = events;
    return events.stream;
  }

  /// Phát [event]; chữ cuối hay lỗi thì đóng luồng.
  void emit(SpeechEvent event) {
    final events = _events;
    if (events == null) return;
    events.add(event);
    if (event is! SpeechPartial) {
      _events = null;
      unawaited(events.close());
    }
  }

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> cancel() async {
    cancelCalls++;
    final events = _events;
    _events = null;
    await events?.close();
  }
}
