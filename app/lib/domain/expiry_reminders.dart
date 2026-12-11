/// Kế hoạch thông báo "Có hộp tới tháng hết hạn" (đặc tả stock-overview-expiry). Thuần Dart: mỗi hộp còn số có hạn dùng
/// từ tháng này trở đi có một mục, ngày nhắc là ngày 1 của tháng hết hạn; phần native lên chuông 9 giờ sáng ngày đó và
/// báo một lần cho mỗi hộp.
library;

import 'package:journal_db/models.dart';

/// Giờ nhắc hạn dùng (cùng giờ với "sắp hết").
const expiryReminderHour = 9;

/// Một hộp trong kế hoạch: tên sản phẩm và tháng hết hạn để ghi dòng thông báo.
typedef ExpiryItem = ({int boxId, String day, String productName, String expiryMonth});

typedef ExpiryPlan = ({List<ExpiryItem> entries, List<int> dueBoxIds});

/// Hộp còn số, có hạn dùng, của sản phẩm chưa lưu trữ, hạn từ tháng này trở đi. Hộp thêm sau 9 giờ sáng ngày 1 của tháng
/// hết hạn thì không nhắc (vừa nhập xong đã biết). `dueBoxIds`: hộp đã tới ngày nhắc, để phần native quên hộp đã đổi
/// hạn dùng sang tháng sau và nhắc lại được.
ExpiryPlan planExpiryReminders(Iterable<ProductSummary> products, DateTime now) {
  final today = dayKey(now);
  final month = monthKey(now);
  final entries = <ExpiryItem>[];
  for (final p in products) {
    if (p.product.archived) continue;
    for (final b in p.boxes) {
      final exp = b.expiryMonth;
      if (exp == null || b.remaining <= 0 || exp.compareTo(month) < 0) continue;
      final y = int.parse(exp.substring(0, 4));
      final m = int.parse(exp.substring(5, 7));
      final at = DateTime(y, m, 1, expiryReminderHour);
      final added = b.addedAt;
      if (added != null && !added.isBefore(at)) continue;
      entries.add((boxId: b.id, day: '$exp-01', productName: p.product.name, expiryMonth: exp));
    }
  }
  entries.sort((a, b) {
    final c = a.day.compareTo(b.day);
    return c != 0 ? c : a.boxId.compareTo(b.boxId);
  });
  return (
    entries: entries,
    dueBoxIds: [
      for (final e in entries)
        if (e.day.compareTo(today) <= 0) e.boxId,
    ]..sort(),
  );
}
