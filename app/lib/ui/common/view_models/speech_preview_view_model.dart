/// Giọng đọc của máy và nghe thử (đặc tả doc-to-nhac-uong), dùng chung cho màn Nhắc giờ và bảng "Giọng đọc tên".
library;

import 'package:flutter/foundation.dart';

import '../../../data/services/speech_output_service.dart';
import '../../../domain/reminder_speech.dart';

class SpeechPreviewViewModel extends ChangeNotifier {
  SpeechPreviewViewModel(this._speech);

  final SpeechOutputService _speech;
  Set<String>? _languages;
  int _seq = 0;
  bool _speaking = false;
  bool _disposed = false;

  /// Giọng máy đang có; null khi chưa hỏi xong.
  Set<String>? get languages => _languages;

  bool get speaking => _speaking;

  /// Hỏi lại giọng của máy (lúc mở màn, lúc quay lại từ cài đặt).
  Future<void> refresh() async {
    final found = await _speech.languages();
    if (_disposed || (_languages != null && setEquals(found, _languages))) return;
    _languages = found;
    notifyListeners();
  }

  /// Đọc [parts] (bỏ câu đang đọc). `false` khi máy không đọc được.
  Future<bool> play(List<SpeechPart> parts, {int? minutesOfDay}) async {
    final seq = ++_seq;
    _set(speaking: true);
    final ok = await _speech.speak(parts, minutesOfDay: minutesOfDay);
    // Câu sau đã thay câu này thì để câu sau báo.
    if (seq != _seq) return true;
    _set(speaking: false);
    return ok;
  }

  Future<void> stop() async {
    if (_speaking) await _speech.stop();
  }

  Future<void> openVoiceSettings() => _speech.openVoiceSettings();

  void _set({required bool speaking}) {
    if (_disposed || speaking == _speaking) return;
    _speaking = speaking;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stop().ignore();
    super.dispose();
  }
}
