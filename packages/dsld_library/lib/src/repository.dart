/// Interface đọc thư viện thực phẩm bổ sung NIH DSLD và giải nén/chuẩn bị tệp.
library;

import 'brand_search.dart';
import 'models.dart';

abstract interface class DsldLibraryAssetStore {
  Future<String> prepareDatabaseFile({required String libraryVersion, required String expectedSha256});
}

abstract interface class DsldLibraryRepository {
  DsldLibraryMeta get meta;

  /// Tra các bản ghi On Market khớp mã vạch (tự thử cả dạng UPC-A 12 số và EAN-13 13 số thêm 0 đầu).
  Future<List<DsldProductDetail>> findByBarcode(String barcode);

  /// Tìm sản phẩm theo tên sản phẩm hoặc tên hãng (FTS5).
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30});

  /// Tên hãng khớp chữ đã gõ, tối đa [limit] (đặc tả brand-suggest): khớp đầu tên trước, rồi khớp đầu một từ; mỗi
  /// nhóm theo bảng chữ cái. Dưới 2 ký tự thì rỗng.
  Future<List<DsldBrandMatch>> searchBrands(String query, {int limit = 6});

  /// Đọc sẵn danh sách hãng để lần gõ đầu không phải chờ (gọi nền sau khi mở thư viện).
  Future<void> preloadBrands();

  /// Lấy chi tiết đầy đủ một sản phẩm theo `dsldId`.
  Future<DsldProductDetail?> getDetail(int dsldId);

  void close();
}
