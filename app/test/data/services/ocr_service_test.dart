// MlKitOcrService: đóng trình chụp nhãn thì không mở thêm camera hệ thống; chỗ ML Kit đọc ra "d-alpha" được nhìn lại trên
// ảnh.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:image_picker/image_picker.dart';
import 'package:wholewell/data/services/ocr_service.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/platform/messages.g.dart';

class _CountingPicker extends ImagePicker {
  int calls = 0;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls++;
    return XFile('camera.jpg');
  }
}

/// Bên cắt ảnh: ghi [word] cho ô một từ, ảnh bất kỳ cho vùng bảng; [word] null thì không cắt được ô từ.
class _FakeCrop extends LabelImageHostApi {
  _FakeCrop(this.word);
  final File? word;
  final wordCropsFrom = <String>[];
  final written = <String>[];

  @override
  Future<bool> cropForOcr(
    String path,
    double left,
    double top,
    double right,
    double bottom,
    double scale,
    int maxSide,
    String outPath,
  ) async {
    final table = right - left > 300;
    if (!table) wordCropsFrom.add(path);
    if (!table && word == null) return false;
    File(outPath).writeAsBytesSync(table ? [0] : word!.readAsBytesSync());
    written.add(outPath);
    return true;
  }
}

/// Dòng chữ theo khuôn ML Kit trả về, mỗi chữ cái rộng [letter], cao gấp ba.
Map<String, Object?> _mlKitLine(String text, double top, {double letter = 10}) {
  final bottom = top + 3 * letter;
  Map<String, Object?> box(double left, double right) => {
    'rect': {'left': left, 'top': top, 'right': right, 'bottom': bottom},
    'points': [
      for (final (x, y) in [(left, top), (right, top), (right, bottom), (left, bottom)]) {'x': x, 'y': y},
    ],
    'recognizedLanguages': <String>[],
    'confidence': 0.9,
    'angle': 0.0,
  };
  return {
    'text': text,
    ...box(0, text.length * letter),
    'elements': [
      for (final m in RegExp(r'\S+').allMatches(text))
        {'text': m[0], ...box(m.start * letter, m.end * letter), 'symbols': <Object?>[]},
    ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('google_mlkit_document_scanner');

  void scannerThrows(String message) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'vision#startDocumentScanner') {
        throw PlatformException(code: 'DocumentScanner', message: message);
      }
      return null;
    });
  }

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  test('người dùng đóng trình chụp: không mở camera hệ thống, không có ảnh', () async {
    scannerThrows('Operation cancelled');
    final picker = _CountingPicker();
    final result = await MlKitOcrService(picker: picker).captureLabelImage();
    expect(picker.calls, 0);
    expect(result.paths, isEmpty);
    expect(result.permissionDenied, isFalse);
  });

  test('không mở được trình chụp: dùng camera hệ thống', () async {
    scannerThrows('Failed to start document scanner');
    final picker = _CountingPicker();
    final result = await MlKitOcrService(picker: picker).captureLabelImage();
    expect(picker.calls, 1);
    expect(result.paths, ['camera.jpg']);
  });

  group('nhìn lại "d-alpha" trên ảnh', () {
    const recognizer = MethodChannel('google_mlkit_text_recognizer');
    late Directory cache;
    late File photo;
    final read = <String>[];

    setUp(() {
      cache = Directory.systemTemp.createTempSync('ww_ocr_');
      photo = File('${cache.path}/nhan.jpg')..writeAsBytesSync([0]);
      read.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(recognizer, (
        call,
      ) async {
        read.add(((call.arguments as Map)['imageData'] as Map)['path'] as String);
        final lines = [
          // Tiêu đề rộng bằng bảng như trên nhãn thật.
          _mlKitLine('Supplement Facts', 0, letter: 30),
          _mlKitLine('Vitamin E (as d-alpha tocopheryl acetate) 15 mg', 120),
          _mlKitLine('Zinc (as zinc oxide) 11 mg', 170),
        ];
        return {
          'text': '',
          'blocks': [
            {...lines.first, 'lines': lines},
          ],
        };
      });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(recognizer, null);
      cache.deleteSync(recursive: true);
    });

    Future<(String form, String? labelForm)> formFrom(_FakeCrop crop) async {
      final service = MlKitOcrService(cacheDir: () async => cache, labelImage: crop);
      final result = await service.recognizeLabelFromImage(photo.path);
      expect(result.errorMessage, isNull);
      final e = SupplementLabelParser.parsePackage(
        result.lines,
        uncertainRows: result.uncertainLines,
      ).ingredients.singleWhere((p) => p.nutrientId == 'vitE');
      expect(e.amount, 15);
      return (e.form, e.labelForm);
    }

    test('ảnh in "dl-alpha": dòng thành dạng tổng hợp, dạng trên nhãn sửa theo; ô cắt xóa sau khi nhìn', () async {
      final crop = _FakeCrop(File('test/fixtures/dl_alpha/331460.jpg'));
      expect(await formFrom(crop), (NutrientForm.synthetic2r, 'dl-alpha tocopheryl acetate'));
      // Mỗi lần đọc nhìn trên đúng ảnh của lần đó: ảnh nhãn, rồi vùng bảng đã phóng.
      expect(read, hasLength(2));
      expect(crop.wordCropsFrom, read);
      expect(crop.written, hasLength(3));
      expect([for (final p in crop.written) File(p).existsSync()], everyElement(isFalse));
    });

    test('ảnh in "d-alpha": giữ dạng tự nhiên', () async {
      final crop = _FakeCrop(File('test/fixtures/dl_alpha/178492.jpg'));
      expect(await formFrom(crop), (NutrientForm.natural2r, 'd-alpha tocopheryl acetate'));
    });

    test('không cắt được ô chữ, hay ô không phải ảnh: chưa rõ dạng, không mất kết quả đọc', () async {
      expect(await formFrom(_FakeCrop(null)), (NutrientForm.unknown, 'd-alpha tocopheryl acetate'));
      expect(await formFrom(_FakeCrop(photo)), (NutrientForm.unknown, 'd-alpha tocopheryl acetate'));
    });
  });
}
