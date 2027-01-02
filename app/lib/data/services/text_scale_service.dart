/// Hỏi máy các mức của thanh cỡ chữ trong Cài đặt và cỡ thật của chữ ở từng mức (đặc tả co-chu-rieng).
library;

import 'package:app_core/app_core.dart';

import '../../domain/text_scale.dart';
import '../../platform/messages.g.dart';

abstract interface class TextScaleService {
  /// Luôn có kết quả: không hỏi được máy thì [TextScales.standard].
  Future<TextScales> load();
}

/// Bản Android qua Pigeon (`TextScaleHost`).
class PigeonTextScaleService implements TextScaleService {
  PigeonTextScaleService({TextScaleHostApi? api}) : _api = api ?? TextScaleHostApi();

  final TextScaleHostApi _api;

  @override
  Future<TextScales> load() async {
    try {
      final levels = [
        for (final l in await _api.levels())
          if (l.sizes.isNotEmpty) TextScaleLevel(l.scale, l.sizes),
      ];
      return levels.length < 2 ? TextScales.standard : TextScales(levels);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'text_scale_service');
      return TextScales.standard;
    }
  }
}

/// Bản giả: trả [scales] do test đặt.
class FakeTextScaleService implements TextScaleService {
  FakeTextScaleService([TextScales? scales]) : scales = scales ?? TextScales.standard;

  final TextScales scales;

  @override
  Future<TextScales> load() async => scales;
}
