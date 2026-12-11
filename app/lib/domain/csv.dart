/// Ghi CSV theo RFC 4180 cho bảng tính (đặc tả report-export): dấu phẩy ngăn cột, dấu chấm thập phân, xuống dòng CRLF.
/// Chữ do người dùng nhập bắt đầu bằng `=`, `+`, `-`, `@` thì thêm `'` phía trước để bảng tính không chạy như công thức.
library;

/// Dấu BOM UTF-8 ở đầu tệp để Excel đọc đúng tiếng Việt.
const csvBom = '﻿';

class CsvWriter {
  final _out = StringBuffer();

  /// Một dòng: số ghi bằng [csvNumber], chữ qua [csvText], null là ô trống.
  void row(List<Object?> cells) {
    _out
      ..writeAll(cells.map(_cell), ',')
      ..write('\r\n');
  }

  /// Dòng trống ngăn các phần.
  void blank() => _out.write('\r\n');

  static String _cell(Object? v) => switch (v) {
    null => '',
    final num n => csvNumber(n),
    final bool b => throw ArgumentError.value(b, 'cell', 'Ghi Có/Không bằng chữ'),
    _ => csvText(v.toString()),
  };

  @override
  String toString() => _out.toString();
}

/// Số với dấu chấm thập phân, tối đa 2 chữ số sau dấu chấm, bỏ số 0 thừa ("13.5", "40", "0.25").
String csvNumber(num v) {
  if (v.isNaN || v.isInfinite) return '';
  final r = (v * 100).round() / 100;
  if (r == r.roundToDouble()) return r.round().toString();
  var s = r.toStringAsFixed(2);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Một ô chữ: chặn công thức, đặt trong ngoặc kép khi có dấu phẩy, ngoặc kép hay xuống dòng.
String csvText(String s) {
  var t = s;
  if (t.isNotEmpty && '=+-@\t\r'.contains(t[0])) t = "'$t";
  if (t.contains(RegExp('[",\r\n]'))) return '"${t.replaceAll('"', '""')}"';
  return t;
}
