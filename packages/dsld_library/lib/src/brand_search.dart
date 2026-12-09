/// Gợi ý tên hãng từ cột `brand_name` của thư viện DSLD (đặc tả brand-suggest): khớp đầu tên trước, rồi khớp đầu một từ
/// trong tên; trong mỗi nhóm xếp theo bảng chữ cái. Không phân biệt hoa thường, bỏ dấu tiếng Việt. Không xếp theo độ phổ
/// biến hay chất lượng của hãng.
library;

/// Một hãng khớp chữ đã gõ: phần khớp là `brand.substring(matchStart, matchStart + matchLength)`.
class DsldBrandMatch {
  const DsldBrandMatch({required this.brand, required this.matchStart, required this.matchLength, required this.exact});

  final String brand;
  final int matchStart;
  final int matchLength;

  /// Tên hãng trùng hẳn chữ đã gõ (không phân biệt hoa thường, dấu).
  final bool exact;

  @override
  String toString() => 'DsldBrandMatch($brand, $matchStart+$matchLength${exact ? ', exact' : ''})';
}

const _viFrom = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ’‘';
const _viTo = "aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd''";

/// Chữ thường, bỏ dấu tiếng Việt, nháy cong thành nháy thẳng. Đổi từng ký tự một nên giữ nguyên độ dài: vị trí khớp
/// trong chữ đã đổi cũng là vị trí trong tên gốc.
String foldBrandText(String s) {
  final out = StringBuffer();
  for (final unit in s.split('')) {
    final lower = unit.toLowerCase();
    // Chữ đổi sang chữ thường thành nhiều ký tự (hiếm, vd. 'İ'): giữ ký tự gốc để không lệch vị trí.
    final ch = lower.length == unit.length ? lower : unit;
    final i = _viFrom.indexOf(ch);
    out.write(i < 0 ? ch : _viTo[i]);
  }
  return out.toString();
}

final _combiningMarks = RegExp(r'[̀-ͯ]');
final _spaces = RegExp(r'\s+');

/// Chữ đã gõ để tìm: như [foldBrandText], bỏ dấu rời (chữ dựng sẵn từ bàn phím hay OCR), gộp khoảng trắng.
String foldBrandQuery(String s) => foldBrandText(s).replaceAll(_combiningMarks, '').replaceAll(_spaces, ' ').trim();

bool _isWordChar(int codeUnit) =>
    (codeUnit >= 0x30 && codeUnit <= 0x39) || (codeUnit >= 0x61 && codeUnit <= 0x7a) || codeUnit > 0x7f;

/// Danh sách hãng đã đổi chữ sẵn, xếp theo bảng chữ cái. Tên chỉ khác chữ hoa/thường hay khoảng trắng (vd. "NOW" và
/// "Now") giữ một tên, tên đứng trước theo mã ký tự; tên khác chữ (vd. "Sports Research" và "SportsResearch") giữ cả hai.
class DsldBrandIndex {
  DsldBrandIndex(Iterable<String> brands) {
    final byKey = <String, String>{};
    for (final raw in brands) {
      final brand = raw.trim();
      if (brand.isEmpty) continue;
      final key = foldBrandText(brand).replaceAll(_spaces, ' ');
      final kept = byKey[key];
      if (kept == null || brand.compareTo(kept) < 0) byKey[key] = brand;
    }
    _entries = [for (final e in byKey.entries) (brand: e.value, folded: foldBrandText(e.value))]
      ..sort((a, b) => a.folded != b.folded ? a.folded.compareTo(b.folded) : a.brand.compareTo(b.brand));
  }

  late final List<({String brand, String folded})> _entries;

  /// Số hãng trong danh sách.
  int get length => _entries.length;

  /// Tối đa [limit] hãng khớp [query] (ít nhất 2 ký tự sau khi gộp khoảng trắng): tên bắt đầu bằng chữ đã gõ trước,
  /// rồi tên có một từ bắt đầu bằng chữ đã gõ (vd. "research" ra "Sports Research").
  List<DsldBrandMatch> search(String query, {int limit = 6}) {
    final q = foldBrandQuery(query);
    if (limit <= 0 || q.length < 2) return const [];
    final starts = <DsldBrandMatch>[];
    final words = <DsldBrandMatch>[];
    for (final e in _entries) {
      final at = _wordStartIndex(e.folded, q);
      if (at < 0) continue;
      final match = DsldBrandMatch(
        brand: e.brand,
        matchStart: at,
        matchLength: q.length,
        exact: at == 0 && e.folded.length == q.length,
      );
      if (at == 0) {
        starts.add(match);
        if (starts.length >= limit) break;
      } else if (words.length < limit) {
        words.add(match);
      }
    }
    return [...starts, ...words].take(limit).toList(growable: false);
  }

  /// Vị trí đầu tiên mà [q] khớp ở đầu tên hoặc đầu một từ trong [folded]; -1 khi không có.
  static int _wordStartIndex(String folded, String q) {
    var at = folded.indexOf(q);
    while (at >= 0) {
      if (at == 0 || !_isWordChar(folded.codeUnitAt(at - 1))) return at;
      at = folded.indexOf(q, at + 1);
    }
    return -1;
  }
}
