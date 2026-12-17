/// ViewModel của màn Quản lý hộp (PR 6.7a): hộp còn hạn và đã hết hạn của một sản phẩm; thêm, sửa, xóa hộp.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/models/journal_entry_ref.dart';

/// Hộp cần lưu: `box` null khi thêm hộp mới; `expiryMonth` là `YYYY-MM` hoặc null khi không ghi hạn.
typedef BoxInput = ({StockBox? box, double remaining, String? expiryMonth});

class ProductBoxesViewModel extends ChangeNotifier {
  ProductBoxesViewModel({required SupplementRepository supplements, required this.productId}) {
    _detail = supplements.watchProduct(productId, notifyListeners);
    saveBox = Command1(
      (b) => b.box == null
          ? supplements.addBox(productId, remaining: b.remaining, expiryMonth: b.expiryMonth)
          : supplements.updateBox(b.box!.id, remaining: b.remaining, expiryMonth: b.expiryMonth),
    );
    deleteBox = Command1(supplements.deleteBox);
  }

  final int productId;
  late final CacheHandle<ProductDetail?> _detail;

  late final Command1<void, BoxInput> saveBox;

  /// Xóa ngay một hộp; kết quả là mục để Hoàn tác.
  late final Command1<Undoable?, int> deleteBox;

  bool get loaded => _detail.loaded;

  /// Đọc hộp lỗi.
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
  List<StockBox> get boxes => _detail.value?.boxes ?? const [];

  String get _currentMonth {
    final now = clock.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
  }

  /// Hộp không ghi hạn hoặc hạn từ tháng này trở đi.
  List<StockBox> get validBoxes {
    final cur = _currentMonth;
    return [
      for (final b in boxes)
        if (b.expiryMonth == null || b.expiryMonth!.compareTo(cur) >= 0) b,
    ];
  }

  List<StockBox> get expiredBoxes {
    final cur = _currentMonth;
    return [
      for (final b in boxes)
        if (b.expiryMonth != null && b.expiryMonth!.compareTo(cur) < 0) b,
    ];
  }

  @override
  void dispose() {
    _detail.cancel();
    saveBox.dispose();
    deleteBox.dispose();
    super.dispose();
  }
}
