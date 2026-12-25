/// Đưa chữ tiếng Việt về dạng so khớp được: dùng để nhận tên dòng trên nhãn (viết tiếng Anh hay tiếng Việt) và xếp tên
/// theo bảng chữ cái không phụ thuộc dấu.
library;

/// Bỏ dấu tiếng Việt, chữ thường, gộp khoảng trắng.
String foldVietnamese(String s) =>
    // Chữ có dấu rời (NFD, vd. từ OCR) thì bỏ luôn các dấu kết hợp U+0300 đến U+036F.
    foldVietnameseChars(s).replaceAll(_combiningMarks, '').replaceAll(_spaces, ' ').trim();

/// Bỏ dấu và viết thường từng chữ, giữ nguyên độ dài: vị trí trong chuỗi trả về cũng là vị trí trong [s].
String foldVietnameseChars(String s) {
  const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final out = StringBuffer();
  for (final ch in s.split('')) {
    final lower = ch.toLowerCase();
    final i = from.indexOf(lower);
    out.write(i < 0 ? lower[0] : to[i]);
  }
  return out.toString();
}

final _combiningMarks = RegExp(r'[̀-ͯ]');
final _spaces = RegExp(r'\s+');
