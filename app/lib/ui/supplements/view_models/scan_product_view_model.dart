/// ViewModel của màn Thêm sản phẩm (PR 6.7c): quét mã vạch (tìm sản phẩm đã lưu, rồi thư viện nhãn DSLD), chụp hoặc
/// chọn ảnh nhãn, đọc chữ trên máy và tách thành phần; tạo ViewModel cho màn Xác nhận thành phần và Thông tin sản phẩm.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/dsld_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/supplement_repository.dart';
import '../../../data/services/barcode_service.dart';
import '../../../domain/dsld_ingredient_mapper.dart';
import '../../../domain/supplement_label_parser.dart';
import '../../../data/services/ocr_service.dart';
import 'confirm_ingredients_view_model.dart';
import 'dsld_search_view_model.dart';
import 'product_info_view_model.dart';

export '../../../data/services/barcode_service.dart' show LivePreviewError, LiveScannerTorch, liveScanFrame;
export '../../../data/repositories/dsld_repository.dart' show DsldProductDetail;

/// Kết quả tra mã vạch.
sealed class BarcodeLookup {
  const BarcodeLookup();
}

/// Sản phẩm đã lưu có mã này.
final class SavedProductFound extends BarcodeLookup {
  const SavedProductFound(this.product);
  final Product product;
}

/// Thư viện nhãn có một hoặc nhiều phiên bản cho mã này.
final class DsldMatchesFound extends BarcodeLookup {
  const DsldMatchesFound(this.matches);
  final List<DsldProductDetail> matches;
}

/// Không có ở đâu: giữ mã để lưu cùng sản phẩm chụp nhãn hoặc nhập tay.
final class BarcodeNotFound extends BarcodeLookup {
  const BarcodeNotFound();
}

/// Dòng trạng thái dưới các nút.
enum ScanStatus {
  notInLibrary,
  lookupFailed,
  cameraDenied,
  photosDenied,
  imagesAdded,
  pickFailed,
  reading,
  ocrError,
  readFailed,
}

class ScanProductViewModel extends ChangeNotifier {
  ScanProductViewModel({
    required SupplementRepository supplements,
    required DsldRepository dsld,
    required SettingsRepository settings,
    required OcrService ocr,
    required BarcodeService barcode,
    required this.pack,
  }) : _supplements = supplements,
       _dsld = dsld,
       _settings = settings,
       _ocr = ocr,
       _barcode = barcode {
    _dsld.addListener(notifyListeners);
    unawaited(_restoreLostImages());
  }

  /// Ảnh chụp bị mất khi Android đóng app lúc đang mở camera: mở lại Thêm sản phẩm thì ảnh có lại trong danh sách.
  Future<void> _restoreLostImages() async {
    final lost = await _ocr.retrieveLostImages();
    if (lost.isEmpty) return;
    if (_disposed) {
      await _ocr.deleteImages(lost);
      return;
    }
    _set(() {
      _imagePaths.addAll(lost);
      _addedCount = lost.length;
      _status = ScanStatus.imagesAdded;
    });
  }

  final SupplementRepository _supplements;
  final DsldRepository _dsld;
  final SettingsRepository _settings;
  final OcrService _ocr;
  final BarcodeService _barcode;
  final ReferencePack pack;

  final List<String> _imagePaths = [];
  String? _heldBarcode;
  ScanStatus? _status;
  String? _ocrError;
  int _addedCount = 0;
  bool _busy = false;
  bool _cameraDenied = false;
  bool _scannerPaused = false;
  String? _lastLiveCode;
  bool _disposed = false;

  List<String> get imagePaths => List.unmodifiable(_imagePaths);

  /// Mã vạch đã quét mà chưa có ở đâu (lưu cùng sản phẩm mới).
  String? get barcode => _heldBarcode;
  ScanStatus? get status => _status;

  /// Lời báo của bộ đọc chữ khi [status] là [ScanStatus.ocrError].
  String? get ocrError => _ocrError;

  /// Số ảnh vừa thêm khi [status] là [ScanStatus.imagesAdded].
  int get addedCount => _addedCount;
  bool get busy => _busy;
  bool get cameraDenied => _cameraDenied;

  /// Vừa bị từ chối quyền máy ảnh hay quyền xem ảnh: có nút Mở cài đặt.
  bool get permissionDenied => _cameraDenied || _status == ScanStatus.photosDenied;

