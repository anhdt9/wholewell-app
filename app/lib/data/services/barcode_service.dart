/// Quét mã vạch sản phẩm (refactor-plan 3.2, PR 4b): khung camera quét trực tiếp, nút quét một lần (bản giả),
/// tìm mã trong ảnh chọn từ thư viện. Màn hình không import `mobile_scanner`; chỉ service này dùng plugin.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Khung camera không chạy được (chữ hiển thị do màn chọn, không dùng lời lỗi tiếng Anh của plugin).
enum LivePreviewError { permissionDenied, unsupported, failed }

abstract interface class BarcodeService {
  /// Có khung camera quét trực tiếp (Android, iOS).
  bool get hasLivePreview;

  /// Có nút "Quét mã vạch" quét một lần (bản giả cho test).
  bool get hasScanButton;

  /// Khung camera quét trực tiếp; [onCode] nhận mã thô (có thể null) mỗi lần camera thấy mã; [onError] dựng phần
  /// thay khung khi camera không chạy (vd. người dùng từ chối quyền).
  Widget buildLivePreview({
    required ValueChanged<String?> onCode,
    required Widget Function(BuildContext context, LivePreviewError error) onError,
  });

  /// Quét một lần; null khi người dùng bỏ hoặc không có mã.
  Future<String?> scanOnce();

  /// Mã vạch đầu tiên (đã bỏ khoảng trắng) tìm thấy trong các ảnh, hoặc null.
  Future<String?> detectFromImages(List<String> imagePaths);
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

/// Bản thật dùng `mobile_scanner`. Trên nền tảng không có camera quét thì không có khung, không có nút.
class MobileScannerBarcodeService implements BarcodeService {
  const MobileScannerBarcodeService();

  @override
  bool get hasLivePreview =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  bool get hasScanButton => false;

  @override
  Widget buildLivePreview({
    required ValueChanged<String?> onCode,
    required Widget Function(BuildContext context, LivePreviewError error) onError,
  }) => MobileScanner(
    onDetect: (capture) {
      final code = firstProductCode(capture.barcodes);
      if (code != null) onCode(code);
    },
    errorBuilder: (context, error) => onError(context, switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => LivePreviewError.permissionDenied,
      MobileScannerErrorCode.unsupported => LivePreviewError.unsupported,
      _ => LivePreviewError.failed,
    }),
  );

  @override
  Future<String?> scanOnce() async => null;

  @override
  Future<String?> detectFromImages(List<String> imagePaths) async {
    if (!hasLivePreview) return null;
    final ctrl = MobileScannerController();
    try {
      for (final p in imagePaths) {
        final capture = await ctrl.analyzeImage(p);
        final code = firstProductCode(capture?.barcodes ?? const []);
        if (code != null) return code;
      }
    } finally {
      await ctrl.dispose();
    }
    return null;
  }
}

/// Bản giả cho test: có nút "Quét mã vạch" trả [nextBarcode]; ảnh nào cũng trả [nextBarcodeFromImage]. Với
/// [liveError] thì thay nút bằng khung camera báo lỗi đó.
class FakeBarcodeService implements BarcodeService {
  FakeBarcodeService({this.nextBarcode, this.nextBarcodeFromImage, this.liveError});
  String? nextBarcode;
  String? nextBarcodeFromImage;
  final LivePreviewError? liveError;

  @override
  bool get hasLivePreview => liveError != null;

  @override
  bool get hasScanButton => liveError == null;

  @override
  Widget buildLivePreview({
    required ValueChanged<String?> onCode,
    required Widget Function(BuildContext context, LivePreviewError error) onError,
  }) {
    final error = liveError;
    return error == null ? const SizedBox.shrink() : Builder(builder: (context) => onError(context, error));
  }

  @override
  Future<String?> scanOnce() async => nextBarcode;

  @override
  Future<String?> detectFromImages(List<String> imagePaths) async {
    final code = nextBarcodeFromImage?.trim();
    return imagePaths.isEmpty || code == null || code.isEmpty ? null : code;
  }
}
