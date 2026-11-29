/// Thư viện nhãn bổ sung NIH DSLD (chỉ đọc) (PR 6.7a).
///
/// Tới PR 6.9, bản thật là `AppStateDsldRepository` (lớp chuyển tiếp): thư viện do `AppState` mở khi cần.
library;

import 'package:dsld_library/dsld_library.dart';

export 'package:dsld_library/dsld_library.dart' show DsldProductDetail;

abstract interface class DsldRepository {
  /// Sản phẩm trong thư viện có mã vạch [barcode]; null khi không có hoặc thư viện chưa mở.
  Future<DsldProductDetail?> findByBarcode(String barcode);
}
