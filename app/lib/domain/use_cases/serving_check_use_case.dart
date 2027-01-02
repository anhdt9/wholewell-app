/// Số viên trên nhãn đang lưu của từng sản phẩm so với thư viện nhãn NIH DSLD (đặc tả so-vien-thuc-uong, mục 3). Nhớ kết
/// quả theo nội dung sản phẩm, nên đọc lại danh sách sau mỗi lần ghi không tra thư viện lại.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../data/repositories/dsld_repository.dart';
import '../label_serving.dart';

class ServingCheckUseCase {
  ServingCheckUseCase(this._dsld, this._pack);

  final DsldRepository _dsld;
  final ReferencePack _pack;
  final _known = <int, (String, ServingMismatch?)>{};

  /// null khi khớp, không so được, hay thư viện chưa mở hoặc đọc lỗi (lỗi thì lần sau so lại).
  Future<ServingMismatch?> call(Product product, List<ProductIngredient> ingredients) async {
    final barcode = product.barcode;
    if (barcode == null || barcode.isEmpty || product.archived || product.servingChecked || !_dsld.available) {
      return null;
    }
    final key = [
      barcode,
      product.countUnit.name,
      product.unitsPerServing,
      for (final i in ingredients)
        '${i.nutrientId}:${i.freeName}:${i.labelAmount}:${i.labelUnit}:${i.amountPerServing}:${i.isCompound}',
    ].join('|');
    if (_known[product.id] case (final k, final result) when k == key) return result;
    final List<DsldProductDetail> labels;
    try {
      labels = await _dsld.matchesByBarcode(barcode);
    } on Exception {
      return null;
    }
    final result = servingMismatch(product, ingredients, labels, _pack);
    _known[product.id] = (key, result);
    return result;
  }
}
