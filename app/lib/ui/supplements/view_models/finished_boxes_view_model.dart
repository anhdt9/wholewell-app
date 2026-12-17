/// ViewModel của màn Hộp đã dùng hết (đặc tả stock-overview-expiry): hộp số còn 0 của một sản phẩm, mới nhất trước.
library;

import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/stock_overview_use_case.dart';

class FinishedBoxesViewModel extends ChangeNotifier {
  FinishedBoxesViewModel({required SupplementRepository supplements, required this.productId}) {
    _detail = supplements.watchProduct(productId, notifyListeners);
  }

  final int productId;
  late final CacheHandle<ProductDetail?> _detail;

  bool get loaded => _detail.loaded;

  /// Đọc danh sách hộp lỗi.
  bool get failed => _detail.error != null;

  /// Đọc xong mà không còn sản phẩm: màn báo lỗi thay vì vòng tải mãi.
  bool get missing => _detail.loaded && _detail.value == null;

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    try {
      await _detail.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    notifyListeners();
  }

  Product? get product => _detail.value?.product;

  List<StockBox> get boxes => finishedBoxes(_detail.value?.boxes ?? const []);

  @override
  void dispose() {
    _detail.cancel();
    super.dispose();
  }
}
