/// Báo cáo ngày và 7 ngày (ADR 0015, PR 5a-3c): JournalDay + Settings (hồ sơ). Không giữ state.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../../data/repositories/journal_day_repository.dart';
import '../latest_ul_crossing.dart';

class DailyReportUseCase {
  const DailyReportUseCase(this.pack);

  final ReferencePack pack;

  /// Báo cáo của ngày trong [data] (kèm trung bình 7 ngày cho cờ vượt giới hạn).
  DailyReport daily(Profile profile, DayJournalData data) => dailyReport(
    pack,
    profile,
    intakeItemsFor(data.foods, data.doses),
    workouts: [for (final w in data.workouts) w.workout],
    last7Days: data.last7,
    workouts7: data.workouts7,
  );

  /// Trong [flags] (cờ vượt giới hạn trong ngày của [data]), cờ của chất bắt đầu vượt muộn nhất.
  UlFlag? latestUlFlag(Profile profile, DayJournalData data, List<UlFlag> flags) =>
      latestUlCrossing(pack, profile, intakeItemsFor(data.foods, data.doses), flags);

  /// Trung bình 7 ngày tới ngày trong [data].
  PeriodReport period7(Profile profile, DayJournalData data) =>
      averageReport(pack, profile, data.last7, workouts7: data.workouts7);
}
