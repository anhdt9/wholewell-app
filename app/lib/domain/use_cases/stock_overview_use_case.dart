/// Nhóm kho (đặc tả stock-overview-expiry): chia sản phẩm đang dùng thành bốn nhóm "Sắp hết", "Sắp hết hạn", "Đã hết hạn",
/// "Đủ dùng" từ tóm tắt kho có sẵn (dự kiến theo lịch, hộp); các nhóm là bộ lọc trên danh sách Sản phẩm của tab Bổ sung
/// (thay màn Kho từ 20/12/2026). Thuần Dart, không đọc CSDL; không có số liệu hay quy tắc mới.
library;

import 'package:journal_db/models.dart';

/// Các hộp còn số của một sản phẩm có cùng tháng hết hạn: `count` hộp, tổng `remaining` đơn vị.
typedef ExpiryGroup = ({ProductSummary summary, String expiryMonth, int count, double remaining});

/// Bộ lọc danh sách Sản phẩm của tab Bổ sung: các nhóm kho, và sản phẩm có lịch của người nhà (khi bật kho dùng chung).
enum StockFilter { all, low, expiring, expired, shared }

/// Yêu cầu mở tab Bổ sung (chạm thông báo kho): lần thứ `seq`, kèm bộ lọc chọn sẵn (`filter` null: giữ bộ lọc đang chọn).
typedef SupplementsRequest = ({int seq, StockFilter? filter});

class StockOverview {
  const StockOverview({required this.low, required this.expiringSoon, required this.expired, required this.enough});

  /// Sắp hết, hay đã hết mà vẫn còn hộp trong kho: ngày dự kiến hết gần nhất trước.
  final List<ProductSummary> low;

  /// Hộp còn số hạn tháng này hoặc tháng sau, theo tháng hết hạn.
  final List<ExpiryGroup> expiringSoon;

  /// Hộp còn số hạn trước tháng này, theo tháng hết hạn.
  final List<ExpiryGroup> expired;

  /// Còn lại (cả sản phẩm chưa có hộp): ngày dự kiến hết gần nhất trước, chưa có dự kiến cuối cùng.
  final List<ProductSummary> enough;

  bool get isEmpty => low.isEmpty && expiringSoon.isEmpty && expired.isEmpty && enough.isEmpty;

  /// Số sản phẩm có hộp sắp hết hạn.
  int get expiringProductCount => {for (final g in expiringSoon) g.summary.product.id}.length;

  /// Sản phẩm của [groups], mỗi sản phẩm một lần, theo thứ tự nhóm đầu tiên của nó.
  static List<ProductSummary> productsOf(List<ExpiryGroup> groups) {
    final seen = <int>{};
    return [
      for (final g in groups)
        if (seen.add(g.summary.product.id)) g.summary,
    ];
  }

  static const empty = StockOverview(low: [], expiringSoon: [], expired: [], enough: []);
}

/// Tháng `YYYY-MM` sau tháng của [now].
String _nextMonth(DateTime now) => monthKey(DateTime(now.year, now.month + 1, 15));

/// Chia [products] (sản phẩm chưa lưu trữ) thành bốn nhóm theo [now]. Một sản phẩm có thể ở hai nhóm (vd. sắp hết và
/// có hộp đã hết hạn).
StockOverview stockOverview(Iterable<ProductSummary> products, DateTime now) {
  final month = monthKey(now);
  final next = _nextMonth(now);
  final low = <ProductSummary>[];
  final enough = <ProductSummary>[];
  final expiringSoon = <ExpiryGroup>[];
  final expired = <ExpiryGroup>[];
  for (final s in products) {
    if (s.product.archived) continue;
    final out = s.boxes.isNotEmpty && s.validRemaining <= 0;
    (s.isLowStock || out ? low : enough).add(s);
    final byMonth = <String, ({int count, double remaining})>{};
    for (final b in s.boxes) {
      final exp = b.expiryMonth;
      if (exp == null || b.remaining <= 0) continue;
      final cur = byMonth[exp];
      byMonth[exp] = (count: (cur?.count ?? 0) + 1, remaining: (cur?.remaining ?? 0) + b.remaining);
    }
    for (final MapEntry(key: exp, value: v) in byMonth.entries) {
      final group = (summary: s, expiryMonth: exp, count: v.count, remaining: roundUnits(v.remaining));
      if (exp.compareTo(month) < 0) {
        expired.add(group);
      } else if (exp.compareTo(next) <= 0) {
        expiringSoon.add(group);
      }
    }
  }
  int byRunOut(ProductSummary a, ProductSummary b) {
    final c = _runOutRank(a).compareTo(_runOutRank(b));
    return c != 0 ? c : a.product.name.toLowerCase().compareTo(b.product.name.toLowerCase());
  }

  int byExpiry(ExpiryGroup a, ExpiryGroup b) {
    final c = a.expiryMonth.compareTo(b.expiryMonth);
    return c != 0 ? c : a.summary.product.name.toLowerCase().compareTo(b.summary.product.name.toLowerCase());
  }

  return StockOverview(
    low: low..sort(byRunOut),
    expiringSoon: expiringSoon..sort(byExpiry),
    expired: expired..sort(byExpiry),
    enough: enough..sort(byRunOut),
  );
}

/// Thứ tự theo ngày dự kiến hết: số ngày còn đủ (hết rồi, không đủ hôm nay là 0); đủ tới khi hết lịch, hơn 2 năm, chưa
/// có dự kiến xếp sau cùng.
int _runOutRank(ProductSummary s) {
  if (s.boxes.isNotEmpty && s.validRemaining <= 0) return -1;
  final f = s.forecast;
  if (f != null) {
    return switch (f.kind) {
      StockForecastKind.shortToday => 0,
      StockForecastKind.until => f.daysAhead,
      StockForecastKind.beyondHorizon => 1 << 20,
      StockForecastKind.wholeSchedule => 1 << 21,
    };
  }
  return s.estimatedDaysLeft ?? (1 << 22);
}

/// Hộp đã dùng hết (số còn 0) trong [boxes], mới nhất trước (lúc dùng hết, không rõ thì lúc thêm).
List<StockBox> finishedBoxes(Iterable<StockBox> boxes) {
  DateTime key(StockBox b) => b.finishedAt ?? b.addedAt ?? DateTime(0);
  return [
    for (final b in boxes)
      if (b.remaining <= 0) b,
  ]..sort((a, b) {
    final c = key(b).compareTo(key(a));
    return c != 0 ? c : b.id.compareTo(a.id);
  });
}

/// Số ngày dùng một hộp: từ ngày thêm tới ngày dùng hết (theo ngày lịch); null khi chưa rõ.
int? boxDaysUsed(StockBox b) {
  final added = b.addedAt;
  final done = b.finishedAt;
  if (added == null || done == null) return null;
  final a = DateTime(added.year, added.month, added.day, 12);
  final d = DateTime(done.year, done.month, done.day, 12);
  final days = (d.difference(a).inHours / 24).round();
  return days < 0 ? 0 : days;
}
