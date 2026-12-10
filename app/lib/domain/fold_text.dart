/// Đưa chữ tiếng Việt về dạng so khớp được: dùng để nhận tên dòng trên nhãn (viết tiếng Anh hay tiếng Việt) và xếp tên
/// theo bảng chữ cái không phụ thuộc dấu.
library;

/// Bỏ dấu tiếng Việt, chữ thường, gộp khoảng trắng.
String foldVietnamese(String s) {
  const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final lower = s.toLowerCase();
  final out = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  // Chữ có dấu rời (NFD, vd. từ OCR) thì bỏ luôn các dấu kết hợp U+0300 đến U+036F.
  return out.toString().replaceAll(_combiningMarks, '').replaceAll(_spaces, ' ').trim();
}

final _combiningMarks = RegExp(r'[̀-ͯ]');
final _spaces = RegExp(r'\s+');
