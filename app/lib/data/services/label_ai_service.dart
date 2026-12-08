/// AI đọc nhãn trên máy (refactor-plan 3.2, PR 4b): Gemini Nano qua Android AICore gợi ý tách thành phần từ chữ
/// OCR. Chỉ chạy khi mô hình đã có sẵn trên máy, không tự tải; người dùng xác nhận từng dòng; engine quyết định mọi
/// số và cảnh báo (AGENTS.md).
library;

import '../../platform/messages.g.dart';

import 'package:app_core/app_core.dart';

abstract interface class LabelAiService {
  /// JSON gợi ý thành phần từ các dòng chữ OCR, hoặc null khi không có mô hình, không hỗ trợ hay lỗi.
  Future<String?> extractLabelJson(List<String> ocrLines);
}

/// Bản Android qua Pigeon (`LabelAiHostApi`, `LabelGenAiExtractor.kt`).
class PigeonLabelAiService implements LabelAiService {
  PigeonLabelAiService({LabelAiHostApi? api}) : _api = api ?? LabelAiHostApi();
  final LabelAiHostApi _api;

  @override
  Future<String?> extractLabelJson(List<String> ocrLines) async {
    if (ocrLines.isEmpty) return null;
    try {
      return await _api.extractLabelJson(ocrLines.join('\n'));
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'label_ai_service');
      return null;
    }
  }
}

/// Bản giả cho test: trả [nextJson].
class FakeLabelAiService implements LabelAiService {
  FakeLabelAiService({this.nextJson});
  String? nextJson;

  @override
  Future<String?> extractLabelJson(List<String> ocrLines) async => nextJson;
}
