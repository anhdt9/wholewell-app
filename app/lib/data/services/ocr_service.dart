/// Chụp hoặc chọn ảnh nhãn và nhận dạng chữ trên máy (refactor-plan 3.2). Quét mã vạch: `BarcodeService`; AI
/// tách thành phần từ chữ OCR: `LabelAiService`.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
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

  /// Ảnh chụp bằng camera hệ thống còn lại sau khi Android đóng app lúc đang chụp (máy yếu); rỗng nếu không có.
  Future<List<String>> retrieveLostImages();

  /// Xóa tệp ảnh nhãn đã nhận (chỉ ảnh trong thư mục tạm của app).
  Future<void> deleteImages(Iterable<String> paths);

  /// Lúc mở app: xóa mọi ảnh nhãn tạm còn sót (app bị đóng giữa luồng thêm sản phẩm).
  Future<void> purgeTempImages();

  Future<void> dispose();
}

/// Cạnh dài tối đa của ảnh chọn bằng `image_picker`: đủ cho ML Kit đọc chữ, đỡ RAM và thời gian nén.
const double labelImageMaxSide = 2500;

/// Cài đặt thật dùng `google_mlkit_document_scanner` (làm phẳng nhãn cong) + `image_picker` + `google_mlkit_text_recognition`.
///
/// Ảnh nhãn không mã hóa, nên chỉ ở trong thư mục tạm riêng ([labelImageDirName] trong thư mục cache): ảnh nhận về được
/// chuyển vào đó, xóa khi bỏ ảnh, khi đóng luồng thêm sản phẩm và lúc mở app (rà soát Flutter 08/12/2026, mục 2).
class MlKitOcrService implements OcrService {
  final ImagePicker _picker;
  final Future<Directory> Function() _cacheDir;
  TextRecognizer? _recognizer;
  DocumentScanner? _scanner;

  MlKitOcrService({ImagePicker? picker, Future<Directory> Function() cacheDir = getTemporaryDirectory})
    : _picker = picker ?? ImagePicker(),
      _cacheDir = cacheDir;

  static const labelImageDirName = 'label_images';
  var _seq = 0;

  Future<Directory> _labelDir() async => Directory('${(await _cacheDir()).path}/$labelImageDirName');

  /// Chuyển ảnh plugin trả về vào thư mục tạm riêng; lỗi thì giữ đường dẫn cũ (vẫn đọc được chữ).
  Future<List<String>> _adopt(List<String> paths) async {
    if (paths.isEmpty) return paths;
    final Directory dir;
    try {
      dir = await (await _labelDir()).create(recursive: true);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      return paths;
    }
    final out = <String>[];
    for (final p in paths) {
      final src = File(p.startsWith('file://') ? Uri.parse(p).toFilePath() : p);
      final dest = '${dir.path}/${clock.now().microsecondsSinceEpoch}_${_seq++}.jpg';
      try {
        await src.rename(dest);
        out.add(dest);
      } on FileSystemException {
        try {
          await src.copy(dest);
          await src.delete();
          out.add(dest);
        } on Object catch (e, st) {
          ErrorReporter.report(e, st, source: 'ocr_service');
          out.add(p);
        }
      }
    }
    return out;
  }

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
        return OcrImagePickResult(paths: await _adopt(images));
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
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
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
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 95,
        maxWidth: labelImageMaxSide,
        maxHeight: labelImageMaxSide,
      );
      return OcrImagePickResult(paths: file == null ? const [] : await _adopt([file.path]));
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
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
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
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      // Nền tảng khác Android không cần mở cài đặt hệ thống qua kênh này.
    }
  }

  @override
  Future<List<String>> retrieveLostImages() async {
    try {
      final lost = await _picker.retrieveLostData();
      final files = lost.files ?? const <XFile>[];
      return files.isEmpty ? const [] : await _adopt([for (final f in files) f.path]);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      return const [];
    }
  }

  @override
  Future<void> deleteImages(Iterable<String> paths) async {
    final Directory dir;
    try {
      dir = await _labelDir();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      return;
    }
    for (final p in paths) {
      // Chỉ xóa ảnh trong thư mục tạm của app, không đụng tệp nơi khác.
      if (_norm(File(p).parent.absolute.path) != _norm(dir.absolute.path)) continue;
      try {
        await File(p).delete();
      } on FileSystemException {
        // Đã xóa rồi.
      }
    }
  }

  static String _norm(String path) => path.replaceAll(r'\', '/');

  @override
  Future<void> purgeTempImages() async {
    try {
      final dir = await _labelDir();
      if (dir.existsSync()) await dir.delete(recursive: true);
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      // Lần mở app sau dọn tiếp.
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

  /// Ảnh trả về ở lần [retrieveLostImages] tới (rồi xóa).
  List<String> lostImages = [];

  /// Các ảnh đã được yêu cầu xóa, theo thứ tự.
  final List<String> deleted = [];

  /// Số lần dọn ảnh tạm.
  int purgeCalls = 0;

  @override
  Future<List<String>> retrieveLostImages() async {
    final out = lostImages;
    lostImages = [];
    return out;
  }

  @override
  Future<void> deleteImages(Iterable<String> paths) async => deleted.addAll(paths);

  @override
  Future<void> purgeTempImages() async => purgeCalls++;

  @override
  Future<void> dispose() async {}
}
