/// Chụp hoặc chọn ảnh nhãn và nhận dạng chữ trên máy (refactor-plan 3.2). Quét mã vạch: `BarcodeService`; AI
/// tách thành phần từ chữ OCR: `LabelAiService`.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:platform_bridge/platform_bridge.dart';

class OcrImagePickResult {
  final List<String> paths;
  final bool permissionDenied;
  const OcrImagePickResult({this.paths = const [], this.permissionDenied = false});

  String? get path => paths.isEmpty ? null : paths.first;
}

class OcrLabelResult {
  final List<String> lines;
  final String? errorMessage;
  const OcrLabelResult({this.lines = const [], this.errorMessage});
}

/// Chụp/chọn ảnh nhãn và nhận dạng chữ trên máy.
abstract interface class OcrService {
  Future<OcrImagePickResult> captureLabelImage();
  Future<OcrImagePickResult> pickLabelImageFromGallery();
  Future<OcrLabelResult> recognizeLabelFromImage(String imagePath);
  Future<OcrLabelResult> recognizeLabelFromImages(List<String> imagePaths);
  Future<void> openAppSettings();
  Future<void> dispose();
}

/// Cài đặt thật dùng `google_mlkit_document_scanner` (làm phẳng nhãn cong) + `image_picker` + `google_mlkit_text_recognition`.
class MlKitOcrService implements OcrService {
  final ImagePicker _picker;
  TextRecognizer? _recognizer;
  DocumentScanner? _scanner;

  MlKitOcrService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  @override
  Future<OcrImagePickResult> captureLabelImage() async {
    try {
      _scanner ??= DocumentScanner(
        options: DocumentScannerOptions(
          documentFormats: const {DocumentFormat.jpeg},
          mode: ScannerMode.full,
          pageLimit: 4,
          isGalleryImport: true,
        ),
      );
      final result = await _scanner!.scanDocument();
      final images = result.images ?? const <String>[];
      if (images.isNotEmpty) {
        return OcrImagePickResult(paths: images);
      }
      return const OcrImagePickResult();
    } on PlatformException catch (e) {
      if (e.code == 'camera_access_denied') {
        return const OcrImagePickResult(permissionDenied: true);
      }
      // Người dùng đóng trình chụp (plugin báo lỗi "Operation cancelled"): không mở thêm camera hệ thống.
      if (_scannerClosedByUser(e)) return const OcrImagePickResult();
      // Fallback sang ImagePicker nếu máy không mở được DocumentScanner.
      return _pick(ImageSource.camera);
    } on Object {
      return _pick(ImageSource.camera);
    }
  }

  /// DocumentScanner trả `PlatformException(code: 'DocumentScanner')` cả khi người dùng huỷ lẫn khi lỗi sau lúc đã mở
  /// màn chụp; chỉ "Failed to start…" / "Invalid options" mới là không mở được màn chụp.
  static bool _scannerClosedByUser(PlatformException e) =>
      e.code == 'DocumentScanner' && (e.message == 'Operation cancelled' || e.message == 'Unknown Error');

  @override
  Future<OcrImagePickResult> pickLabelImageFromGallery() => _pick(ImageSource.gallery);

  Future<OcrImagePickResult> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 95);
      return OcrImagePickResult(paths: file == null ? const [] : [file.path]);
    } on PlatformException catch (e) {
      if (e.code == 'camera_access_denied' || e.code == 'photo_access_denied') {
        return const OcrImagePickResult(permissionDenied: true);
      }
      return const OcrImagePickResult();
    }
  }

  @override
  Future<OcrLabelResult> recognizeLabelFromImage(String imagePath) async {
    try {
      final rec = _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
      final input = InputImage.fromFilePath(imagePath);
      final recognized = await rec.processImage(input);

      // Nhóm các TextLine theo hàng ngang (Y) để ghép cột trái (tên chất) + cột phải (số lượng).
      final allLines = <TextLine>[
        for (final block in recognized.blocks)
          for (final line in block.lines)
            if (line.text.trim().isNotEmpty) line,
      ];
      if (allLines.isEmpty) return const OcrLabelResult(lines: []);

      allLines.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));
      final rows = <List<TextLine>>[];
      for (final line in allLines) {
        final cy = line.boundingBox.center.dy;
        final h = math.max(10.0, line.boundingBox.height);
        List<TextLine>? targetRow;
        for (final row in rows) {
          final ref = row.first;
          final refCy = ref.boundingBox.center.dy;
          final refH = math.max(10.0, ref.boundingBox.height);
          if ((cy - refCy).abs() <= math.min(h, refH) * 0.65) {
            targetRow = row;
            break;
          }
        }
        if (targetRow != null) {
          targetRow.add(line);
        } else {
          rows.add([line]);
        }
      }

      final merged = <String>[];
      for (final row in rows) {
        row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
        merged.add(row.map((l) => l.text.trim()).join(' '));
      }
      return OcrLabelResult(lines: merged);
    } on Object {
      return const OcrLabelResult(errorMessage: 'Không đọc được chữ rõ trên ảnh. Hãy chụp lại hoặc nhập tay.');
    }
  }

  @override
  Future<OcrLabelResult> recognizeLabelFromImages(List<String> imagePaths) async {
    final all = <String>[];
    String? err;
    for (final path in imagePaths) {
      final res = await recognizeLabelFromImage(path);
      if (res.errorMessage != null) {
        err = res.errorMessage;
      } else {
        all.addAll(res.lines);
      }
    }
    if (all.isEmpty && err != null) {
      return OcrLabelResult(errorMessage: err);
    }
    return OcrLabelResult(lines: all);
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await SystemSettingsApi().openAppSettings();
    } on Object {
      // Nền tảng khác Android không cần mở cài đặt hệ thống qua kênh này.
    }
  }

  @override
  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
    await _scanner?.close();
    _scanner = null;
  }
}

/// Bản giả dùng cho unit/widget test.
class FakeOcrService implements OcrService {
  OcrImagePickResult nextCaptureResult;
  OcrImagePickResult nextGalleryResult;
  OcrLabelResult nextOcrResult;
  final Map<String, OcrLabelResult> resultsByPath;

  FakeOcrService({
    this.nextCaptureResult = const OcrImagePickResult(paths: ['/fake/camera.jpg']),
    this.nextGalleryResult = const OcrImagePickResult(paths: ['/fake/gallery.jpg']),
    this.nextOcrResult = const OcrLabelResult(),
    this.resultsByPath = const {},
  });

  @override
  Future<OcrImagePickResult> captureLabelImage() async => nextCaptureResult;

  @override
  Future<OcrImagePickResult> pickLabelImageFromGallery() async => nextGalleryResult;

  @override
  Future<OcrLabelResult> recognizeLabelFromImage(String imagePath) async => resultsByPath[imagePath] ?? nextOcrResult;

  @override
  Future<OcrLabelResult> recognizeLabelFromImages(List<String> imagePaths) async {
    final all = <String>[];
    String? err;
    for (final p in imagePaths) {
      final res = await recognizeLabelFromImage(p);
      if (res.errorMessage != null) {
        err = res.errorMessage;
      } else {
        all.addAll(res.lines);
      }
    }
    if (all.isEmpty && err != null) return OcrLabelResult(errorMessage: err);
    return OcrLabelResult(lines: all);
  }

  /// Số lần mở cài đặt của app.
  int openSettingsCalls = 0;

  @override
  Future<void> openAppSettings() async => openSettingsCalls++;

  @override
  Future<void> dispose() async {}
}
