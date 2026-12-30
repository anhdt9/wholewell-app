/// Chụp hoặc chọn ảnh nhãn và nhận dạng chữ trên máy (refactor-plan 3.2). Quét mã vạch: `BarcodeService`.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:platform_bridge/platform_bridge.dart';

import '../../domain/label_ocr/dl_alpha_check.dart';
import '../../domain/label_ocr/label_row_region.dart';
import '../../domain/label_ocr/label_second_read.dart';
import '../../domain/label_ocr/label_table_builder.dart';
import '../../domain/label_ocr/ocr_page.dart';
import '../../platform/messages.g.dart';

class OcrImagePickResult {
  final List<String> paths;
  final bool permissionDenied;
  const OcrImagePickResult({this.paths = const [], this.permissionDenied = false});
}

class OcrLabelResult {
  /// Các hàng chữ theo thứ tự đọc (đã dựng bảng), đưa vào bộ đọc nhãn.
  final List<String> lines;

  /// Chữ kèm tọa độ của từng ảnh (đặc tả label-reading-accuracy, mục 1).
  final List<OcrPage> pages;

  /// Chỉ số trong [lines] của hàng mà bước dựng bảng không chắc lượng thuộc hàng nào.
  final Set<int> uncertainLines;

  /// Hàng trong [lines] lấy từ lần đọc thứ hai của một ảnh (`LabelSecondRead`) → hàng đầu tiên của ảnh đó.
  final Map<int, int> rereadLines;

  /// Vùng trên ảnh của từng hàng trong [lines] (cùng thứ tự; rỗng hay null khi không biết), để cắt dải ảnh hàng.
  final List<LabelRowRegion?> regions;

  /// Ảnh nhãn đã đọc (bytes của tệp), theo [LabelRowRegion.image]. Chỉ giữ trong bộ nhớ, không lưu.
  final List<Uint8List> images;
  final String? errorMessage;
  const OcrLabelResult({
    this.lines = const [],
    this.pages = const [],
    this.uncertainLines = const {},
    this.rereadLines = const {},
    this.regions = const [],
    this.images = const [],
    this.errorMessage,
  });

  /// Nối kết quả của nhiều ảnh theo thứ tự: dời chỉ số hàng không chắc và chỉ số ảnh của vùng hàng. Mọi ảnh lỗi thì trả
  /// lỗi của ảnh lỗi sau cùng.
  static OcrLabelResult combine(Iterable<OcrLabelResult> results) {
    final lines = <String>[];
    final pages = <OcrPage>[];
    final uncertain = <int>{};
    final reread = <int, int>{};
    final regions = <LabelRowRegion?>[];
    final images = <Uint8List>[];
    String? err;
    for (final res in results) {
      if (res.errorMessage != null) {
        err = res.errorMessage;
        continue;
      }
      uncertain.addAll([for (final i in res.uncertainLines) lines.length + i]);
      reread.addAll({for (final e in res.rereadLines.entries) lines.length + e.key: lines.length + e.value});
      for (var i = 0; i < res.lines.length; i++) {
        final r = i < res.regions.length ? res.regions[i] : null;
        regions.add(
          r == null || r.image >= res.images.length ? null : LabelRowRegion(images.length + r.image, r.box, r.angle),
        );
      }
      lines.addAll(res.lines);
      pages.addAll(res.pages);
      images.addAll(res.images);
    }
    if (lines.isEmpty && err != null) return OcrLabelResult(errorMessage: err);
    return OcrLabelResult(
      lines: lines,
      pages: pages,
      uncertainLines: uncertain,
      rereadLines: reread,
      regions: regions,
      images: images,
    );
  }
}

/// Chụp/chọn ảnh nhãn và nhận dạng chữ trên máy.
abstract interface class OcrService {
  Future<OcrImagePickResult> captureLabelImage();
  Future<OcrImagePickResult> pickLabelImageFromGallery();
  Future<OcrLabelResult> recognizeLabelFromImage(String imagePath);
  Future<void> openAppSettings();

  /// Ảnh chụp bằng camera hệ thống còn lại sau khi Android đóng app lúc đang chụp (máy yếu); rỗng nếu không có.
  Future<List<String>> retrieveLostImages();

  /// Xóa tệp ảnh nhãn đã nhận (chỉ ảnh trong thư mục tạm của app).
  Future<void> deleteImages(Iterable<String> paths);

