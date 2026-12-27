/// Tên dạng chất trên nhãn và dạng được làm nổi bật (đặc tả dang-chat-hap-thu, chủ dự án duyệt 23/12/2026).
///
/// Chữ dạng trên nhãn (`labelForm`) có thể chứa nhiều tên ("Pyridoxal 5-Phosphate, Pyridoxine Hydrochloride"): tách
/// thành từng tên, rồi so mỗi tên với mẫu của gói dữ liệu (`highlightForms`, `formConversions`). Chỉ để hiện: không đổi
/// lượng tính, mức khuyến nghị hay giới hạn an toàn.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'fold_text.dart';

/// Một tên dạng trên nhãn và kết quả so với danh sách của gói.
class FormName {
  const FormName(this.text, {this.highlight, this.conversion});

  /// Tên đúng như nhãn, viết hoa chữ đầu (nhãn hay ghi "thiamine HCl").
  final String text;

  /// Mục làm nổi bật khớp tên; null khi không khớp.
  final HighlightForm? highlight;

  /// Mục chuyển đổi khớp tên (vd. cyanocobalamin); null khi không khớp.
  final FormConversion? conversion;

  bool get highlighted => highlight != null;

  /// Dạng NIH ODS gọi là dạng hoạt động (chỉ những mục này mới được gọi "dạng hoạt động").
  bool get active => highlight?.active ?? false;
}

/// Chuẩn hóa để so mẫu: chữ thường, bỏ dấu, bỏ dấu nháy, đổi gạch nối và dấu câu thành khoảng trắng.
String normalizeFormText(String s) =>
    foldVietnamese(s.replaceAll(_quotes, '').replaceAll(_punct, ' ')).replaceAll(_spaces, ' ').trim();

final _quotes = RegExp("['’‘`´]");
final _punct = RegExp(r'[-–—()\[\],.;:/&+]');
final _spaces = RegExp(r'\s+');

/// Tách chữ dạng trên nhãn thành từng tên: theo dấu phẩy, chấm phẩy, "/", "&", " and ", " · ". Phần chỉ là đuôi muối
/// ("calcium salt", "monohydrate") gộp vào tên đứng trước; bỏ chữ "as" ở đầu và ngoặc bao ngoài.
List<String> splitLabelForm(String labelForm) {
  var s = labelForm.trim();
  if (s.startsWith('(') && s.endsWith(')')) s = s.substring(1, s.length - 1).trim();
  final out = <String>[];
  String? pendingSalt; // đuôi muối đứng đầu ("Calcium Salt, L-Methylfolate"): gộp vào tên sau
  for (final raw in s.split(_separators)) {
    final piece = raw.trim().replaceFirst(_leadingAs, '').trim();
    if (piece.isEmpty) continue;
    if (_saltSuffix.hasMatch(piece)) {
      if (out.isNotEmpty) {
        out[out.length - 1] = '${out.last}, $piece';
      } else {
        pendingSalt = pendingSalt == null ? piece : '$pendingSalt, $piece';
      }
      continue;
    }
    out.add(pendingSalt == null ? piece : '$piece, $pendingSalt');
    pendingSalt = null;
  }
  if (pendingSalt != null) out.add(pendingSalt);
  return out;
}

final _separators = RegExp(r'\s*(?:,|;|/|&|\s·\s|\band\b)\s*', caseSensitive: false);
final _leadingAs = RegExp(r'^as\s+', caseSensitive: false);
final _saltSuffix = RegExp(
  r'^(?:[a-z]+\s+)?(?:salt|hydrate|monohydrate|dihydrate|trihydrate|anhydrous)$',
  caseSensitive: false,
);

final _patternCache = <(String, bool), RegExp>{};

bool _matches(String normalized, String pattern, {bool wholeWord = false}) => _patternCache
    .putIfAbsent((
      pattern,
      wholeWord,
    ), () => RegExp('(?<![a-z0-9])${RegExp.escape(pattern)}${wholeWord ? '(?![a-z0-9])' : ''}'))
    .hasMatch(normalized);

/// Mục làm nổi bật của chất [nutrientId] khớp tên [name]; null khi không khớp hay khớp mẫu loại trừ.
HighlightForm? highlightOf(ReferencePack pack, String nutrientId, String name) {
  final n = normalizeFormText(name);
  for (final h in pack.highlightForms) {
    if (h.nutrientId != nutrientId) continue;
    if (h.exclude.any((p) => _matches(n, p))) continue;
    if (h.patterns.any((p) => _matches(n, p, wholeWord: h.wholeWord.contains(p)))) return h;
  }
  return null;
}

