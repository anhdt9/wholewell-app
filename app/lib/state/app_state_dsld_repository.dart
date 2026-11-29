/// Lớp chuyển tiếp (refactor-plan mục 6, PR 6.7a): `DsldRepository` đọc thư viện DSLD mà `AppState` đã mở. Xóa ở
/// PR 6.9.
library;

import '../data/repositories/dsld_repository.dart';
import 'app_state.dart';

class AppStateDsldRepository implements DsldRepository {
  AppStateDsldRepository(this._app);

  final AppState _app;

  @override
  bool get available => _app.dsldLibrary != null;

  @override
  Future<DsldProductDetail?> findByBarcode(String barcode) async {
    final lib = _app.dsldLibrary;
    if (lib == null) return null;
    return (await lib.findByBarcode(barcode)).firstOrNull;
  }

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) async =>
      await _app.dsldLibrary?.searchByName(query, limit: limit) ?? const [];

  @override
  Future<DsldProductDetail?> detail(int dsldId) async => _app.dsldLibrary?.getDetail(dsldId);
}
