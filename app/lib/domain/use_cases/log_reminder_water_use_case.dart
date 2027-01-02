/// Nhắc uống nước (đặc tả water-schedule, PR 3): các giờ cần nhắc và dấu hôm nay cho phần Android; ghi nước từ nút
/// "Đã uống" trên thông báo. Dùng chung cho app đang chạy (`AppCoordinator`) và phần ghi nền (`runReminderLogWorker`).
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';

import '../../data/repositories/water_schedule_repository.dart';
import '../../data/services/notification_service.dart';
import '../schedule_phase.dart';
import 'log_reminder_doses_use_case.dart' show ReminderLogOutcome, reminderLogFailed;

/// Các giờ của thời gian biểu cho phần Android; [amountText] định dạng lượng hiện trên thông báo ("200 ml").
List<WaterReminderSlot> waterReminderSlots(WaterSchedule schedule, {required String Function(double ml) amountText}) =>
    [
      for (final s in schedule.slots)
        (slotId: s.id, timeOfDayMinutes: s.timeOfDay, amountText: amountText(s.ml), startsOn: s.startsOn),
    ];

/// Mã các giờ đã đánh dấu (uống hoặc bỏ qua) trong [day], xếp tăng: chuông của ngày đó bỏ qua.
List<int> waterHandledIds(List<WaterOccurrence> occurrences, String day) => ({
  for (final o in occurrences)
    if (o.day == day) o.slotId,
}.toList()..sort());

class LogReminderWaterUseCase {
  LogReminderWaterUseCase({required WaterScheduleRepository water, DateTime Function()? now})
    : _water = water,
      _now = now ?? (() => clock.now());

  final WaterScheduleRepository _water;
  final DateTime Function() _now;

  /// Ghi lượng của giờ trên thông báo, đúng giờ hẹn ([doseTimeAtTap]) của ngày nhắc (bấm sau nửa đêm thì vẫn là
  /// hôm qua). Đã đánh dấu rồi thì không ghi thêm. Không ném lỗi: lỗi nào cũng thành [reminderLogFailed] để phần Android
  /// báo người dùng.
  Future<ReminderLogOutcome> log(ReminderLogRequest request) async {
    try {
      final slotId = request.waterSlotId;
      // Quá hạn thì phần Android đã báo "Chưa ghi được": không ghi nữa.
      if (slotId == null || _now().isAfter(request.deadline)) return reminderLogFailed;
      final at = doseTimeAtTap(timeOfDay: request.timeOfDayMinutes, day: request.day, now: request.tappedAt);
      return switch (await _water.logSlot(slotId, day: request.day, at: at)) {
        Ok(value: null) => (result: ReminderLogResult.nothingToLog, confirmCount: 0),
        Ok() => (result: ReminderLogResult.logged, confirmCount: 1),
        Err() => reminderLogFailed,
      };
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'log_reminder_water_use_case');
      return reminderLogFailed;
    }
  }
}
