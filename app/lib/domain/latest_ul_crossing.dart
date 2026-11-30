/// Chất vừa bị đánh dấu vượt giới hạn an toàn gần nhất trong ngày (đặc tả ui-fixes-batch-1, mục 6).
library;

import 'package:health_engine/health_engine.dart';

/// Trong [flags] (cờ vượt giới hạn trong ngày), cờ của chất bắt đầu vượt muộn nhất.
///
/// Sắp [dayItems] theo giờ ghi rồi gọi `checkUlDay` của engine trên từng phần đầu danh sách; thời điểm bắt đầu vượt
/// của một chất là mục đầu tiên làm chất đó có cờ. Bằng nhau thì chọn % vượt cao hơn. Mục không có giờ xếp trước.
UlFlag? latestUlCrossing(ReferencePack pack, Profile profile, List<IntakeItem> dayItems, List<UlFlag> flags) {
  if (flags.isEmpty) return null;
  if (flags.length == 1) return flags.first;
  final wanted = {for (final f in flags) f.nutrientId};
  final sorted = [...dayItems]
    ..sort((a, b) {
      final ta = a.at;
      final tb = b.at;
      if (ta == null || tb == null) return (ta == null ? 0 : 1) - (tb == null ? 0 : 1);
      return ta.compareTo(tb);
    });
  final firstIndex = <String, int>{};
  for (var k = 1; k <= sorted.length && firstIndex.length < wanted.length; k++) {
    for (final f in checkUlDay(pack, profile, sorted.sublist(0, k))) {
      if (wanted.contains(f.nutrientId)) firstIndex.putIfAbsent(f.nutrientId, () => k);
    }
  }
  int indexOf(UlFlag f) => firstIndex[f.nutrientId] ?? sorted.length + 1;
  return flags.reduce((best, f) {
    final c = indexOf(f).compareTo(indexOf(best));
    if (c != 0) return c > 0 ? f : best;
    return f.percentOver > best.percentOver ? f : best;
  });
}
