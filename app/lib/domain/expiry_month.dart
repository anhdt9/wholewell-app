/// Hạn dùng theo tháng ghi trên hộp.
library;

/// Kiểm hợp lệ `MM/YYYY` (tháng `01..12`, năm 4 chữ số) và chuyển sang `YYYY-MM`; ô trống là hợp lệ, không có hạn.
({bool ok, String? yyyyMm}) parseExpiryMmYyyy(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return (ok: true, yyyyMm: null);
  final m = RegExp(r'^(\d{2})/(\d{4})$').firstMatch(t);
  if (m == null) return (ok: false, yyyyMm: null);
  final month = int.parse(m.group(1)!);
  if (month < 1 || month > 12) return (ok: false, yyyyMm: null);
  return (ok: true, yyyyMm: '${m.group(2)}-${m.group(1)}');
}
