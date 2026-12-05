/// Ghi lần uống từ nút "Đã uống" trên thông báo nhắc giờ (đặc tả notification-log-dose). Dùng chung cho app đang chạy
/// (`AppCoordinator`) và phần ghi nền khi app đã đóng (`runReminderLogWorker`); sheet Đến giờ uống dùng chung cách
/// chọn lần cần ghi.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:journal_db/models.dart';

import '../../data/repositories/schedule_repository.dart';
import '../../data/repositories/supplement_dose_repository.dart';
import '../../data/services/notification_service.dart';
import 'reminder_sync_use_case.dart';

/// Ngày của lần nhắc ở [timeOfDay] khi thông báo không mang ngày (hiện trước bản có trường này): lúc [now] giờ nhắc
/// chưa tới trong ngày thì là hôm qua.
String reminderDayFor(DateTime now, int timeOfDay) {
  final due = now.hour * 60 + now.minute >= timeOfDay;
  return dayKey(due ? now : DateTime(now.year, now.month, now.day - 1));
}

/// Lịch của thông báo (giờ [timeOfDay], trong [scheduleIds] nếu có) chưa đánh dấu trong ngày của [data].
List<Schedule> pendingReminderSchedules(ScheduleDay data, {required int timeOfDay, List<int> scheduleIds = const []}) {
  final marked = {for (final o in data.occurrences) o.scheduleId};
  return [
    for (final s in data.schedules)
      if (s.timeOfDay == timeOfDay && (scheduleIds.isEmpty || scheduleIds.contains(s.id)) && !marked.contains(s.id)) s,
  ];
}

/// Kết quả một yêu cầu ghi. `confirmCount`: số lần vừa ghi cần báo "Đã ghi" trên thông báo của giờ nhắc; 0 khi không
/// ghi gì, hoặc thông báo cảnh báo đã báo việc ghi.
typedef ReminderLogOutcome = ({ReminderLogResult result, int confirmCount});

/// Chưa ghi được lần uống nào.
const ReminderLogOutcome reminderLogFailed = (result: ReminderLogResult.failed, confirmCount: 0);

class LogReminderDosesUseCase {
  LogReminderDosesUseCase({
    required ScheduleRepository schedules,
    required SupplementDoseRepository doses,
    required NotificationService notifications,
    DateTime Function()? now,
  }) : _schedules = schedules,
       _doses = doses,
       _notifications = notifications,
       _now = now ?? (() => clock.now());

  final ScheduleRepository _schedules;
  final SupplementDoseRepository _doses;
  final NotificationService _notifications;
  final DateTime Function() _now;

  /// Ghi mọi lần chưa đánh dấu của thông báo trong một giao dịch, giờ uống là lúc bấm. Không ném lỗi: lỗi nào cũng
  /// thành [reminderLogFailed] để phần Android báo người dùng.
  Future<ReminderLogOutcome> log(ReminderLogRequest request) async {
    try {
      return await _log(request);
    } on Object {
      return reminderLogFailed;
    }
  }

  Future<ReminderLogOutcome> _log(ReminderLogRequest r) async {
    final data = await _schedules.readDay(r.day);
    final pending = pendingReminderSchedules(data, timeOfDay: r.timeOfDayMinutes, scheduleIds: r.scheduleIds);
    if (pending.isEmpty) return (result: ReminderLogResult.nothingToLog, confirmCount: 0);
    // Quá hạn thì phần Android đã báo "Chưa ghi được": không ghi nữa.
    if (_now().isAfter(r.deadline)) return reminderLogFailed;
    final result = await _doses.recordScheduledDoses(
      items: [for (final s in pending) (schedule: s, day: r.day)],
      at: r.tappedAt,
      // Người dùng không thấy bảng phản hồi: thẻ và huy hiệu chuông của chất mới vượt ở Hôm nay phải còn.
      feedbackShown: false,
    );
    switch (result) {
      case Ok(value: DoseLogged(:final feedback)) when !feedback.failed:
        final alerted = await _afterLogged(newUlFlags: feedback.newUlFlags.isNotEmpty);
        return (result: ReminderLogResult.logged, confirmCount: alerted ? 0 : pending.length);
      case Ok(value: DoseNeedsExpiredChoice()):
        return (result: ReminderLogResult.needsExpiredChoice, confirmCount: 0);
      case Ok() || Err():
        return reminderLogFailed;
    }
  }

  /// Báo cảnh báo mới (nếu có) và các lịch đã đánh dấu hôm nay để chuông bỏ qua. Lần uống đã ghi: lỗi ở đây không đổi
  /// kết quả. true: đã gửi thông báo cảnh báo (kèm dòng báo đã ghi).
  Future<bool> _afterLogged({required bool newUlFlags}) async {
    var alerted = false;
    if (newUlFlags) {
      try {
        await _notifications.showUlAlertNotice(doseLogged: true);
        alerted = true;
      } on Object {
        // Cảnh báo vẫn hiện ở màn Hôm nay khi mở app; việc ghi vẫn được xác nhận trên thông báo nhắc.
      }
    }
    try {
      final today = dayKey(_now());
      final data = await _schedules.readDay(today);
      await _notifications.markHandled(today, ReminderSyncUseCase.handledIds(data.occurrences));
    } on Object {
      // Chuông còn lại của hôm nay có thể nhắc lại lần đã ghi; bấm vào thì không ghi thêm.
    }
    return alerted;
  }
}
