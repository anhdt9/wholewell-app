/// Ghi nền khi bấm "Đã uống" lúc app đã đóng (đặc tả notification-log-dose, ADR 0016): Android mở engine không giao
/// diện chạy `reminderLogMain`. Mỗi lượt mở CSDL, ghi hết các yêu cầu đang chờ, đóng CSDL rồi báo hết việc.
library;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../data/repositories/schedule_repository.dart';
import '../data/repositories/supplement_dose_repository.dart';
import '../data/repositories/water_schedule_repository.dart';
import '../data/services/journal_db_service.dart';
import '../data/services/notification_service.dart';
import '../domain/use_cases/log_reminder_doses_use_case.dart';
import '../domain/use_cases/log_reminder_water_use_case.dart';

Future<void> runReminderLogWorker({
  required NotificationService notifications,
  required Future<ReferencePack> Function() loadPack,
  required Future<JournalDbService> Function() createDb,
}) async {
  do {
    await _drain(notifications, loadPack, createDb);
  } while (await notifications.finishBackgroundLog());
}

Future<void> _drain(
  NotificationService notifications,
  Future<ReferencePack> Function() loadPack,
  Future<JournalDbService> Function() createDb,
) async {
  JournalDbService? db;
  ScheduleRepository? schedules;
  WaterScheduleRepository? water;
  LogReminderDosesUseCase? useCase;
  LogReminderWaterUseCase? waterUseCase;
  try {
    try {
      final pack = await loadPack();
      db = await createDb();
      if (await db.open() is Opened) {
        schedules = CachedScheduleRepository(db);
        useCase = LogReminderDosesUseCase(
          schedules: schedules,
          doses: JournalSupplementDoseRepository(db: db, pack: pack),
          notifications: notifications,
        );
        water = CachedWaterScheduleRepository(db);
        waterUseCase = LogReminderWaterUseCase(water: water);
      }
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'reminder_log_worker');
      // Không mở được CSDL: mọi yêu cầu báo chưa ghi được.
    }
    for (
      var request = await notifications.takeReminderLogRequest();
      request != null;
      request = await notifications.takeReminderLogRequest()
    ) {
      final outcome = request.waterSlotId == null
          ? (useCase == null ? reminderLogFailed : await useCase.log(request))
          : (waterUseCase == null ? reminderLogFailed : await waterUseCase.log(request));
      await notifications.completeReminderLogRequest(request.id, outcome.result, confirmCount: outcome.confirmCount);
    }
  } finally {
    await _close(schedules, water, db);
  }
}

/// Đóng kết nối trước khi báo hết việc: app mở sau đó không gặp kết nối thứ hai.
Future<void> _close(ScheduleRepository? schedules, WaterScheduleRepository? water, JournalDbService? db) async {
  try {
    await schedules?.dispose();
    await water?.dispose();
    await db?.journal?.close();
    await db?.dispose();
  } on Object catch (e, st) {
    ErrorReporter.report(e, st, source: 'reminder_log_worker');
    // Tiến trình sắp kết thúc: SQLite chế độ WAL không mất dữ liệu đã ghi.
  }
}
