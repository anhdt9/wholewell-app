/// Bản giả của `DsldRepository` (refactor-plan 3.6): sản phẩm trong bộ nhớ theo mã vạch.
library;

import 'package:wholewell/data/repositories/dsld_repository.dart';

class FakeDsldRepository implements DsldRepository {
  FakeDsldRepository([Map<String, DsldProductDetail>? byBarcode]) : byBarcode = byBarcode ?? {};

  final Map<String, DsldProductDetail> byBarcode;

  @override
  Future<DsldProductDetail?> findByBarcode(String barcode) async => byBarcode[barcode];
}
