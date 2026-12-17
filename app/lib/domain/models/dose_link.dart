/// Lần uống tay tính cho lần theo lịch nào (đặc tả planner, đợt 0).
library;

import 'package:journal_db/models.dart';

/// Một lần theo lịch cụ thể: lịch `scheduleId` của ngày `day` (`YYYY-MM-DD`).
typedef DoseSlot = ({int scheduleId, String day});

/// Lần theo lịch mà một lần uống tay có thể tính cho: chưa đánh dấu và cách giờ ghi không quá 2 giờ (lịch không giờ cố
/// định, `anytime`: cùng ngày là được), hoặc là lần mà lần uống đang sửa đang được tính cho (`linked`). `reminds`: lịch
/// có nhắc ở `timeOfDay`.
typedef DoseLinkCandidate = ({
  int scheduleId,
  String day,
  int timeOfDay,
  double servings,
  bool linked,
  bool anytime,
  bool reminds,
});

/// Một lần theo lịch trong các ngày trước chưa đánh dấu.
typedef UnmarkedDose = ({Schedule schedule, String day});

/// Mở "Ghi lần uống" điền sẵn từ một lần theo lịch chưa đánh dấu.
typedef DosePrefill = ({int productId, int scheduleId, String day, int timeOfDay, double servings});

/// Cách tính một lần uống so với lịch.
sealed class DoseLink {
  const DoseLink();
}

/// Chưa ai chọn (ghi nhanh): bằng lượng lịch thì tính theo lịch, khác thì uống thêm; sửa lần uống thì giữ cách đang
/// lưu khi giờ còn trong khung.
final class DoseLinkAuto extends DoseLink {
  const DoseLinkAuto();
}

/// Lần uống thêm: lịch giữ nguyên.
final class DoseLinkExtra extends DoseLink {
  const DoseLinkExtra();
}

/// Tính cho đúng lần theo lịch [slot].
final class DoseLinkScheduled extends DoseLink {
  const DoseLinkScheduled(this.slot);
  final DoseSlot slot;
}

/// Chọn sẵn "theo lịch" khi lượng ghi bằng lượng lịch.
bool defaultsToScheduled(double servings, double scheduledServings) => (servings - scheduledServings).abs() < 1e-6;
