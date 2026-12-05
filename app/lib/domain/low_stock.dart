/// Kế hoạch thông báo "Có sản phẩm sắp hết" (đặc tả planner, đợt 2). Thuần Dart: từ dự kiến kho của từng sản phẩm tính
/// ngày mỗi sản phẩm bắt đầu "sắp hết" (còn đủ trọn lịch từ `lowStockDays` ngày trở xuống, hoặc không đủ cho hôm nay).
/// Phần native chỉ lên chuông 9 giờ sáng ngày đó và báo một lần cho mỗi đợt sắp hết.
library;

import 'package:journal_db/models.dart';

import '../data/services/notification_service.dart' show LowStockEntry;

typedef LowStockPlan = ({List<LowStockEntry> entries, List<int> lowProductIds});

/// Sản phẩm có lịch lặp (có dự kiến): đã sắp hết thì ngày là hôm nay; còn đủ nhiều hơn thì ngày là lúc ngày hết dự
/// kiến cách `lowStockDays` ngày. Sản phẩm không có dự kiến (không lịch lặp, hết hàng), hay đủ tới khi hết lịch hoặc hơn
/// 2 năm, không có mục nào.
LowStockPlan planLowStock(Iterable<ProductSummary> products, DateTime now) {
  final today = dayKey(now);
  final entries = <LowStockEntry>[];
  final low = <int>[];
  for (final p in products) {
    final f = p.forecast;
    if (f == null) continue;
    if (f.isLow) {
      entries.add((productId: p.product.id, day: today));
      low.add(p.product.id);
    } else if (f.kind == StockForecastKind.until) {
      final last = DateTime.parse(f.lastDay!);
      final start = dayKey(DateTime(last.year, last.month, last.day - lowStockDays, 12));
      entries.add((productId: p.product.id, day: start.compareTo(today) < 0 ? today : start));
    }
  }
  entries.sort((a, b) {
    final c = a.day.compareTo(b.day);
    return c != 0 ? c : a.productId.compareTo(b.productId);
  });
  return (entries: entries, lowProductIds: low..sort());
}
