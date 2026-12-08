/// Kế hoạch thông báo "Có sản phẩm sắp hết" (đặc tả planner, đợt 2). Thuần Dart: từ dự kiến kho của từng sản phẩm tính
/// ngày mỗi sản phẩm bắt đầu "sắp hết" (còn đủ trọn lịch từ `lowStockDays` ngày trở xuống, hoặc không đủ cho hôm nay).
/// Phần native chỉ lên chuông 9 giờ sáng ngày đó và báo một lần cho mỗi đợt sắp hết.
library;

import 'package:journal_db/models.dart';

/// Một sản phẩm trong kế hoạch: ngày bắt đầu sắp hết, số đơn vị còn lại dự kiến sáng ngày đó (đã sắp hết thì số còn
/// bây giờ) để thông báo ghi "còn {số} {đơn vị}" (chủ dự án yêu cầu 08/12/2026).
typedef LowStockItem = ({int productId, String day, double remaining});

typedef LowStockPlan = ({List<LowStockItem> entries, List<int> lowProductIds});

/// Sản phẩm có lịch lặp (có dự kiến): đã sắp hết thì ngày là hôm nay; còn đủ nhiều hơn thì ngày là lúc ngày hết dự
/// kiến cách `lowStockDays` ngày. Sản phẩm không có dự kiến (không lịch lặp, hết hàng), hay đủ tới khi hết lịch hoặc hơn
/// 2 năm, không có mục nào.
LowStockPlan planLowStock(Iterable<ProductSummary> products, DateTime now) {
  final today = dayKey(now);
  final entries = <LowStockItem>[];
  final low = <int>[];
  for (final p in products) {
    final f = p.forecast;
    if (f == null) continue;
    if (f.isLow) {
      entries.add((productId: p.product.id, day: today, remaining: p.validRemaining));
      low.add(p.product.id);
    } else if (f.kind == StockForecastKind.until) {
      final last = DateTime.parse(f.lastDay!);
      final start = dayKey(DateTime(last.year, last.month, last.day - lowStockDays, 12));
      final day = start.compareTo(today) < 0 ? today : start;
      // Dùng trung bình mỗi ngày từ hôm nay tới ngày cuối còn đủ: số còn lại sáng ngày báo.
      final usable = p.validRemaining - f.expiringUnits;
      final perDay = (usable - f.leftoverUnits) / (f.daysAhead + 1);
      final offset = DateTime.parse(day).difference(DateTime.parse(today)).inDays;
      final remaining = usable - perDay * offset;
      entries.add((productId: p.product.id, day: day, remaining: remaining < 0 ? 0 : remaining));
    }
  }
  entries.sort((a, b) {
    final c = a.day.compareTo(b.day);
    return c != 0 ? c : a.productId.compareTo(b.productId);
  });
  return (entries: entries, lowProductIds: low..sort());
}