  /// Lúc mở app: xóa mọi ảnh nhãn tạm còn sót (app bị đóng giữa luồng thêm sản phẩm).
  Future<void> purgeTempImages();

  Future<void> dispose();
}

/// Chữ ML Kit sang [OcrPage] (dòng, bốn góc, góc nghiêng, các từ).
OcrPage pageFromRecognizedText(RecognizedText recognized) => OcrPage([
  for (final block in recognized.blocks)
    for (final line in block.lines)
      if (line.text.trim().isNotEmpty)
        line.cornerPoints.length == 4
            ? OcrTextLine(
                text: line.text,
                corners: [for (final p in line.cornerPoints) OcrPoint(p.x.toDouble(), p.y.toDouble())],
                angle: line.angle ?? 0,
                words: [for (final e in line.elements) OcrWord(e.text, _box(e.boundingBox))],
              )
            : OcrTextLine.box(
                line.text,
                _box(line.boundingBox),
                words: [for (final e in line.elements) OcrWord(e.text, _box(e.boundingBox))],
              ),
]);

OcrBox _box(Rect r) => OcrBox(r.left, r.top, r.right, r.bottom);

/// Cạnh dài tối đa của ảnh chọn bằng `image_picker`: đủ cho ML Kit đọc chữ, đỡ RAM và thời gian nén.
const double labelImageMaxSide = 2500;

/// Lần đọc thứ hai trên vùng bảng: phóng để chữ trong bảng cao khoảng chừng này (điểm ảnh), tối đa 4 lần, cạnh dài ảnh
/// cắt không quá [secondReadMaxSide] (đỡ RAM). Đo trên bộ thử nhãn DSLD (14/12/2026).
const double secondReadTextHeight = 32;
const int secondReadMaxSide = 4096;

/// Cài đặt thật dùng `google_mlkit_document_scanner` (làm phẳng nhãn cong) + `image_picker` + `google_mlkit_text_recognition`.
///
/// Ảnh nhãn không mã hóa, nên chỉ ở trong thư mục tạm riêng ([labelImageDirName] trong thư mục cache): ảnh nhận về được
/// chuyển vào đó, xóa khi bỏ ảnh, khi đóng luồng thêm sản phẩm và lúc mở app (rà soát Flutter 08/12/2026, mục 2).
class MlKitOcrService implements OcrService {
  final ImagePicker _picker;
  final Future<Directory> Function() _cacheDir;
  final LabelImageHostApi _labelImage;
  TextRecognizer? _recognizer;
  DocumentScanner? _scanner;

