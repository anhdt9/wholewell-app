/// Bản giả của `DsldRepository` (refactor-plan 3.6): sản phẩm trong bộ nhớ theo mã vạch và mã DSLD.
library;

import 'package:dsld_library/dsld_library.dart' show DsldBrandIndex;
import 'package:flutter/foundation.dart';
import 'package:wholewell/data/repositories/dsld_repository.dart';

class FakeDsldRepository extends ChangeNotifier implements DsldRepository {
  FakeDsldRepository([Map<String, DsldProductDetail>? byBarcode]) : byBarcode = byBarcode ?? {};

  final Map<String, DsldProductDetail> byBarcode;

  /// Kết quả tìm theo tên (mọi câu tìm).
  List<DsldProductSummary> searchResults = const [];

  /// Chi tiết theo mã DSLD.
  final details = <int, DsldProductDetail>{};

  /// Câu tìm đã nhận, theo thứ tự.
  final queries = <String>[];

  @override
  bool available = true;

  @override
  bool preparing = false;

  @override
  bool broken = false;

  /// Thư viện chuẩn bị xong: mở được, hoặc hỏng khi [failed].
  void finishPreparing({bool failed = false}) {
    preparing = false;
    available = !failed;
    broken = failed;
    notifyListeners();
  }

  /// Mọi phiên bản nhãn theo mã vạch (mặc định: bản trong [byBarcode]).
  final versions = <String, List<DsldProductDetail>>{};

  @override
  Future<List<DsldProductDetail>> matchesByBarcode(String barcode) async => versions[barcode] ?? [?byBarcode[barcode]];

  @override
  Future<DsldProductDetail?> findByBarcode(String barcode) async => byBarcode[barcode];

  /// Lỗi ném ra khi tìm theo tên (đọc thư viện lỗi giữa chừng); null là tìm bình thường.
  Exception? searchError;

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) async {
    queries.add(query);
    if (searchError case final e?) throw e;
    return searchResults;
  }

  @override
  Future<DsldProductDetail?> detail(int dsldId) async => details[dsldId];

  /// Tên hãng để gợi ý; tìm bằng cùng cách khớp của thư viện thật.
  List<String> brands = const [];

  /// Chữ đã tìm hãng, theo thứ tự.
  final brandQueries = <String>[];

  /// Lỗi ném ra khi tìm hãng (thư viện hỏng giữa chừng).
  Exception? brandError;

  @override
  Future<List<DsldBrandMatch>> searchBrands(String query, {int limit = 6}) async {
    brandQueries.add(query);
    if (brandError case final e?) throw e;
    if (!available) return const [];
    return DsldBrandIndex(brands).search(query, limit: limit);
  }
}
