/// Đọc số người dùng gõ vào ô nhập, theo cách viết số của người Việt.
library;

final _digits = RegExp(r'^\d+$');
final _spaces = RegExp(r'[\s  ]');

/// Số trong [raw]; null khi trống hoặc không đọc được.
///
/// - Dấu phẩy là dấu thập phân: `1,5` → 1,5.
/// - Dấu chấm đứng trước đúng ba chữ số là dấu ngăn hàng nghìn, như app vẫn hiện (`1.500` → 1500,
///   `1.234.567` → 1234567). Phần trước dấu chấm bắt đầu bằng 0 thì vẫn là thập phân (`0.500` → 0,5).
/// - Dấu chấm khác là dấu thập phân, vì bàn phím số nhiều máy chỉ có dấu chấm: `1.5` → 1,5.
/// - Có cả hai dấu thì dấu đứng sau là dấu thập phân: `1.234,5` và `1,234.5` → 1234,5.
/// - Khoảng trắng bị bỏ qua; dấu trừ ở đầu được giữ để ô tự báo số âm.
double? parseNumberInput(String raw) {
  var s = raw.replaceAll(_spaces, '');
  var sign = 1.0;
  if (s.startsWith('-')) {
    sign = -1;
    s = s.substring(1);
  }
  if (s.isEmpty) return null;

  final lastDot = s.lastIndexOf('.');
  final lastComma = s.lastIndexOf(',');
  String intPart;
  var frac = '';
  if (lastDot >= 0 && lastComma >= 0) {
    final dec = lastDot > lastComma ? '.' : ',';
    final parts = s.split(dec);
    if (parts.length != 2) return null;
    final whole = _ungroup(parts[0], dec == '.' ? ',' : '.');
    if (whole == null) return null;
    intPart = whole;
    frac = parts[1];
  } else if (lastDot < 0 && lastComma < 0) {
    intPart = s;
  } else {
    final sep = lastDot >= 0 ? '.' : ',';
    final parts = s.split(sep);
    if (parts.length > 2 || (sep == '.' && _isGrouped(parts))) {
      final whole = _ungroup(s, sep);
      if (whole == null) return null;
      intPart = whole;
    } else {
      intPart = parts[0];
      frac = parts[1];
    }
  }

  if (intPart.isEmpty && frac.isEmpty) return null;
  if (intPart.isNotEmpty && !_digits.hasMatch(intPart)) return null;
  if (frac.isNotEmpty && !_digits.hasMatch(frac)) return null;
  final v = double.tryParse('${intPart.isEmpty ? '0' : intPart}.${frac.isEmpty ? '0' : frac}');
  return v == null ? null : sign * v;
}

/// `1.234.567` (với [sep] là `.`) → `1234567`; null khi các nhóm không đúng kiểu hàng nghìn.
String? _ungroup(String s, String sep) {
  final parts = s.split(sep);
  if (parts.length == 1) return _digits.hasMatch(s) ? s : null;
  return _isGrouped(parts) ? parts.join() : null;
}

bool _isGrouped(List<String> parts) {
  final head = parts.first;
  if (head.isEmpty || head.length > 3 || head.startsWith('0') || !_digits.hasMatch(head)) return false;
  return parts.skip(1).every((p) => p.length == 3 && _digits.hasMatch(p));
}
