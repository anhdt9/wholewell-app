/// Đọc to lời nhắc bằng bộ đọc có sẵn trên máy (đặc tả doc-to-nhac-uong): hỏi giọng đã tải, nghe thử. Chỉ dùng giọng
/// không cần mạng. Phần đọc khi chuông kêu nằm ở Android (`ReminderSpeechService`), nhận câu kèm lịch nhắc.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';

import '../../domain/reminder_speech.dart';
import '../../platform/messages.g.dart';

abstract interface class SpeechOutputService {
  /// Mã ngôn ngữ (`vi`, `en`…) các giọng dùng được khi không có mạng; rỗng khi máy không có bộ đọc.
  Future<Set<String>> languages();

  /// Đọc [parts]; có [minutesOfDay] thì đọc câu mở đầu như lúc chuông kêu. Xong khi đọc hết hay bị [stop]; `false` khi máy
  /// không đọc được. Đang đọc câu khác thì bỏ câu đó.
  Future<bool> speak(List<SpeechPart> parts, {int? minutesOfDay});

  Future<void> stop();

  /// Mở phần giọng đọc trong cài đặt máy.
  Future<void> openVoiceSettings();
}

/// Bản Android qua Pigeon.
class PigeonSpeechOutputService implements SpeechOutputService {
  PigeonSpeechOutputService({ReminderSpeechHostApi? api}) : _api = api ?? ReminderSpeechHostApi();

  final ReminderSpeechHostApi _api;

  @override
  Future<Set<String>> languages() async => await _guard(() async => (await _api.languages()).toSet()) ?? const {};

  @override
  Future<bool> speak(List<SpeechPart> parts, {int? minutesOfDay}) async =>
      await _guard(() => _api.speak(minutesOfDay, [for (final p in parts) PbSpeechPart(lang: p.lang, text: p.text)])) ??
      false;

  @override
  Future<void> stop() => _guard(_api.stop);

  @override
  Future<void> openVoiceSettings() => _guard(_api.openVoiceSettings);

  /// Bộ đọc của máy hỏng thì coi như không đọc được, không làm hỏng màn.
  Future<T?> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'speech_output_service');
      return null;
    }
  }
}

/// Bản giả: [available] là giọng của máy; câu đang đọc chờ [finish] hay [stop].
class FakeSpeechOutputService implements SpeechOutputService {
  FakeSpeechOutputService({this.available = const {}});

  Set<String> available;
  final spoken = <({List<SpeechPart> parts, int? minutesOfDay})>[];
  int openSettingsCalls = 0;
  Completer<bool>? _current;

  bool get speaking => _current != null;

  @override
  Future<Set<String>> languages() async => available;

  @override
  Future<bool> speak(List<SpeechPart> parts, {int? minutesOfDay}) {
    finish();
    spoken.add((parts: parts, minutesOfDay: minutesOfDay));
    return (_current = Completer<bool>()).future;
  }

  /// Câu đang đọc xong ([ok] false: máy không đọc được).
  void finish({bool ok = true}) {
    _current?.complete(ok);
    _current = null;
  }

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> openVoiceSettings() async => openSettingsCalls++;
}
