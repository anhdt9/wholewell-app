/// Quy tắc trừ kho cho một lần uống, dùng chung cho CSDL thật, bản bộ nhớ và bước xem trước khi ghi cả nhóm (rà soát
/// logic 03/12/2026, mục 7): đổi quy tắc ở đây thì lời hỏi trên giao diện và giao dịch thật không lệch nhau.
library;

import 'models.dart';

/// Hộp hết hạn với lần uống lúc [at]: tháng hết hạn trước tháng của lần uống (hết hạn trong tháng vẫn dùng được).
bool boxExpiredAt(String? expiryMonth, DateTime at) => expiryMonth != null && expiryMonth.compareTo(monthKey(at)) < 0;

/// Kết quả lập kế hoạch trừ kho.
sealed class StockPlan {
  const StockPlan();
}

/// Không còn hộp hợp lệ mà còn hộp hết hạn, và người dùng chưa chọn cách trừ.
final class StockPlanNeedsChoice extends StockPlan {
  const StockPlanNeedsChoice();
}

/// Phần trừ từng hộp theo thứ tự dùng, và phần còn thiếu (0 khi đủ).
final class StockPlanReady extends StockPlan {
  const StockPlanReady(this.deductions, this.shortfall);
  final List<BoxDeduction> deductions;
  final double shortfall;
}

/// Lập kế hoạch trừ [need] đơn vị (khẩu phần × số đơn vị mỗi khẩu phần) từ [boxes] của một sản phẩm.
///
/// - Chỉ xét hộp còn hàng. Hộp chưa hết hạn dùng trước, hết hạn sớm nhất trước, hộp không ghi hạn sau cùng; cùng hạn
///   thì giữ thứ tự của [boxes] (bên gọi đưa theo thứ tự thêm hộp).
/// - Còn hộp hợp lệ thì chỉ trừ hộp hợp lệ, thiếu thì ghi phần thiếu (không lấn sang hộp hết hạn).
/// - Chỉ còn hộp hết hạn: [ExpiredBoxChoice.ask] thì cần hỏi, `deduct` thì trừ hộp hết hạn, `skip` thì không trừ.
/// - Không còn hộp nào: không trừ, cả [need] là phần thiếu.
StockPlan planStockDeduction({
  required List<StockBox> boxes,
  required double need,
  required DateTime at,
  required ExpiredBoxChoice choice,
}) {
  final indexed = [
    for (var i = 0; i < boxes.length; i++)
      if (boxes[i].remaining > 0) (i, boxes[i]),
  ];
  indexed.sort((a, b) {
    final ea = a.$2.expiryMonth;
    final eb = b.$2.expiryMonth;
    if (ea != eb) {
      if (ea == null) return 1;
      if (eb == null) return -1;
      return ea.compareTo(eb);
    }
    return a.$1.compareTo(b.$1);
  });
  final valid = [
    for (final (_, b) in indexed)
      if (!boxExpiredAt(b.expiryMonth, at)) b,
  ];
  final expired = [
    for (final (_, b) in indexed)
      if (boxExpiredAt(b.expiryMonth, at)) b,
  ];
  final List<StockBox> use;
  if (valid.isNotEmpty) {
    use = valid;
  } else if (expired.isNotEmpty) {
    switch (choice) {
      case ExpiredBoxChoice.ask:
        return const StockPlanNeedsChoice();
      case ExpiredBoxChoice.deduct:
        use = expired;
      case ExpiredBoxChoice.skip:
        use = const [];
    }
  } else {
    use = const [];
  }
  var left = need;
  final out = <BoxDeduction>[];
  for (final b in use) {
    if (left <= 0) break;
    final take = b.remaining < left ? b.remaining : left;
    out.add(BoxDeduction(b.id, take));
    left = roundUnits(left - take);
  }
  return StockPlanReady(out, left > 1e-9 ? left : 0);
}

/// [boxes] sau khi trừ theo [deductions] (để xem trước nhiều lần uống liền nhau).
List<StockBox> applyStockDeductions(List<StockBox> boxes, List<BoxDeduction> deductions) {
  final byBox = <int, double>{};
  for (final d in deductions) {
    byBox[d.boxId] = (byBox[d.boxId] ?? 0) + d.amount;
  }
  return [
    for (final b in boxes)
      byBox.containsKey(b.id) ? StockBox(b.id, b.productId, roundUnits(b.remaining - byBox[b.id]!), b.expiryMonth) : b,
  ];
}