  MlKitOcrService({
    ImagePicker? picker,
    Future<Directory> Function() cacheDir = getTemporaryDirectory,
    LabelImageHostApi? labelImage,
  }) : _picker = picker ?? ImagePicker(),
       _cacheDir = cacheDir,
       _labelImage = labelImage ?? LabelImageHostApi();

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
      final page = await _read(rec, imagePath);
      final rows = LabelTableBuilder.build(page);
      final angle = LabelTableBuilder.angleOf(page);
      // Ảnh cho dải ảnh hàng; không đọc được tệp thì chỉ mất dải ảnh, chữ vẫn dùng.
      Uint8List? bytes;
      try {
        bytes = await File(imagePath).readAsBytes();
      } on Object catch (e, st) {
        ErrorReporter.report(e, st, source: 'ocr_service');
      }
      final second = await _secondRead(rec, imagePath, page);
      final rows2 = second == null ? const <LabelRow>[] : LabelTableBuilder.build(second.page);
      final angle2 = second == null ? 0.0 : LabelTableBuilder.angleOf(second.page);
      final merged = LabelSecondRead.merge(
        [for (final r in rows) r.text],
        {
          for (final (i, r) in rows.indexed)
            if (r.uncertain) i,
        },
        [for (final r in rows2) r.text],
        {
          for (final (i, r) in rows2.indexed)
            if (r.uncertain) i,
        },
      );
      final images = [?bytes, ?second?.bytes];
      final secondImage = bytes == null ? 0 : 1;
      return OcrLabelResult(
        lines: merged.lines,
        pages: [page, ?second?.page],
        uncertainLines: merged.uncertainLines,
        rereadLines: merged.rereadLines,
        regions: images.isEmpty
            ? const []
            : [
                for (final (pass, j) in merged.sources)
                  pass == 0
                      ? (bytes == null ? null : LabelRowRegion(0, rows[j].box, angle))
                      : LabelRowRegion(secondImage, rows2[j].box, angle2),
              ],
        images: images,
      );
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      return const OcrLabelResult(errorMessage: 'Không đọc được chữ rõ trên ảnh. Hãy chụp lại hoặc nhập tay.');
    }
  }

  Future<OcrPage> _read(TextRecognizer rec, String imagePath) async =>
      _checkDlAlpha(imagePath, pageFromRecognizedText(await rec.processImage(InputImage.fromFilePath(imagePath))));

  /// Đọc lại vùng bảng đã cắt riêng, phóng khi chữ nhỏ (xem `LabelSecondRead`). Null khi không cần hay không làm được.
  Future<({OcrPage page, Uint8List bytes})?> _secondRead(TextRecognizer rec, String imagePath, OcrPage page) async {
    final region = LabelTableBuilder.tableRegion(page);
    if (region == null || region.textHeight <= 0) return null;
    final scale = (secondReadTextHeight / region.textHeight).clamp(1.0, 4.0);
    return _withCrop(
      imagePath,
      region.box,
      scale,
      (file) async => (page: await _read(rec, file.path), bytes: await file.readAsBytes()),
    );
  }

  /// Nhìn lại trên ảnh từng chỗ đọc ra "d-alpha": ML Kit hay bỏ mất chữ "l" của "dl-alpha" (xem [DlAlphaCheck]).
  Future<OcrPage> _checkDlAlpha(String imagePath, OcrPage page) async => DlAlphaCheck.apply(page, [
    for (final m in DlAlphaCheck.find(page))
      (
        m,
        await _withCrop(imagePath, m.crop, DlAlphaCheck.readHeight / m.textHeight, (file) async {
              final (gray, width, height) = await _grayscale(await file.readAsBytes());
              return DlAlphaCheck.read(gray, width, height, angle: m.angle, capital: m.capital);
            }) ??
            AlphaPrefix.unclear,
      ),
  ]);

  static Future<(Uint8List, int, int)> _grayscale(Uint8List jpeg) async {
    final codec = await ui.instantiateImageCodec(jpeg);
    final image = (await codec.getNextFrame()).image;
    try {
      final rgba = Uint8List.sublistView((await image.toByteData())!);
      final gray = Uint8List(image.width * image.height);
      for (var i = 0; i < gray.length; i++) {
        gray[i] = (rgba[4 * i] * 299 + rgba[4 * i + 1] * 587 + rgba[4 * i + 2] * 114) ~/ 1000;
      }
      return (gray, image.width, image.height);
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  /// Cắt [box] của ảnh, phóng [scale] lần, đưa tệp tạm cho [use] rồi xóa. Null khi không cắt được hay có lỗi: lần đọc đầu
  /// vẫn dùng được.
  Future<T?> _withCrop<T>(String imagePath, OcrBox box, double scale, Future<T> Function(File file) use) async {
    File? out;
    try {
      final dir = await (await _labelDir()).create(recursive: true);
      out = File('${dir.path}/${clock.now().microsecondsSinceEpoch}_${_seq++}_cat.jpg');
      final ok = await _labelImage.cropForOcr(
        imagePath,
        box.left,
        box.top,
        box.right,
        box.bottom,
        scale,
        secondReadMaxSide,
        out.path,
      );
      return ok ? await use(out) : null;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'ocr_service');
      return null;
    } finally {
      try {
        if (out != null && out.existsSync()) await out.delete();
      } on FileSystemException {
        // Dọn lúc mở app sau (thư mục tạm của ảnh nhãn).
      }
    }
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

  /// Chờ trước khi trả kết quả của một ảnh (test tiến độ đọc nhiều ảnh); null: trả ngay.
  Future<void> Function(String imagePath)? beforeRecognize;

  /// Các ảnh đã đọc, theo thứ tự.
  final List<String> recognized = [];

  @override
  Future<OcrLabelResult> recognizeLabelFromImage(String imagePath) async {
    recognized.add(imagePath);
    await beforeRecognize?.call(imagePath);
    return resultsByPath[imagePath] ?? nextOcrResult;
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
