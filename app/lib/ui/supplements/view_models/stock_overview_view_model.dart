/// ViewModel của màn Kho (đặc tả stock-overview-expiry): sản phẩm đang dùng chia bốn nhóm theo dự kiến hết và hạn dùng.
library;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../data/repositories/table_cache.dart';
import '../../../domain/use_cases/stock_overview_use_case.dart';
import '../../core/midnight_timer.dart';

class StockOverviewViewModel extends ChangeNotifier {
  StockOverviewViewModel({required SupplementRepository supplements}) {
    _catalog = supplements.watchCatalog(_changed);
    _midnight = MidnightTimer(_changed);
  }

  late final CacheHandle<SupplementCatalog> _catalog;
  late final MidnightTimer _midnight;
  StockOverview? _overview;
  String? _overviewMonth;

  void _changed() {
    _overview = null;
    notifyListeners();
  }

  bool get loaded => _catalog.loaded;

  /// Đọc kho lỗi.
  bool get failed => _catalog.error != null;

  /// Đọc lại sau khi lỗi.
  Future<void> retry() async {
    try {
      await _catalog.refresh();
    } on Exception {
      // Lỗi giữ trong handle, màn vẫn hiện "Thử lại".
    }
    _changed();
  }

  /// Bốn nhóm theo hôm nay; tính lại khi kho đổi hay sang tháng mới.
  StockOverview get overview {
    final now = clock.now();
    final month = monthKey(now);
    if (_overview == null || _overviewMonth != month) {
      _overviewMonth = month;
      _overview = _catalog.loaded ? stockOverview(_catalog.value.products, now) : StockOverview.empty;
    }
    return _overview!;
  }

  @override
  void dispose() {
    _midnight.cancel();
    _catalog.cancel();
    super.dispose();
  }
}
