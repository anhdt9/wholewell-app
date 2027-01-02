// Chạy trên máy Android: app đọc được các mức của thanh cỡ chữ trong Cài đặt, và phóng chữ đúng như Android ở cỡ chữ máy
// đang đặt (đặc tả co-chu-rieng). Không đụng dữ liệu của app.
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wholewell/data/services/app_info_service.dart';
import 'package:wholewell/data/services/text_scale_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('các mức đọc từ máy; cỡ chữ từng mức như Android', () async {
    final scales = await PigeonTextScaleService().load();
    final sdk = (await PigeonAppInfoService().read())!.sdkInt;
    expect(scales.levels.first.sizes, hasLength(100), reason: 'hỏi được máy, không phải mức dự phòng');
    expect(scales.levels.map((l) => l.scale), containsAll([0.85, 1.0, 1.15, 1.3]));
    // Từ Android 14 có mức 200% và phóng không đều: chữ 14 thành 26, chữ 30 thành 38.
    if (sdk >= 34) {
      final max = scales.levels.last;
      expect(max.scale, 2);
      expect(max.apply(14), closeTo(26, 0.01));
      expect(max.apply(30), closeTo(38, 0.01));
    }
    final platform = PlatformDispatcher.instance;
    final level = scales.at(platform.textScaleFactor);
    for (var size = 8.0; size <= 40; size += 0.5) {
      expect(level.apply(size), closeTo(platform.scaleFontSize(size), 0.02), reason: 'chữ $size ở ${level.scale}');
    }
  });
}
