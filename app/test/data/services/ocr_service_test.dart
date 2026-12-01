// MlKitOcrService.captureLabelImage: đóng trình chụp nhãn thì không mở thêm camera hệ thống.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:wholewell/data/services/ocr_service.dart';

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
}