  /// Khung camera tạm tắt để nhả camera cho màn chụp nhãn.
  bool get scannerPaused => _scannerPaused;
  bool get hasScanButton => _barcode.hasScanButton;
  bool get hasLivePreview => _barcode.hasLivePreview;
  bool get dsldAvailable => _dsld.available;
  bool get dsldPreparing => _dsld.preparing;
  bool get dsldBroken => _dsld.broken;

  void _set(void Function() change) {
    change();
    if (!_disposed) notifyListeners();
  }

  /// Camera báo mã nhiều lần mỗi giây khi mã còn trong khung. Chỉ nhận mã khi màn quét đang ở trên cùng, không bận,
  /// chưa giữ mã nào, và không phải mã vừa mở (để bấm quay lại mà máy còn hướng vào mã thì không mở lại). Trả về mã đã
  /// cắt khoảng trắng, hoặc null nếu bỏ qua.
  static String? acceptLiveCode({
    required String? code,
    required bool routeIsCurrent,
    required bool busy,
    required String? heldBarcode,
    required String? lastHandledCode,
  }) {
    if (!routeIsCurrent || busy || heldBarcode != null) return null;
    final trimmed = code?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == lastHandledCode) return null;
    return trimmed;
  }

  /// Mã từ khung camera; null khi bỏ qua (xem [acceptLiveCode]).
  String? takeLiveCode(String? raw, {required bool routeIsCurrent}) {
    final code = acceptLiveCode(
      code: raw,
      routeIsCurrent: routeIsCurrent,
      busy: _busy,
      heldBarcode: _heldBarcode,
      lastHandledCode: _lastLiveCode,
    );
    if (code != null) _lastLiveCode = code;
    return code;
  }

  /// Bỏ mã vừa quét mà không có trong dữ liệu để quét mã khác ngay (đặc tả ui-batch-3, mục A). Vẫn bỏ qua đúng mã vừa
  /// quét khi camera còn hướng vào nó.
  void rescan() {
    if (_heldBarcode == null) return;
    _set(() {
      _heldBarcode = null;
      if (_status == ScanStatus.notInLibrary) _status = null;
    });
  }

  /// Quét một lần (bản giả cho test); null khi không có mã hoặc đang bận.
  Future<BarcodeLookup?> scanOnce() async {
    final code = await _barcode.scanOnce();
    return code == null ? null : lookupBarcode(code);
  }

  /// Tra mã: sản phẩm đã lưu trước, rồi thư viện nhãn. null khi đang bận, mã rỗng hoặc tra lỗi.
  Future<BarcodeLookup?> lookupBarcode(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || _busy) return null;
    // Câu báo của lần trước (mã không có, tra lỗi) không còn đúng trong lúc tra mã mới.
    _set(() {
      _busy = true;
      _status = null;
    });
    try {
      final saved = await _supplements.productByBarcode(trimmed);
      if (saved is Err<Product?>) return _lookupFailed();
      final product = (saved as Ok<Product?>).value;
      if (product != null) return SavedProductFound(product);
      // Thư viện nhãn đang chuẩn bị (lần đầu sau khi cài hay xóa dữ liệu): chờ xong rồi mới tra, để không báo nhầm
      // "chưa có trong thư viện" và giữ mã đó (camera sẽ bỏ qua khi quét lại).
      await _waitForDsld();
      if (_disposed) return null;
      if (_dsld.available) {
        final matches = await _dsld.matchesByBarcode(trimmed);
        if (matches.isNotEmpty) return DsldMatchesFound(matches);
      }
      _set(() {
        _heldBarcode = trimmed;
        _status = ScanStatus.notInLibrary;
      });
      return const BarcodeNotFound();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'scan_product_view_model');
      return _lookupFailed();
    } finally {
      _set(() => _busy = false);
    }
  }

  /// Xong ngay khi thư viện nhãn không đang chuẩn bị; còn lại xong khi chuẩn bị xong (mở được hay hỏng).
  Future<void> _waitForDsld() async {
    if (!_dsld.preparing) return;
    final done = Completer<void>();
    void check() {
      if (!_dsld.preparing && !done.isCompleted) done.complete();
    }

    _dsld.addListener(check);
    try {
      await done.future;
    } finally {
      _dsld.removeListener(check);
    }
  }

  BarcodeLookup? _lookupFailed() {
    _set(() {
      _lastLiveCode = null; // cho camera thử lại mã này
      _status = ScanStatus.lookupFailed;
    });
    return null;
  }

  /// Chụp ([fromCamera]) hoặc chọn ảnh nhãn. Ảnh chọn từ thư viện có mã vạch (khi chưa giữ mã nào) thì tra mã đó và
  /// trả kết quả tra; còn lại trả null.
  Future<BarcodeLookup?> addImage({required bool fromCamera}) async {
    if (_busy) return null;
    _set(() {
      _busy = true;
      _scannerPaused = true;
      _status = null;
    });
    // Kết quả tra sẽ mở màn hoặc bảng: giữ camera tạm dừng tới khi màn gọi [resumeScanner] (rà soát P1-3).
    var keepPaused = false;
    try {
      // Nhả camera của khung quét mã vạch trước khi mở DocumentScanner / ImagePicker.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (_disposed) return null;
      final picked = fromCamera ? await _ocr.captureLabelImage() : await _ocr.pickLabelImageFromGallery();
      if (_disposed) {
        unawaited(_ocr.deleteImages(picked.paths));
        return null;
      }
      if (picked.permissionDenied) {
        _set(() {
          _cameraDenied = fromCamera;
          _status = fromCamera ? ScanStatus.cameraDenied : ScanStatus.photosDenied;
        });
        return null;
      }
      if (picked.paths.isEmpty) return null;
      if (!fromCamera && _heldBarcode == null) {
        final detected = await _barcode.detectFromImages(picked.paths);
        if (_disposed) {
          unawaited(_ocr.deleteImages(picked.paths));
          return null;
        }
        if (detected != null) {
          // Không báo thay đổi ở đây: [lookupBarcode] báo ngay khi bắt đầu tra. Camera vẫn tạm dừng trong lúc tra.
          _cameraDenied = false;
          _imagePaths.addAll(picked.paths);
          _busy = false;
          final found = await lookupBarcode(detected);
          keepPaused = found is SavedProductFound || found is DsldMatchesFound;
          return found;
        }
      }
      _set(() {
        _cameraDenied = false;
        _imagePaths.addAll(picked.paths);
        _addedCount = picked.paths.length;
        _status = ScanStatus.imagesAdded;
      });
      return null;
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'scan_product_view_model');
      _set(() => _status = ScanStatus.pickFailed);
      return null;
    } finally {
      _set(() {
        _busy = false;
        if (!keepPaused) _scannerPaused = false;
      });
    }
  }

  /// Bật lại khung quét mã vạch sau khi màn hoặc bảng mở từ kết quả của [addImage] đã đóng.
  void resumeScanner() {
    if (_scannerPaused && !_busy) _set(() => _scannerPaused = false);
  }

  /// Vừa quay lại từ cài đặt của máy: bỏ trạng thái bị từ chối quyền để thử lại.
  void clearPermissionDenied() {
    if (!permissionDenied) return;
    _set(() {
      _cameraDenied = false;
      if (_status == ScanStatus.cameraDenied || _status == ScanStatus.photosDenied) _status = null;
    });
  }

  /// Bỏ một ảnh và xóa tệp ảnh (ảnh nhãn không mã hóa, không giữ lại; rà soát Flutter 08/12/2026, mục 2).
  void removeImage(int index) {
    final path = _imagePaths[index];
    _set(() {
      _imagePaths.removeAt(index);
      // Câu "Đã thêm n ảnh (tổng m)" không còn đúng số.
      if (_status == ScanStatus.imagesAdded) _status = null;
    });
    unawaited(_ocr.deleteImages([path]));
  }

  List<LabelRowRegion?> _rowRegions = const [];
  List<Uint8List> _labelImages = const [];

  /// Vùng trên ảnh của từng hàng OCR của lần đọc ảnh gần nhất ([analyzeImages]), để cắt dải ảnh hàng.
  List<LabelRowRegion?> get rowRegions => _rowRegions;

  /// Ảnh nhãn (bytes) của lần đọc ảnh gần nhất. Chỉ trong bộ nhớ, bỏ khi đóng luồng thêm sản phẩm.
  List<Uint8List> get labelImages => _labelImages;

  int _readingImage = 0;
  int _readingTotal = 0;

  /// Ảnh đang đọc, đếm từ 1 (đặc tả label-read-progress); 0 khi không đọc.
  int get readingImage => _readingImage;

  /// Số ảnh của lần đọc đang chạy; 0 khi không đọc.
  int get readingTotal => _readingTotal;

  /// Đọc chữ trên mọi ảnh (lần lượt, báo ảnh đang đọc) và tách thành phần; null khi không đọc được (xem [status]).
  Future<ParsedLabelPackage?> analyzeImages() async {
    if (_busy || _imagePaths.isEmpty) return null;
    final paths = List.of(_imagePaths);
    _set(() {
      _busy = true;
      _status = ScanStatus.reading;
      _readingTotal = paths.length;
    });
    try {
      final results = <OcrLabelResult>[];
      for (final (i, path) in paths.indexed) {
        // Màn đã đóng: không đọc ảnh kế tiếp.
        if (_disposed) return null;
        _set(() => _readingImage = i + 1);
        results.add(await _ocr.recognizeLabelFromImage(path));
      }
      if (_disposed) return null;
      final ocr = OcrLabelResult.combine(results);
      if (ocr.errorMessage != null && ocr.lines.isEmpty) {
        _set(() {
          _ocrError = ocr.errorMessage;
          _status = ScanStatus.ocrError;
        });
        return null;
      }
      _rowRegions = ocr.regions;
      _labelImages = ocr.images;
      // Đọc xong thì bỏ câu "Đang đọc…": Quay lại từ màn Xác nhận vẫn thấy màn này.
      _status = null;
      return SupplementLabelParser.parsePackage(
        ocr.lines,
        uncertainRows: ocr.uncertainLines,
        rereadRows: ocr.rereadLines,
      );
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'scan_product_view_model');
      _set(() => _status = ScanStatus.readFailed);
      return null;
    } finally {
      _set(() {
        _busy = false;
        _readingImage = 0;
        _readingTotal = 0;
      });
    }
  }

  Future<void> openAppSettings() => _ocr.openAppSettings();

  /// Chuyển sản phẩm DSLD thành dòng thành phần, tên, đơn vị gợi ý.
  DsldMappedProduct mapDsld(DsldProductDetail detail) => DsldIngredientMapper.mapProduct(detail, pack);

  /// Màn Tìm trong thư viện nhãn. Bên gọi hủy ViewModel khi màn đóng.
  DsldSearchViewModel createDsldSearch() => DsldSearchViewModel(dsld: _dsld);

  /// Màn Xác nhận thành phần. Bên gọi hủy ViewModel khi màn đóng.
  ConfirmIngredientsViewModel createConfirm(
    List<EditableIngredient> lines, {
    List<String> rawOcrLines = const [],
    List<UnrecognizedRow> unrecognized = const [],
    List<UncountedIngredient> uncounted = const [],
    List<LabelRowRegion?> rowRegions = const [],
    List<Uint8List> labelImages = const [],
    bool fromDsld = false,
  }) => ConfirmIngredientsViewModel(
    settings: _settings,
    pack: pack,
    initialLines: lines,
    rawOcrLines: rawOcrLines,
    unrecognized: unrecognized,
    uncounted: uncounted,
    rowRegions: rowRegions,
    labelImages: labelImages,
    fromDsld: fromDsld,
  );

  /// Màn Thông tin sản phẩm cho sản phẩm mới với [ingredients] đã xác nhận. Bên gọi hủy ViewModel khi màn đóng.
  ProductInfoViewModel createProductInfo(
    List<IngredientDraft> ingredients, {
    String? barcode,
    String? name,
    double? boxRemaining,
    double? unitsPerServing,
    CountUnit? countUnit,
    bool servingNeedsInput = false,
  }) => ProductInfoViewModel(
    supplements: _supplements,
    dsld: _dsld,
    ingredients: ingredients,
    initialBarcode: barcode,
    initialName: name,
    initialBoxRemaining: boxRemaining,
    initialUnitsPerServing: unitsPerServing,
    initialCountUnit: countUnit,
    servingNeedsInput: servingNeedsInput,
  );

  @override
  void dispose() {
    _disposed = true;
    _dsld.removeListener(notifyListeners);
    // Đóng luồng thêm sản phẩm (lưu xong hoặc hủy): xóa mọi ảnh nhãn đã chụp, chọn.
    if (_imagePaths.isNotEmpty) unawaited(_ocr.deleteImages(List.of(_imagePaths)));
    _imagePaths.clear();
    _labelImages = const [];
    super.dispose();
  }
}
