/// Một thay đổi lịch uống trong một lần lưu; cả danh sách được ghi trong một giao dịch (đặc tả planner, đợt 1).
library;

import 'package:journal_db/models.dart';

sealed class ScheduleEdit {
  const ScheduleEdit();
}

/// Kết thúc [schedule]: từ hôm nay; hôm nay đã đánh dấu thì từ ngày mai; chưa bắt đầu thì bỏ hẳn.
final class StopSchedule extends ScheduleEdit {
  const StopSchedule(this.schedule);

  final Schedule schedule;

  @override
  String toString() => 'stop:${schedule.id}';
}

/// Đổi giờ, lượng của [schedule]; lịch cũ giữ cho các ngày trước.
final class ReviseSchedule extends ScheduleEdit {
  const ReviseSchedule(this.schedule, {required this.timeOfDay, required this.servings});

  final Schedule schedule;
  final int timeOfDay;
  final double servings;

  @override
  String toString() => 'revise:${schedule.id}:$timeOfDay:$servings';
}

/// Lịch mới của sản phẩm [productId] từ ngày [validFrom] (`YYYY-MM-DD`).
final class StartSchedule extends ScheduleEdit {
  const StartSchedule({
    required this.productId,
    required this.timeOfDay,
    required this.servings,
    required this.validFrom,
  });

  final int productId;
  final int timeOfDay;
  final double servings;
  final String validFrom;

  @override
  String toString() => 'start:$productId:$timeOfDay:$servings:$validFrom';
}