/// Mục chuyển đổi của chất [nutrientId] khớp tên [name]; null khi không khớp.
FormConversion? conversionOf(ReferencePack pack, String nutrientId, String name) {
  final n = normalizeFormText(name);
  for (final c in pack.formConversions) {
    if (c.nutrientId == nutrientId && c.patterns.any((p) => _matches(n, p))) return c;
  }
  return null;
}

/// Các tên trong chữ dạng [labelForm] của chất [nutrientId], kèm kết quả so; rỗng khi nhãn không ghi dạng. Mảnh chỉ là
/// tên chất ("Vitamin B1", "Vitamin B-12", "Vitamin D", "Magnesium", "Chromium") không nói dạng nên bỏ (DSLD hay ghi
/// kèm, thử trên S24 23/12/2026; đặc tả dang-chat-moi-nhom); "Vitamin D3", "D3", "Vitamin K2" là dạng nên giữ.
List<FormName> formNamesOf(ReferencePack pack, String nutrientId, String? labelForm) {
  if (labelForm == null || labelForm.trim().isEmpty) return const [];
  return [
    for (final name in splitLabelForm(labelForm))
      if (!_bareNutrientName.hasMatch(normalizeFormText(name)))
        FormName(
          _displayName(name),
          highlight: highlightOf(pack, nutrientId, name),
          conversion: conversionOf(pack, nutrientId, name),
        ),
  ];
}

/// Mã mục 5-MTHF trong `highlightForms` của gói (kèm mọi tên khác của nó: methylfolate, levomefolate…).
const methylfolateFormId = 'methylfolate';

/// Trong [names] có 5-MTHF.
bool namesMethylfolate(Iterable<FormName> names) => names.any((n) => n.highlight?.id == methylfolateFormId);

final _bareNutrientName = RegExp(
  r'^(?:vitamin (?:a|c|d|e|k|b ?(?:1|2|3|5|6|7|8|9|12))'
  r'|magnesium|calcium|zinc|iron|selenium|iodine|copper|manganese|chromium|potassium|molybdenum|phosphorus)$',
);

String _displayName(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Một dòng dạng dưới dòng chất ở Hôm nay: các tên của một chữ dạng trên nhãn và lượng (cộng mọi lần uống).
class FormLine {
  const FormLine({required this.names, required this.amount});

  final List<FormName> names;

  /// Lượng theo đơn vị của gói dữ liệu (cùng số với phần đóng góp ở Chi tiết chất).
  final double amount;

  bool get hasHighlight => names.any((n) => n.highlighted);
}

/// Các dòng dạng của chất [nutrientId] từ các lần uống [doses] (chỉ lần đã ghi uống): mỗi chữ dạng một dòng, cùng chữ
/// (không phân biệt hoa thường, dấu) từ nhiều sản phẩm thì gộp và cộng lượng, tên lấy theo phần có lượng lớn hơn.
/// Lượng lớn trước. [divisor]: số ngày có ghi khi xem trung bình 7 ngày. Dòng không ghi dạng, hay chỉ ghi tên chất, thì bỏ.
List<FormLine> formLinesFor(ReferencePack pack, String nutrientId, List<DoseEntry> doses, {int divisor = 1}) {
  final byKey = <String, _FormTotal>{};
  for (final d in doses) {
    for (final l in d.lines) {
      final amount = l.amounts[nutrientId] ?? 0;
      final label = l.labelForm?.trim();
      if (amount <= 0 || label == null || label.isEmpty) continue;
      final total = byKey.putIfAbsent(normalizeFormText(label), () => _FormTotal(label));
      total.add(label, amount);
    }
  }
  final d = divisor < 1 ? 1 : divisor;
  final lines = [
    for (final t in byKey.values)
      if (formNamesOf(pack, nutrientId, t.label) case final names when names.isNotEmpty)
        FormLine(names: names, amount: t.amount / d),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
  return List.unmodifiable(lines);
}

class _FormTotal {
  _FormTotal(this.label);
  String label;
  double amount = 0;
  final _byLabel = <String, double>{};

  void add(String l, double a) {
    amount += a;
    final v = _byLabel[l] = (_byLabel[l] ?? 0) + a;
    if (v > (_byLabel[label] ?? 0)) label = l;
  }
}
