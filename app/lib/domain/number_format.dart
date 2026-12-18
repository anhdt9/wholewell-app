/// Định dạng số hiển thị theo kiểu Việt Nam (dấu phẩy thập phân, bỏ số 0 thừa).
library;

/// Từ 100 trở lên làm tròn; từ 10 giữ 1 chữ số thập phân; dưới 10 giữ tối đa 2.
String fmt(double v) {
  if (v >= 100) return v.round().toString();
  if (v >= 10) return v.toStringAsFixed(1).replaceAll('.0', '').replaceAll('.', ',');
  return v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
}

/// Số điền sẵn vào ô nhập để sửa: giữ phần lẻ đã lưu (tối đa 2 chữ số, dấu phẩy thập phân), không làm tròn, không dấu
/// ngăn hàng nghìn (vd. `54,6`, `170,5`, `170`).
String fmtInput(double v) => v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', ',');

/// Số dùng để sửa khẩu phần và lượng trong kho, giữ đủ chữ số đã lưu.
String editableNumber(double value) => value.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');

/// Như [fmt], thêm dấu chấm ngăn hàng nghìn cho số từ 1.000 trở lên (vd. `2.450`).
String fmtGrouped(double v) {
  final s = fmt(v);
  if (v < 1000) return s;
  return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
}

/// Định dạng lượng nước `ml` theo chuẩn số Việt Nam (dấu chấm hàng nghìn, vd. `1.250`).
String fmtWaterMl(double ml) {
  if ((ml - ml.roundToDouble()).abs() < 0.05) {
    final s = ml.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final posFromRight = s.length - i;
      if (i > 0 && posFromRight % 3 == 0 && s[i - 1] != '-') buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }
  return ml.toStringAsFixed(1).replaceAll('.', ',');
}
