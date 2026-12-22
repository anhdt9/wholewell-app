/// Quét mã vạch sản phẩm (refactor-plan 3.2, PR 4b): khung camera quét trực tiếp, nút quét một lần (bản giả),
/// tìm mã trong ảnh chọn từ thư viện. Màn hình không import `mobile_scanner`; chỉ service này dùng plugin.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../platform/messages.g.dart';

/// Lề khung ngắm so với khung camera: hai bên 16 dp để khung ngắm rộng theo khung camera (chủ dự án đổi 04/12/2026);
/// trên và dưới 56 dp, đủ chỗ nút đèn pin 48 dp (cách mép 4 dp) ở góc trên phải mà không chạm khung ngắm.
const liveScanFrameInsets = EdgeInsets.symmetric(horizontal: 16, vertical: 56);

/// Khung ngắm trong ô [size], ở giữa. Chỉ mã nằm trong khung được nhận (đặc tả audit-ux-2026-12, mục E); màn vẽ viền
/// theo cùng khung.
Rect liveScanFrame(Size size) => Rect.fromCenter(
  center: size.center(Offset.zero),
  width: math.max(0, size.width - liveScanFrameInsets.horizontal),
  height: math.max(0, size.height - liveScanFrameInsets.vertical),
);

/// Đèn pin của khung camera: báo khi đổi; [available] false khi máy không có đèn hoặc camera chưa chạy.
abstract interface class LiveScannerTorch implements Listenable {
  bool get available;
  bool get on;
  Future<void> toggle();
}

/// Khung camera không chạy được (chữ hiển thị do màn chọn, không dùng lời lỗi tiếng Anh của plugin).
enum LivePreviewError { permissionDenied, unsupported, failed }

abstract interface class BarcodeService {
  /// Có khung camera quét trực tiếp (Android, iOS).
  bool get hasLivePreview;

  /// Có nút "Quét mã vạch" quét một lần (bản giả cho test).
  bool get hasScanButton;

  /// Khung camera quét trực tiếp; [onCode] nhận mã sản phẩm (EAN/UPC) mỗi lần camera thấy mã trong khung ngắm;
  /// [onError] dựng phần thay khung khi camera không chạy (vd. người dùng từ chối quyền); [overlay] vẽ lên khung camera
  /// (khung ngắm, nút đèn pin).
  Widget buildLivePreview({
    required ValueChanged<String?> onCode,
    required Widget Function(BuildContext context, LivePreviewError error) onError,
    Widget Function(BuildContext context, LiveScannerTorch torch)? overlay,
  });

  /// Quét một lần; null khi người dùng bỏ hoặc không có mã.
  Future<String?> scanOnce();

  /// Mã vạch đầu tiên (đã bỏ khoảng trắng) tìm thấy trong các ảnh, hoặc null.
  Future<String?> detectFromImages(List<String> imagePaths);

  /// Giải phóng bộ điều khiển quét ảnh nếu đã khởi tạo.
  Future<void> dispose();
}

/// Loại mã trên bao bì sản phẩm (GTIN): bỏ qua QR và mã khác (rà soát 03/12, T5).
const productBarcodeFormats = {BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE};

/// Mã sản phẩm đầu tiên trong [barcodes] (đã bỏ khoảng trắng), hoặc null.
String? firstProductCode(Iterable<Barcode> barcodes) {
  for (final b in barcodes) {
    if (!productBarcodeFormats.contains(b.format)) continue;
    final code = b.rawValue?.trim();
    if (code != null && code.isNotEmpty) return code;
  }
  return null;
}

/// Khung camera đang báo thiếu quyền mà app vừa quay lại tiền cảnh: kiểm lại quyền (không hỏi), vì người dùng có thể
/// vừa cấp quyền trong Cài đặt (thử trên S24 22/12/2026: trước đây khung vẫn báo thiếu quyền tới khi mở lại màn).
@visibleForTesting
bool recheckCameraOnResume(AppLifecycleState state, MobileScannerState scanner) =>
    state == AppLifecycleState.resumed && scanner.error?.errorCode == MobileScannerErrorCode.permissionDenied;

/// Bản thật dùng `mobile_scanner`. Trên nền tảng không có camera quét thì không có khung, không có nút.
class MobileScannerBarcodeService implements BarcodeService {
  MobileScannerBarcodeService({CameraHostApi? cameraApi}) : _cameraApi = cameraApi ?? CameraHostApi();

  final CameraHostApi _cameraApi;
  MobileScannerController? _imageController;
  bool _disposed = false;

  @override
  bool get hasLivePreview =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  bool get hasScanButton => false;

  @override
  Widget buildLivePreview({
    required ValueChanged<String?> onCode,
    required Widget Function(BuildContext context, LivePreviewError error) onError,
    Widget Function(BuildContext context, LiveScannerTorch torch)? overlay,
  }) => _LiveScanner(onCode: onCode, onError: onError, overlay: overlay, hasCameraPermission: hasCameraPermission);

