import 'package:journal_db/models.dart';

/// Ngày đầu tiên trong `[from, lastDay]` (gồm cả hai đầu; [lastDay] null: không giới hạn) trúng mặt nạ thứ [weekdays];
/// null khi không có ngày nào, tức lưu thì lịch không có lần nào (rà soát luồng 21/12/2026, mục 5).
String? firstRunDay(int weekdays, String from, String? lastDay) {
  if (weekdays == 0) return null;
  var day = from;
  for (var i = 0; i < 7; i++, day = nextDay(day)) {
    if (lastDay != null && day.compareTo(lastDay) > 0) return null;
    if (weekdayMaskHas(weekdays, day)) return day;
  }
  return null;
}

/// Ngày đầu tiên hai lịch [a], [b] cùng chạy: trong phần giao hai khoảng `[validFrom, validTo)`, trúng thứ của cả hai;
/// null khi không có ngày nào, tức không uống hai lần (rà soát luồng 21/12/2026, mục 6).
String? firstSharedDay(Schedule a, Schedule b) {
  if (a.weekdays & b.weekdays == 0) return null;
  bool ended(Schedule s, String day) => s.validTo != null && s.validTo!.compareTo(day) <= 0;
  var day = a.validFrom.compareTo(b.validFrom) >= 0 ? a.validFrom : b.validFrom;
  for (var i = 0; i < 7 && !ended(a, day) && !ended(b, day); i++, day = nextDay(day)) {
    if (a.runsOn(day) && b.runsOn(day)) return day;
  }
  return null;
}
