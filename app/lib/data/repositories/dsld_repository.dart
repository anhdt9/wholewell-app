/// Thư viện nhãn bổ sung NIH DSLD (chỉ đọc) (PR 6.7a, 6.7b).
///
/// Tới PR 6.9, bản thật là `AppStateDsldRepository` (lớp chuyển tiếp): thư viện do `AppState` mở khi cần.
library;

import 'package:dsld_library/dsld_library.dart';

export 'package:dsld_library/dsld_library.dart' show DsldProductDetail, DsldProductSummary;

abstract interface class DsldRepository {
  /// Thư viện đã mở xong, tìm được.
  bool get available;

  /// Sản phẩm trong thư viện có mã vạch [barcode]; null khi không có hoặc thư viện chưa mở.
  Future<DsldProductDetail?> findByBarcode(String barcode);

  /// Tìm theo tên sản phẩm hoặc tên hãng; rỗng khi thư viện chưa mở.
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30});

  /// Chi tiết sản phẩm [dsldId]; null khi không có hoặc thư viện chưa mở.
  Future<DsldProductDetail?> detail(int dsldId);
}
