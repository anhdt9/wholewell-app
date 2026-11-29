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
