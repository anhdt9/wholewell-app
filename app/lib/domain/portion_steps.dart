/// Bước của nút − / + khi chọn số lượng món (màn Khẩu phần, Sửa món). Hàm thuần, giữ đúng bước cũ của hai màn.
library;

import 'number_input.dart';

/// Gram hoặc ml: dưới 100 bước 10, từ 100 bước 50; không xuống dưới 10 (và không xuống dưới 100 khi đang trên 100).
double stepGramQty(double qty, int dir) {
  if (dir > 0) return qty < 100 ? qty + 10 : qty + 50;
  if (qty > 100) return (qty - 50) < 100 ? 100 : qty - 50;
  return (qty - 10) < 10 ? 10 : qty - 10;
}

/// Khẩu phần (bát, đĩa…): bước 0,5, không xuống dưới 0,5.
double stepServingQty(double qty, int dir) => (qty + dir * 0.5) < 0.5 ? 0.5 : qty + dir * 0.5;

/// Món đã lưu theo đơn vị trên nhãn: g, gram, ml theo bước gram; đơn vị đếm bước 0,5 (nhãn dưới 5) hoặc 1.
double stepLabelQty(double qty, int dir, {required String unit, required double labelBasisQty}) {
  final u = unit.toLowerCase();
  if (u == 'g' || u == 'gram' || u == 'ml') {
    if (dir > 0) return qty < 100 ? qty + 10 : qty + 50;
    return qty > 100 ? (qty - 50).clamp(100, double.infinity) : (qty - 10).clamp(10, double.infinity);
  }
  final step = labelBasisQty < 5 ? 0.5 : 1.0;
  return (qty + dir * step).clamp(step, double.infinity);
}

/// Số lượng gõ tay: dấu phẩy thập phân được; không hợp lệ hoặc ≤ 0 thì 0 (nút Lưu khóa).
double parseQty(String raw) {
  final v = parseNumberInput(raw);
  return (v != null && v.isFinite && v > 0) ? v : 0;
}
