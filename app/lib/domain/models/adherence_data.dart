/// Dữ liệu của màn Xem lại lịch uống (đặc tả dose-adherence), do `ScheduleRepository` đọc.
library;

import 'package:journal_db/models.dart';

/// Dữ liệu đọc từ nhật ký cho khoảng 30 ngày tới hôm nay.
typedef AdherenceData = ({
  List<Schedule> schedules,
  List<Occurrence> occurrences,
  List<DoseEntry> doses,
  List<ProductSummary> products,
});

const AdherenceData emptyAdherenceData = (schedules: [], occurrences: [], doses: [], products: []);
