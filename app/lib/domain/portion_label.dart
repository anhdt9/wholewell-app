/// Chữ "số phần + tên khẩu phần" (đặc tả diary-sort, mục B). Tên khẩu phần lấy từ USDA đã gồm số lượng ("1 (cup)",
/// "2 tablespoon"), nên khi tên bắt đầu bằng chữ số thì ghi "{số phần} × {tên}" thay vì "1 1 (cup)".
library;

final _leadingDigit = RegExp(r'^\s*[0-9]');

/// Số phần [qty] (đã định dạng) kèm dấu "×" khi [unit] bắt đầu bằng chữ số; dùng với các mẫu "{qty} {unit}".
String portionQtyText(String qty, String unit) => _leadingDigit.hasMatch(unit) ? '$qty ×' : qty;

/// "1 × 1 (cup)", "2 × 2 tablespoon", "1 Tô", "150 Gram".
String portionLabel(String qty, String unit) => '${portionQtyText(qty, unit)} $unit';

final _endsWithGrams = RegExp(r'\(\s*[0-9][0-9.,]*\s*g\)\s*$');

/// Tên khẩu phần đã ghi số gam ở cuối ("1 cốc (240 g)", tên USDA dựng từ 09/12/2026) thì không ghi thêm lần nữa.
bool portionLabelHasGrams(String label) => _endsWithGrams.hasMatch(label);
