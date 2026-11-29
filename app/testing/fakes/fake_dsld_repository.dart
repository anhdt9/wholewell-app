/// Bản giả của `DsldRepository` (refactor-plan 3.6): sản phẩm trong bộ nhớ theo mã vạch và mã DSLD.
library;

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

  /// Mọi phiên bản nhãn theo mã vạch (mặc định: bản trong [byBarcode]).
  final versions = <String, List<DsldProductDetail>>{};

  @override
  Future<List<DsldProductDetail>> matchesByBarcode(String barcode) async => versions[barcode] ?? [?byBarcode[barcode]];

  @override
  Future<DsldProductDetail?> findByBarcode(String barcode) async => byBarcode[barcode];

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) async {
    queries.add(query);
    return searchResults;
  }

  @override
  Future<DsldProductDetail?> detail(int dsldId) async => details[dsldId];
}
