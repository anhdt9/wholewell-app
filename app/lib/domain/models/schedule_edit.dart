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

/// Đổi giờ, lượng, và các thứ ([weekdays], null: giữ thứ cũ) của [schedule]; lịch cũ giữ cho các ngày trước.
final class ReviseSchedule extends ScheduleEdit {
  const ReviseSchedule(this.schedule, {required this.timeOfDay, required this.servings, this.weekdays});

  final Schedule schedule;
  final int timeOfDay;
  final double servings;
  final int? weekdays;

  @override
  String toString() => 'revise:${schedule.id}:$timeOfDay:$servings${weekdays == null ? '' : ':w$weekdays'}';
}

/// Lịch mới của sản phẩm [productId] từ ngày [validFrom] (`YYYY-MM-DD`). Kiểu lặp mặc định là mỗi ngày, có giờ, có
/// nhắc, không ngày kết thúc ([validTo]: ngày đầu tiên lịch không còn hiệu lực).
final class StartSchedule extends ScheduleEdit {
  const StartSchedule({
    required this.productId,
    required this.timeOfDay,
    required this.servings,
    required this.validFrom,
    this.validTo,
    this.weekdays = allWeekdays,
    this.anytime = false,
    this.remind = true,
    this.setId,
  });

  /// Lịch mới giống [s] (cùng kiểu lặp, ngày kết thúc và thời gian biểu) nhưng bắt đầu từ [validFrom].
  StartSchedule.like(Schedule s, {required this.validFrom})
    : productId = s.productId,
      timeOfDay = s.timeOfDay,
      servings = s.servings,
      validTo = s.validTo,
      weekdays = s.weekdays,
      anytime = s.anytime,
      remind = s.remind,
      setId = s.setId;

  final int productId;
  final int timeOfDay;
  final double servings;
  final String validFrom;
  final String? validTo;
  final int weekdays;
  final bool anytime;
  final bool remind;

  /// Thời gian biểu chứa lịch mới; null thì theo mặc định của CSDL (thời gian biểu đang bật đầu tiên).
  final int? setId;

  @override
  String toString() =>
      'start:$productId:$timeOfDay:$servings:$validFrom'
      '${validTo == null ? '' : ':to$validTo'}'
      '${weekdays == allWeekdays ? '' : ':w$weekdays'}'
      '${anytime ? ':any' : ''}'
      '${remind ? '' : ':quiet'}'
      '${setId == null || setId == defaultScheduleSetId ? '' : ':set$setId'}';
}
