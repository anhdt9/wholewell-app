// Khung quét mã vạch: cấp quyền camera trong Cài đặt rồi quay về thì khung tự chạy (thử trên S24 22/12/2026).
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/platform/messages.g.dart';

class _Camera implements CameraHostApi {
  _Camera(this.answer);

  final Object answer;
  int calls = 0;

  @override
  Future<bool> hasCameraPermission() async {
    calls++;
    final a = answer;
    if (a is Exception) throw a;
    return a as bool;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MobileScannerState _withError(MobileScannerErrorCode code) =>
    const MobileScannerState.uninitialized().copyWith(error: MobileScannerException(errorCode: code));

void main() {
  group('recheckCameraOnResume', () {
    test('khung báo thiếu quyền và app quay lại tiền cảnh: kiểm lại quyền', () {
      expect(
        recheckCameraOnResume(AppLifecycleState.resumed, _withError(MobileScannerErrorCode.permissionDenied)),
        isTrue,
      );
    });

    test('không kiểm lại khi chưa quay lại tiền cảnh', () {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        expect(recheckCameraOnResume(s, _withError(MobileScannerErrorCode.permissionDenied)), isFalse, reason: '$s');
      }
    });

    test('không kiểm lại khi lỗi khác hay chưa có lỗi (đang mở lần đầu, camera đang chạy)', () {
      expect(recheckCameraOnResume(AppLifecycleState.resumed, _withError(MobileScannerErrorCode.unsupported)), isFalse);
      expect(recheckCameraOnResume(AppLifecycleState.resumed, const MobileScannerState.uninitialized()), isFalse);
    });
  });

  group('hasCameraPermission', () {
    test('trả lời của máy', () async {
      expect(await MobileScannerBarcodeService(cameraApi: _Camera(true)).hasCameraPermission(), isTrue);
      expect(await MobileScannerBarcodeService(cameraApi: _Camera(false)).hasCameraPermission(), isFalse);
    });

    test('nền tảng không trả lời: coi như chưa có quyền', () async {
      final camera = _Camera(PlatformException(code: 'channel-error'));
      expect(await MobileScannerBarcodeService(cameraApi: camera).hasCameraPermission(), isFalse);
      expect(camera.calls, 1);
    });
  });
}
