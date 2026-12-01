/// Chất vượt giới hạn an toàn người dùng đã đọc trong ngày (đặc tả alerts-improve-1, mục D): lưu trong trạng thái
/// giao diện dạng "{ngày}|{chất},{chất}". Ngày khác thì coi như chưa đọc chất nào.
library;

/// Id chất (theo cờ vượt giới hạn) đã đọc trong ngày [day] (`YYYY-MM-DD`), đọc từ giá trị đã lưu [raw].
Set<String> seenUlIdsFor(String? raw, String day) {
  if (raw == null) return const {};
  final sep = raw.indexOf('|');
  if (sep < 0 || raw.substring(0, sep) != day) return const {};
  return {
    for (final id in raw.substring(sep + 1).split(','))
      if (id.isNotEmpty) id,
  };
}

/// Giá trị lưu cho [ids] đã đọc trong ngày [day].
String encodeSeenUl(String day, Iterable<String> ids) => '$day|${(ids.toSet().toList()..sort()).join(',')}';
