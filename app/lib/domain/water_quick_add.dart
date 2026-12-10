/// Ghi nước nhanh (đặc tả water-quick-add, chủ dự án duyệt 07/12/2026): mức một chạm, quy tắc gộp các lần chạm liên
/// tiếp vào một lần ghi, và việc đã làm để Hoàn tác.
library;

import 'package:journal_db/models.dart';

/// Lượng một lần chạm "+50 ml" (một nơi duy nhất để đổi).
const double waterQuickMl = 50;

/// Lần chạm cách lần ghi nước mới nhất của hôm nay không quá chừng này thì gộp vào lần đó.
const waterMergeWindow = Duration(minutes: 5);

/// Các mức chọn nhanh (ml) của màn Ghi nước, dùng lại ở thời gian biểu uống nước: app không đưa thêm con số nào.
const waterPresetsMl = [waterQuickMl, 100.0, 150.0, 200.0];

/// Lượng tối đa của một lần ghi nước (như màn Ghi nước).
const double waterMaxMl = 5000;

/// Lượng hợp lệ của một lần ghi: trên 0 và không quá [waterMaxMl].
bool validWaterMl(double? ml) => ml != null && ml.isFinite && ml > 0 && ml <= waterMaxMl;

/// Lần ghi để gộp [ml] vào khi chạm lúc [now], trong các lần ghi nước [records] của ngày đó: lần **mới nhất** theo giờ
/// trong các lần ghi tay, không ở sau [now], cách [now] không quá [waterMergeWindow], và gộp xong không quá
/// [waterMaxMl]. null: ghi lần mới. Lần ghi theo thời gian biểu uống nước không bao giờ được gộp vào, để lượng của lịch
/// giữ nguyên (đặc tả water-schedule).
WaterRecord? waterMergeTarget(List<WaterRecord> records, DateTime now, double ml) {
  WaterRecord? latest;
  for (final r in records) {
    if (r.scheduled) continue;
    if (latest == null || r.at.isAfter(latest.at) || (r.at == latest.at && r.id > latest.id)) latest = r;
  }
  if (latest == null) return null;
  final gap = now.difference(latest.at);
  if (gap.isNegative || gap > waterMergeWindow) return null;
  if (latest.ml + ml > waterMaxMl) return null;
  return latest;
}

/// Việc đã làm của một lần ghi nhanh: lần ghi [id], lượng vừa thêm [ml], tổng nước của ngày sau khi ghi [dayTotalMl].
sealed class WaterQuickAdd {
  const WaterQuickAdd({required this.id, required this.ml, required this.dayTotalMl});

  final int id;
  final double ml;
  final double dayTotalMl;
}

/// Đã ghi một lần mới; Hoàn tác là xóa nó.
final class WaterAdded extends WaterQuickAdd {
  const WaterAdded({required super.id, required super.ml, required super.dayTotalMl});
}

/// Đã gộp vào lần [id]; Hoàn tác là trả lại lượng [previousMl] và giờ [previousAt] cũ.
final class WaterMerged extends WaterQuickAdd {
  const WaterMerged({
    required super.id,
    required super.ml,
    required super.dayTotalMl,
    required this.previousMl,
    required this.previousAt,
  });

  final double previousMl;
  final DateTime previousAt;
}
