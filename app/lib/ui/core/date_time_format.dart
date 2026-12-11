import '../../l10n/app_localizations.dart';

/// `dd/MM` của [day] (`YYYY-MM-DD`); khác năm của [now] thì `dd/MM/yyyy`.
String fmtDayMonth(String day, DateTime now) {
  final p = day.split('-');
  final short = '${p[2]}/${p[1]}';
  return p[0] == '${now.year}'.padLeft(4, '0') ? short : '$short/${p[0]}';
}

/// Khoảng ngày "08/12–14/12" từ [start] tới [end] (chỉ ngày); ngày khác năm của [now] ghi cả năm.
String activityRangeLabel(DateTime start, DateTime end, DateTime now) {
  String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return '${fmtDayMonth(key(start), now)}–${fmtDayMonth(key(end), now)}';
}

/// "Hôm qua, thứ sáu 04/12" hoặc "Thứ năm 03/12": đầu nhóm ngày của [day] (`YYYY-MM-DD`).
String dayWithWeekdayTitle(AppLocalizations l10n, String day, DateTime now) {
  final d = DateTime.parse(day);
  final weekday = l10n.weekdayName('d${d.weekday}');
  final date = fmtDayMonth(day, now);
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  if (d.year == yesterday.year && d.month == yesterday.month && d.day == yesterday.day) {
    return l10n.dayYesterdayWithWeekday(weekday, date);
  }
  final text = l10n.dayWithWeekday(weekday, date);
  return '${text.substring(0, 1).toUpperCase()}${text.substring(1)}';
}

/// Như [dayWithWeekdayTitle] nhưng chữ đầu viết thường, để đặt giữa câu.
String dayWithWeekdayInline(AppLocalizations l10n, String day, DateTime now) {
  final text = dayWithWeekdayTitle(l10n, day, now);
  return '${text.substring(0, 1).toLowerCase()}${text.substring(1)}';
}

/// Ngày `YYYY-MM-DD` của gói dữ liệu (ngày tra nguồn) thành `dd/MM/yyyy`; chuỗi khác cách ghi này giữ nguyên.
String fmtIsoDate(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso.trim());
  return m == null ? iso : '${m[3]}/${m[2]}/${m[1]}';
}

/// Ngày giờ dạng `dd/MM/yyyy HH:mm` theo giờ máy (lần sao lưu, ngày đồng ý).
String fmtBackupDateTime(DateTime t) {
  final l = t.toLocal();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(l.day)}/${p(l.month)}/${l.year} ${p(l.hour)}:${p(l.minute)}';
}

/// Số phút trong ngày dạng `HH:mm` (lấy theo vòng 24 giờ).
String formatMinutesHhMm(int minutes) {
  final m = ((minutes % 1440) + 1440) % 1440;
  final h = (m ~/ 60).toString().padLeft(2, '0');
  final mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}
