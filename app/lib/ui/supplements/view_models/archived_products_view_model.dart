/// ViewModel của màn Sản phẩm đã lưu trữ (đặc tả archived-products): các sản phẩm đã lưu trữ xếp theo tên, kèm số còn
/// lại và các lần đã uống.
library;

import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';

class ArchivedProductsViewModel extends ChangeNotifier {
  ArchivedProductsViewModel({required SupplementRepository supplements}) {
    _archived = supplements.watchArchived(notifyListeners);
  }

  late final CacheHandle<List<ArchivedProduct>> _archived;
  bool _disposed = false;

  bool get loaded => _archived.loaded;

  /// Lần đọc đầu lỗi: màn hiện lỗi kèm "Thử lại" thay vì vòng tải mãi.
  bool get loadFailed => anyFirstLoadFailed([_archived]);

  /// Sản phẩm đã lưu trữ, xếp theo tên.
  List<ArchivedProduct> get products => _archived.value;

  /// Đọc lại sau khi lỗi.
  Future<void> retryLoad() async {
    await retryFailedLoads([_archived]);
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _archived.cancel();
    super.dispose();
  }
}
