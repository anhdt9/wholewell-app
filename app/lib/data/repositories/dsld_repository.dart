/// Thư viện nhãn bổ sung NIH DSLD (chỉ đọc) (PR 6.7a–6.7c).
///
/// Bản thật `LibraryDsldRepository` (PR 6.9b) đọc thư viện mà `DsldLibraryService` đã mở.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/foundation.dart';

import '../services/dsld_library_service.dart';

export 'package:dsld_library/dsld_library.dart' show DsldBrandMatch, DsldProductDetail, DsldProductSummary;

/// Báo người nghe khi thư viện mở xong hoặc hỏng.
abstract interface class DsldRepository implements Listenable {
  /// Thư viện đã mở xong, tìm được.
  bool get available;

  /// Đang chuẩn bị thư viện (lần đầu).
  bool get preparing;

  /// Thư viện hỏng (tệp sai mã băm): chỉ còn chụp nhãn.
  bool get broken;

  /// Mọi bản ghi có mã vạch [barcode] (một mã có thể có nhiều phiên bản nhãn); rỗng khi thư viện chưa mở.
  Future<List<DsldProductDetail>> matchesByBarcode(String barcode);

  /// Sản phẩm trong thư viện có mã vạch [barcode]; null khi không có hoặc thư viện chưa mở.
  Future<DsldProductDetail?> findByBarcode(String barcode);

  /// Tìm theo tên sản phẩm hoặc tên hãng; rỗng khi thư viện chưa mở.
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30});

  /// Chi tiết sản phẩm [dsldId]; null khi không có hoặc thư viện chưa mở.
  Future<DsldProductDetail?> detail(int dsldId);

  /// Tên hãng khớp chữ đã gõ (đặc tả brand-suggest); rỗng khi thư viện chưa mở.
  Future<List<DsldBrandMatch>> searchBrands(String query, {int limit = 6});
}

class LibraryDsldRepository implements DsldRepository {
  LibraryDsldRepository(this._service);

  final DsldLibraryService _service;

  @override
  void addListener(VoidCallback listener) => _service.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _service.removeListener(listener);

  @override
  bool get available => _service.library != null;

  @override
  bool get preparing => _service.preparing;

  @override
  bool get broken => _service.broken;

  @override
  Future<List<DsldProductDetail>> matchesByBarcode(String barcode) async =>
      await _service.library?.findByBarcode(barcode) ?? const [];

  @override
  Future<DsldProductDetail?> findByBarcode(String barcode) async =>
      (await _service.library?.findByBarcode(barcode))?.firstOrNull;

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) async =>
      await _service.library?.searchByName(query, limit: limit) ?? const [];

  @override
  Future<DsldProductDetail?> detail(int dsldId) async => _service.library?.getDetail(dsldId);

  @override
  Future<List<DsldBrandMatch>> searchBrands(String query, {int limit = 6}) async =>
      await _service.library?.searchBrands(query, limit: limit) ?? const [];
}