  /// Đã có quyền camera (chỉ kiểm, không hỏi); false khi nền tảng không trả lời.
  @visibleForTesting
  Future<bool> hasCameraPermission() async {
    try {
      return await _cameraApi.hasCameraPermission();
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> scanOnce() async => null;

  @override
  Future<String?> detectFromImages(List<String> imagePaths) async {
    if (!hasLivePreview || imagePaths.isEmpty || _disposed) return null;
    final ctrl = _imageController ??= MobileScannerController(
      autoStart: false,
      formats: productBarcodeFormats.toList(),
    );
    for (final p in imagePaths) {
      final capture = await ctrl.analyzeImage(p);
      final code = firstProductCode(capture?.barcodes ?? const []);
      if (code != null) return code;
    }
    return null;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final ctrl = _imageController;
    _imageController = null;
    if (ctrl != null) await ctrl.dispose();
  }
}

/// Bản giả cho test: có nút "Quét mã vạch" trả [nextBarcode]; ảnh nào cũng trả [nextBarcodeFromImage]. Với
/// [liveError] thì thay nút bằng khung camera báo lỗi đó.
class FakeBarcodeService implements BarcodeService {
  FakeBarcodeService({this.nextBarcode, this.nextBarcodeFromImage, this.liveError, this.torch});
  String? nextBarcode;
  String? nextBarcodeFromImage;
  final LivePreviewError? liveError;

  /// Có thì khung camera giả chạy (nền đen, vẽ [BarcodeService.buildLivePreview] `overlay` với đèn pin giả này).
  final FakeTorch? torch;

  @override
  bool get hasLivePreview => liveError != null || torch != null;

  @override
  bool get hasScanButton => liveError == null && torch == null;

  @override
  Widget buildLivePreview({
    required ValueChanged<String?> onCode,
    required Widget Function(BuildContext context, LivePreviewError error) onError,
    Widget Function(BuildContext context, LiveScannerTorch torch)? overlay,
  }) {
    final error = liveError;
    if (error != null) return Builder(builder: (context) => onError(context, error));
    final t = torch;
    if (t == null) return const SizedBox.shrink();
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF000000)),
        if (overlay != null) Builder(builder: (context) => overlay(context, t)),
      ],
    );
  }

  @override
  Future<String?> scanOnce() async => nextBarcode;

  @override
  Future<String?> detectFromImages(List<String> imagePaths) async {
    final code = nextBarcodeFromImage?.trim();
    return imagePaths.isEmpty || code == null || code.isEmpty ? null : code;
  }

  @override
  Future<void> dispose() async {}
}

/// Đèn pin giả cho test.
class FakeTorch extends ChangeNotifier implements LiveScannerTorch {
  FakeTorch({this.available = true});

  @override
  final bool available;

  @override
  bool on = false;

  @override
  Future<void> toggle() async {
    on = !on;
    notifyListeners();
  }
}

/// Khung camera thật: tự giữ bộ điều khiển chỉ nhận mã sản phẩm, dừng khi app vào nền và chạy lại khi trở lại, tắt
/// đèn khi đóng; chỉ nhận mã trong khung ngắm (đặc tả audit-ux-2026-12, mục E).
class _LiveScanner extends StatefulWidget {
  const _LiveScanner({required this.onCode, required this.onError, required this.hasCameraPermission, this.overlay});

  final ValueChanged<String?> onCode;
  final Future<bool> Function() hasCameraPermission;
  final Widget Function(BuildContext context, LivePreviewError error) onError;
  final Widget Function(BuildContext context, LiveScannerTorch torch)? overlay;

  @override
  State<_LiveScanner> createState() => _LiveScannerState();
}

class _LiveScannerState extends State<_LiveScanner> with WidgetsBindingObserver {
  final _controller = MobileScannerController(formats: productBarcodeFormats.toList());
  late final _torch = _ControllerTorch(_controller);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  bool _rechecking = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (recheckCameraOnResume(state, _controller.value)) unawaited(_startIfGranted());
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_controller.start().catchError((Object _) {}));
      case AppLifecycleState.inactive:
        unawaited(_controller.stop().catchError((Object _) {}));
      case AppLifecycleState.detached || AppLifecycleState.hidden || AppLifecycleState.paused:
        break;
    }
  }

  /// Chạy camera nếu máy đã cấp quyền. Không gọi `start()` khi chưa có quyền, vì `start()` hỏi lại quyền: hộp hỏi
  /// quyền sẽ hiện mỗi lần app quay lại.
  Future<void> _startIfGranted() async {
    if (_rechecking) return;
    _rechecking = true;
    try {
      if (!await widget.hasCameraPermission() || !mounted) return;
      await _controller.start();
    } on Object {
      // Camera vẫn không chạy: khung giữ lời báo lỗi như trước.
    } finally {
      _rechecking = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final overlay = widget.overlay;
      return MobileScanner(
        controller: _controller,
        scanWindow: liveScanFrame(constraints.biggest),
        onDetect: (capture) {
          final code = firstProductCode(capture.barcodes);
          if (code != null) widget.onCode(code);
        },
        errorBuilder: (context, error) => widget.onError(context, switch (error.errorCode) {
          MobileScannerErrorCode.permissionDenied => LivePreviewError.permissionDenied,
          MobileScannerErrorCode.unsupported => LivePreviewError.unsupported,
          _ => LivePreviewError.failed,
        }),
        overlayBuilder: overlay == null ? null : (context, _) => overlay(context, _torch),
      );
    },
  );
}

class _ControllerTorch implements LiveScannerTorch {
  _ControllerTorch(this._controller);

  final MobileScannerController _controller;

  @override
  bool get available => _controller.value.isRunning && _controller.value.torchState != TorchState.unavailable;

  @override
  bool get on => _controller.value.torchState == TorchState.on;

  @override
  Future<void> toggle() => _controller.toggleTorch();

  @override
  void addListener(VoidCallback listener) => _controller.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _controller.removeListener(listener);
}
