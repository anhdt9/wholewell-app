/// Ngày giờ dạng `dd/MM/yyyy HH:mm` theo giờ máy (lần sao lưu, ngày đồng ý).
String fmtBackupDateTime(DateTime t) {
  final l = t.toLocal();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(l.day)}/${p(l.month)}/${l.year} ${p(l.hour)}:${p(l.minute)}';
}
