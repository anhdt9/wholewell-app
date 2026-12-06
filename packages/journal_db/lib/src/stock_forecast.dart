/// Dự kiến ngày hết hộp theo lịch uống (đặc tả planner, đợt 0). Số còn là thực tế; ngày hết tính lại từ số còn và lịch
/// sắp tới, từng ngày một, trừ hộp theo đúng quy tắc trừ kho ([planStockDeduction]).
library;

import 'dart:math' as math;

import 'models.dart';
import 'stock_plan.dart';

/// Xét tối đa chừng này ngày; vẫn còn đủ thì báo "hơn 2 năm" (quy tắc của app).
const forecastHorizonDays = 730;

/// Tổng hợp tồn kho của [product] kèm dự kiến theo lịch: [schedules] là các lịch chưa kết thúc tính tới hôm nay (gồm
/// lịch bắt đầu sau), [markedToday] là mã các lịch đã đánh dấu hôm nay.
ProductSummary productStockSummary({
  required Product product,
  required List<StockBox> boxes,
  required List<Schedule> schedules,
  required Set<int> markedToday,
  required List<DoseEntry> recentDoses14Days,
  required DateTime now,
}) {
  final today = dayKey(now);
  return summarizeProduct(
    product: product,
    boxes: boxes,
    recentDoses14Days: recentDoses14Days,
    now: now,
    scheduled: schedules.any((s) => s.productId == product.id && scheduleRecurs(s, today)),
    forecast: forecastStock(product: product, boxes: boxes, schedules: schedules, markedToday: markedToday, now: now),
  );
}

/// Lịch [s] còn chạy từ ngày mai trở đi. Lịch chỉ có hôm nay (lịch một lần, hay lịch hằng ngày kết thúc hôm nay)
/// không phải lịch lặp: sản phẩm chỉ có lịch như vậy vẫn theo mức dùng trung bình (đặc tả planner, đợt 2).
bool scheduleRecurs(Schedule s, String today) =>
    scheduleNotEnded(s, today) && (s.validTo == null || s.validTo!.compareTo(nextDay(today)) > 0);

/// Dự kiến cho [product]. Hôm nay chỉ tính lần chưa đánh dấu, từ mai tính trọn lịch; hộp đã quá hạn vào ngày dùng thì
/// không tính. null khi không còn lần nào phải trừ kho, hoặc không còn hàng chưa hết hạn, hoặc không có lịch lặp (lịch
/// một lần hôm nay vẫn tính vào hôm nay khi còn lịch lặp).
StockForecast? forecastStock({
  required Product product,
  required List<StockBox> boxes,
  required List<Schedule> schedules,
  required Set<int> markedToday,
  required DateTime now,
}) {
  final today = dayKey(now);
  final live = [
    for (final s in schedules)
      if (s.productId == product.id && scheduleNotEnded(s, today)) s,
  ];
  var stock = [
    for (final b in boxes)
      if (b.remaining > 0 && !boxExpiredAt(b.expiryMonth, now)) b,
  ];
  if (live.isEmpty || stock.isEmpty || !live.any((s) => scheduleRecurs(s, today))) return null;
  // Ngày mà mọi lịch đã hết hiệu lực; null khi còn lịch không có ngày kết thúc.
  final end = live.any((s) => s.validTo == null) ? null : live.map((s) => s.validTo!).reduce(_laterDay);
  var expiring = 0.0;
  var needed = false;
  for (var offset = 0; offset <= forecastHorizonDays; offset++) {
    final date = DateTime(now.year, now.month, now.day + offset, 12);
    final day = dayKey(date);
    if (end != null && day.compareTo(end) >= 0) {
      return needed ? StockForecast(StockForecastKind.wholeSchedule, expiringUnits: roundUnits(expiring)) : null;
    }
    final usable = <StockBox>[];
    for (final b in stock) {
      if (boxExpiredAt(b.expiryMonth, date)) {
        expiring += b.remaining;
      } else {
        usable.add(b);
      }
    }
    stock = usable;
    var need = 0.0;
    for (final s in live) {
      if (s.validFrom.compareTo(day) > 0 || !scheduleNotEnded(s, day) || !weekdayMaskHas(s.weekdays, day)) continue;
      if (offset == 0 && markedToday.contains(s.id)) continue;
      need += doseUnits(s.servings, product.unitsPerServing);
    }
    if (need <= 0) continue;
    needed = true;
    need = roundUnits(need);
    final available = roundUnits(stock.fold<double>(0, (sum, b) => sum + b.remaining));
    if (available < need) {
      if (offset == 0) {
        return StockForecast(
          StockForecastKind.shortToday,
          leftoverUnits: available,
          expiringUnits: roundUnits(expiring),
        );
      }
      return StockForecast(
        StockForecastKind.until,
        lastDay: dayKey(DateTime(now.year, now.month, now.day + offset - 1, 12)),
        daysAhead: offset - 1,
        leftoverUnits: available,
        expiringUnits: roundUnits(expiring),
      );
    }
    final plan = planStockDeduction(boxes: stock, need: need, at: date, choice: ExpiredBoxChoice.skip);
    if (plan is StockPlanReady) {
      stock = [
        for (final b in applyStockDeductions(stock, plan.deductions))
          if (b.remaining > 0) b,
      ];
    }
  }
  // Không có lịch nào phải trừ kho trong cả khoảng xét thì không có gì để dự kiến.
  return needed ? StockForecast(StockForecastKind.beyondHorizon, expiringUnits: roundUnits(expiring)) : null;
}

String _laterDay(String a, String b) => math.max(0, a.compareTo(b)) > 0 ? a : b;
