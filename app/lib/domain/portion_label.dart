/// Chữ "số phần + tên khẩu phần" (đặc tả diary-sort, mục B). Tên khẩu phần lấy từ USDA đã gồm số lượng ("1 cốc",
/// "2 tablespoon"), nên khi tên bắt đầu bằng chữ số thì ghi "{số phần} × {tên}" thay vì "2 1 cốc"; một phần thì chỉ
/// ghi tên ("1 cỡ lớn (50 g)", không "1 × 1 cỡ lớn (50 g)"; chủ dự án yêu cầu 09/12/2026).
library;

final _leadingDigit = RegExp(r'^\s*[0-9]');

/// "1 cỡ lớn (50 g)", "2 × 1 cốc (240 g)", "1 Tô", "150 Gram".
String portionLabel(String qty, String unit) {
  if (!_leadingDigit.hasMatch(unit)) return '$qty $unit';
  return qty == '1' ? unit.trim() : '$qty × $unit';
}

final _endsWithGrams = RegExp(r'\(\s*[0-9][0-9.,]*\s*g\)\s*$');

/// Tên khẩu phần đã ghi số gam ở cuối ("1 cốc (240 g)", tên USDA dựng từ 09/12/2026) thì không ghi thêm lần nữa.
bool portionLabelHasGrams(String label) => _endsWithGrams.hasMatch(label);
