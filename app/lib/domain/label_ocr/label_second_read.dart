/// Gộp hai lần đọc chữ của cùng một ảnh nhãn: lần đầu trên cả ảnh, lần hai trên vùng bảng cắt riêng và phóng to khi chữ
/// nhỏ (đặc tả label-reading-accuracy, mục 1). ML Kit thu nhỏ ảnh lớn trước khi đọc và đọc kém chữ nhỏ, nên lần hai
/// thường đọc ra những hàng lần đầu bỏ sót.
///
/// Lần đầu làm gốc. Chất chỉ lần hai đọc ra, hay chỉ lần hai đọc được lượng, thì thêm các hàng của lần hai làm ra dòng
/// đó. Chất cả hai lần cùng đọc ra mà lượng khác nhau thì hàng có lượng của lần đầu thành hàng không chắc (dòng cần
/// kiểm, trừ khi khớp số %).
library;

import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

/// Kết quả gộp: các hàng đưa vào bộ đọc nhãn, chỉ số hàng không chắc, và mỗi hàng lấy từ lần đọc nào, hàng thứ mấy.
class SecondReadMerge {
  final List<String> lines;
  final Set<int> uncertainLines;

  /// Cùng thứ tự với [lines]: (lần đọc 0 hay 1, chỉ số hàng trong lần đọc đó).
  final List<(int, int)> sources;

  /// Hàng trong [lines] lấy từ lần đọc thứ hai → hàng đầu tiên của ảnh (0).
  Map<int, int> get rereadLines => {
    for (final (i, (pass, _)) in sources.indexed)
      if (pass == 1) i: 0,
  };
  const SecondReadMerge(this.lines, this.uncertainLines, this.sources);
}

abstract final class LabelSecondRead {
  static SecondReadMerge merge(
    List<String> first,
    Set<int> firstUncertain,
    List<String> second,
    Set<int> secondUncertain,
  ) {
    final sources = [for (var i = 0; i < first.length; i++) (0, i)];
    if (second.isEmpty) return SecondReadMerge(first, firstUncertain, sources);
    final a = SupplementLabelParser.parsePackage(first, uncertainRows: firstUncertain).ingredients;
    final b = SupplementLabelParser.parsePackage(second, uncertainRows: secondUncertain).ingredients;
    final byKey = <String, List<ParsedIngredientLine>>{};
    for (final q in b) {
      final k = _key(q);
      if (k != null) (byKey[k] ??= []).add(q);
    }
    // Vitamin E "d" hay "dl" (`DlAlphaCheck`): lần đầu nhìn ảnh không rõ thì theo lần hai, nhìn trên ảnh đã phóng; lần
    // đầu ra "d" mà lần hai ra "dl" thì không rõ.
    final forms = {for (final q in byKey['vitE'] ?? const <ParsedIngredientLine>[]) q.form};
    final base = switch (forms.singleOrNull) {
      NutrientForm.natural2r => [for (final l in first) l.replaceAll(_unclearPrefixRe, '-')],
      NutrientForm.synthetic2r => [
        for (final l in first)
          l.replaceAll(_unclearPrefixRe, 'l-').replaceAllMapped(_naturalPrefixRe, (m) => '${m[0]}$unreadableChar'),
      ],
      _ => first,
    };
    final uncertain = {...firstUncertain};
    final firstKeys = <String>{};
    for (final p in a) {
      final k = _key(p);
      if (k == null) continue;
      final others = byKey[k];
      final amount = p.amount;
      if (amount != null || !(others?.any((q) => q.amount != null) ?? false)) firstKeys.add(k);
      if (others == null || amount == null || p.rawRows.isEmpty) continue;
      if (!others.any((q) => _same(q, p.unit, amount))) uncertain.add(p.rawRows.last);
    }
    // Hàng nêu dạng ở dưới một chất có thể kèm lượng của chất khác (bảng hai cột): không thêm, để chất kia không thành hai
    // dòng.
    final amountRows = {
      for (final q in b)
        if (q.rawRows.isNotEmpty) q.rawRows.last,
    };
    final picked = <int>{
      for (final q in b)
        if (_key(q) case final k? when !firstKeys.contains(k))
          ...q.rawRows.where((j) => j <= q.rawRows.last || !amountRows.contains(j)),
    }.toList()..sort();
    final lines = [...base];
    for (final j in picked) {
      if (secondUncertain.contains(j)) uncertain.add(lines.length);
      lines.add(second[j]);
      sources.add((1, j));
    }
    return SecondReadMerge(lines, uncertain, sources);
  }

  static final _unclearPrefixRe = RegExp('$unreadableChar[-–— ]*');
  static final _naturalPrefixRe = RegExp(r'\bd(?=[- ]alpha)', caseSensitive: false);

  /// Axit folic và folate là một chất khi so hai lần đọc.
  static String? _key(ParsedIngredientLine p) => p.nutrientId == 'folicAcid' ? 'folate' : p.nutrientId;

  static bool _same(ParsedIngredientLine q, LabelUnit? unit, double amount) {
    final x = q.amount;
    return x != null && q.unit == unit && (x - amount).abs() <= 0.01 * amount;
  }
}
