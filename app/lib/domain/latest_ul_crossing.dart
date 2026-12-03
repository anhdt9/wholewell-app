/// Chất vừa bị đánh dấu vượt giới hạn an toàn gần nhất trong ngày (đặc tả ui-fixes-batch-1, mục 6).
library;

import 'package:health_engine/health_engine.dart';

/// Trong [flags] (cờ vượt giới hạn trong ngày), cờ của chất bắt đầu vượt muộn nhất.
///
/// Sắp [dayItems] theo giờ ghi; thời điểm bắt đầu vượt của một chất là mục đầu tiên làm chất đó có cờ khi gọi
/// `checkUlDay` của engine trên phần đầu danh sách tới mục đó. Bằng nhau thì chọn % vượt cao hơn. Mục không có giờ xếp
/// trước.
///
/// Lượng chỉ cộng thêm khi thêm mục (không âm), nên chất đã vượt ở phần đầu k mục thì vượt ở mọi phần dài hơn: tìm nhị
/// phân mục đó cho từng chất, khoảng m·log n lần gọi engine thay vì tới n lần (rà soát logic 03/12/2026, mục 9).
UlFlag? latestUlCrossing(ReferencePack pack, Profile profile, List<IntakeItem> dayItems, List<UlFlag> flags) {
  if (flags.isEmpty) return null;
  if (flags.length == 1) return flags.first;
  final sorted = [...dayItems]
    ..sort((a, b) {
      final ta = a.at;
      final tb = b.at;
      if (ta == null || tb == null) return (ta == null ? 0 : 1) - (tb == null ? 0 : 1);
      return ta.compareTo(tb);
    });
  final overAt = <int, Set<String>>{};
  Set<String> over(int k) =>
      overAt[k] ??= {for (final f in checkUlDay(pack, profile, sorted.sublist(0, k))) f.nutrientId};
  final firstIndex = <String, int>{};
  int indexOf(UlFlag f) => firstIndex[f.nutrientId] ??= () {
    final n = sorted.length;
    if (n == 0 || !over(n).contains(f.nutrientId)) return n + 1;
    var lo = 1;
    var hi = n;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (over(mid).contains(f.nutrientId)) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }();
  return flags.reduce((best, f) {
    final c = indexOf(f).compareTo(indexOf(best));
    if (c != 0) return c > 0 ? f : best;
    return f.percentOver > best.percentOver ? f : best;
  });
}
