/// Bộ phân tích văn bản OCR trên nhãn thực phẩm bổ sung (thuần Dart, hỗ trợ fuzzy matching).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'label_unit_text.dart';

class ParsedIngredientLine {
  final String rawLine;
  final String? nutrientId;
  final String? freeName;
  final String form;
  final double? amount;

  /// `null` khi nhãn không ghi đơn vị hoặc đơn vị không có trong danh sách: người dùng chọn theo nhãn.
  final LabelUnit? unit;
  final CompoundKind compoundKind;

  /// Dòng AI chưa khớp chữ đọc từ ảnh: người dùng phải kiểm qua bảng sửa dòng.
  final bool needsCheck;

  /// Số trên nhãn có một dấu chấm/phẩy và đúng 3 chữ số sau (vd. `1.000`): đọc là hàng nghìn nhưng có thể là phần
  /// thập phân; người dùng phải kiểm qua bảng sửa dòng.
  final bool ambiguousAmount;

  /// Dòng folate µg DFE: lượng axit folic (µg) nhãn ghi kèm trong ngoặc, vd. "Folate 1700 mcg DFE (1020 mcg folic
  /// acid)"; null khi nhãn không ghi (tái kiểm 03/12/2026, A3).
  final double? folicAcidUg;

  const ParsedIngredientLine({
    required this.rawLine,
    this.nutrientId,
    this.freeName,
    this.form = NutrientForm.unknown,
    this.amount,
    this.unit,
    this.compoundKind = CompoundKind.elemental,
    this.needsCheck = false,
    this.ambiguousAmount = false,
    this.folicAcidUg,
  });

  ParsedIngredientLine copyWith({
    String? form,
    CompoundKind? compoundKind,
    bool? needsCheck,
    bool? ambiguousAmount,
    double? folicAcidUg,
  }) => ParsedIngredientLine(
    rawLine: rawLine,
    nutrientId: nutrientId,
    freeName: freeName,
    form: form ?? this.form,
    amount: amount,
    unit: unit,
    compoundKind: compoundKind ?? this.compoundKind,
    needsCheck: needsCheck ?? this.needsCheck,
    ambiguousAmount: ambiguousAmount ?? this.ambiguousAmount,
    folicAcidUg: folicAcidUg ?? this.folicAcidUg,
  );
}

class ParsedLabelPackage {
  final List<ParsedIngredientLine> ingredients;
  final String? suggestedProductName;
  final double? suggestedBoxRemaining;
  final double? suggestedUnitsPerServing;
  final CountUnit? suggestedCountUnit;
  final List<String> rawLines;

  /// Danh sách có gợi ý của AI trên máy (Gemini Nano).
  final bool fromOnDeviceAi;

  const ParsedLabelPackage({
    required this.ingredients,
    this.suggestedProductName,
    this.suggestedBoxRemaining,
    this.suggestedUnitsPerServing,
    this.suggestedCountUnit,
    this.rawLines = const [],
    this.fromOnDeviceAi = false,
  });
}

/// Phân tích các dòng text OCR thành danh sách dòng thành phần và gợi ý thông tin sản phẩm.
class SupplementLabelParser {
  // Bắt số + đơn vị, kể cả một số lỗi nhận nhầm ký tự phổ biến của OCR (mq/m9 -> mg, meg/ucg -> ug, 1u/lu -> iu).
  // `µ` là U+00B5 (ký tự micro), `μ` là U+03BC (chữ mu Hy Lạp); OCR có thể trả một trong hai.
  // Số: nhiều nhóm hàng nghìn (`1,234,567`, `1.000.000`) trước, rồi số thường, rồi số thập phân thiếu số 0 đầu (`.025`);
  // không bắt đầu giữa một số khác.
  static final _amountUnitRe = RegExp(
    r'(?<!\d)(?<!\d[.,])(\d{1,3}(?:,\d{3}){2,}|\d{1,3}(?:\.\d{3}){2,}|\d+(?:[.,]\d+)?|[.,]\d+)\s*(mcg\s*dfe|µg\s*dfe|μg\s*dfe|ug\s*dfe|mcg\s*rae|µg\s*rae|μg\s*rae|ug\s*rae|mg\s*ne|micrograms?|milligrams?|grams?|international\s+units?|mcg|µg|μg|ug|meg|ucg|pcg|u9|mg|mq|m9|iu|ui|1u|lu|g)(?![a-zA-ZÀ-ỹ])',
    caseSensitive: false,
  );

  static final _packCountRe = RegExp(
    r'\b(\d{1,4})\s*(tablets?|capsules?|capsues|softgels?|sachets?|gummies|viên\s*nang\s*mềm|viên\s*nang|viên|gói)\b',
    caseSensitive: false,
  );

  static final _servingSizeRe = RegExp(
    r'(?:serving\s*size|khẩu\s*phần|mỗi\s*lần\s*uống)[^0-9]{0,12}(\d+(?:[.,]\d+)?)',
    caseSensitive: false,
  );

  /// Chữ đánh dấu tên nguồn trên bảng Supplement Facts, vd. "Calcium (as calcium carbonate)".
  /// Theo 21 CFR 101.36(d) và (b)(2)(ii), lượng ghi khi đó là lượng nguyên tố.
  /// Phải trùng `supplementFactsElemental.markers` trong gói dữ liệu (có test kiểm).
  static const elementalSourceMarkers = ['as', 'from'];

  static const _nutrientPatterns = <(String, List<String>)>[
    // Đường bổ sung (đặc tả ui-fixes-batch-1, mục 4): chỉ "Added Sugars", không nhận "Sugars"/"Total Sugars".
    ('addedSugar', ['added sugars', 'added sugar', 'đường bổ sung', 'đường thêm vào']),
    ('vitA', ['vitamin a', 'vit a', 'retinol', 'retinyl', 'beta-carotene', 'beta carotene']),
    ('vitC', ['vitamin c', 'vit c', 'ascorbic', 'ascorbat']),
    ('vitD', ['vitamin d3', 'vitamin d', 'vit d', 'cholecalciferol', 'ergocalciferol']),
    ('vitE', ['vitamin e', 'vit e', 'tocopherol', 'tocopheryl']),
    ('vitK', ['vitamin k2', 'vitamin k1', 'vitamin k', 'vit k', 'phylloquinone', 'menaquinone']),
    ('vitB12', ['vitamin b12', 'vitamin b-12', 'cobalamin', 'cyanocobalamin', 'methylcobalamin']),
    ('thiamin', ['vitamin b1', 'vitamin b-1', 'thiamin', 'thiamine', 'benfotiamine']),
    ('riboflavin', ['vitamin b2', 'vitamin b-2', 'riboflavin']),
    ('niacin', ['vitamin b3', 'vitamin b-3', 'niacin', 'niacinamide', 'nicotinamide']),
    ('vitB6', ['vitamin b6', 'vitamin b-6', 'pyridoxine', 'pyridoxal']),
    ('folicAcid', ['folic acid', 'axit folic', 'acid folic']),
    ('folate', ['folate', 'methylfolate', 'dfe']),
    ('biotin', ['biotin', 'vitamin b7', 'vitamin b-7']),
    ('pantothenic', ['pantothenic', 'pantothenate', 'vitamin b5', 'vitamin b-5']),
    ('choline', ['choline', 'bitartrate']),
    ('calcium', ['calcium', 'canxi', 'calci']),
    ('iron', ['iron', 'ferrous', 'ferric', 'sắt']),
    ('magnesium', ['magnesium', 'magie', 'magnesi']),
    ('zinc', ['zinc', 'kẽm']),
    ('selenium', ['selenium', 'selen']),
    ('copper', ['copper', 'đồng']),
    ('iodine', ['iodine', 'iốt', 'iod']),
    ('phosphorus', ['phosphorus', 'phốt pho']),
    ('potassium', ['potassium', 'kali']),
    // Vi khoáng thêm ngày 05/12/2026 (trước đó thành dòng tự do nên không kiểm giới hạn); đứng sau để tên đã nhận
    // không đổi.
    ('manganese', ['manganese', 'mangan']),
    ('molybdenum', ['molybdenum', 'molybdate', 'molypden', 'molipden']),
    ('chromium', ['chromium']),
    ('vanadium', ['vanadium', 'vanadyl', 'vanadi']),
    ('nickel', ['nickel', 'niken']),
    ('fluoride', ['fluoride', 'florua']),
    // Chất xơ (đặc tả fiber): dòng tổng và dòng con; [_firstFiberOnly] chỉ giữ dòng đầu.
    ('fiber', ['dietary fiber', 'total fiber', 'soluble fiber', 'fiber', 'fibre', 'chất xơ']),
  ];

  /// Nhãn ghi cả dòng tổng ("Dietary Fiber 6 g") và dòng con ("Soluble Fiber 4 g"): chỉ giữ dòng chất xơ đầu tiên
  /// (dòng tổng đứng trước dòng con theo 21 CFR 101.9), để không cộng hai lần.
  static List<ParsedIngredientLine> _firstFiberOnly(List<ParsedIngredientLine> lines) {
    final out = <ParsedIngredientLine>[];
    var seenFiber = false;
    for (final l in lines) {
      if (l.nutrientId == 'fiber') {
        if (seenFiber) continue;
        seenFiber = true;
      }
      out.add(l);
    }
    return out;
  }

  // Từ đơn dài >= 5 ký tự cho phép fuzzy matching (Levenshtein <= 2 cho >= 7 ký tự, <= 1 cho 5..6 ký tự).
  static const _fuzzyKeywords = <(String, String)>[
    ('calcium', 'calcium'),
    ('magnesium', 'magnesium'),
    ('selenium', 'selenium'),
    ('riboflavin', 'riboflavin'),
    ('thiamine', 'thiamin'),
    ('pyridoxine', 'vitB6'),
    ('cobalamin', 'vitB12'),
    ('cholecalciferol', 'vitD'),
    ('ergocalciferol', 'vitD'),
    ('ascorbic', 'vitC'),
    ('tocopherol', 'vitE'),
    ('tocopheryl', 'vitE'),
    ('niacinamide', 'niacin'),
    ('nicotinamide', 'niacin'),
    ('pantothenic', 'pantothenic'),
    ('biotin', 'biotin'),
    ('phosphorus', 'phosphorus'),
    ('potassium', 'potassium'),
    ('ferrous', 'iron'),
    ('copper', 'copper'),
    ('iodine', 'iodine'),
    ('folate', 'folate'),
    ('retinol', 'vitA'),
  ];

  /// Chỉ cho phép sai một ký tự: hai ký tự thì "Mannanase" (enzym) thành mangan, "Cyrtomium" thành crom.
  static const _oneEditKeywords = ['manganese', 'molybdenum', 'chromium', 'vanadium'];

  /// Khớp theo biểu thức. "boron" không nằm trong tên hợp chất khác ("Boronohexanoic acid"). Chữ Việt ngắn ("bo",
  /// "crom") và clorua (thường chỉ đi kèm: "hydrochloride", "sodium chloride") chỉ nhận khi là tên đứng đầu dòng; "bo"
  /// còn phải đứng trước số hay dấu, nên thảo dược "Huang Bo", "Bo He" không thành bo.
  static final _regexPatterns = <(String, RegExp)>[
    ('boron', RegExp(r'boron(?![a-zA-ZÀ-ỹ])')),
    ('boron', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*bo(?=\s*(?:$|[^a-zA-ZÀ-ỹ\s]))')),
    ('chromium', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*cr[oô]m(?![a-zA-ZÀ-ỹ])')),
    ('chloride', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*(?:chloride|clorua)(?![a-zA-ZÀ-ỹ])')),
    // Natri (rà soát chất lượng 08/12/2026, mục 1): trước đó thành dòng tự do nên không cộng vào giới hạn 2.300 mg.
    // Chỉ khi là tên đứng đầu dòng và không có chữ theo sau, nên tên muối ("Sodium Ascorbate", "Sodium Hyaluronate",
    // "Sodium Chloride") không thành natri; "Sodium (as sodium chloride)" vẫn là natri.
    ('sodium', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*(?:sodium|natri)(?=\s*(?:$|[^a-zA-ZÀ-ỹ\s]))')),
  ];

  /// Hợp chất khoáng có tỷ lệ nguyên tố trong gói: (form, chữ khớp đúng, chữ khớp gần, khoảng cách).
  static const _mineralCompounds = <String, List<(String, List<String>, String, int)>>{
    'calcium': [
      ('calcium_carbonate', ['carbonate', 'carbonat'], 'carbonate', 2),
      ('calcium_citrate', ['citrate', 'citrat'], 'citrate', 1),
    ],
    'iron': [
      ('ferrous_fumarate', ['fumarate', 'fumarat'], 'fumarate', 2),
      ('ferrous_sulfate', ['sulfate', 'sulfat'], 'sulfate', 1),
      ('ferrous_gluconate', ['gluconate', 'gluconat'], 'gluconate', 2),
    ],
  };

  /// Chữ được phép đứng trước tên hợp chất khi dòng ghi tên hợp chất trần (vd. "Calcium carbonate 1250 mg").
  static const _bareCompoundLeadWords = <String, List<String>>{
    'calcium': ['calcium', 'canxi', 'calci'],
    'iron': ['iron', 'ferrous', 'ferric', 'sắt'],
  };

  static const _ignoredHeaderWords = [
    'supplement facts',
    'nutrition facts',
    'thành phần',
    'serving size',
    'servings per',
    'amount per serving',
    'daily value',
    '% dv',
    'directions',
    'cách dùng',
    'hướng dẫn',
    'thực phẩm bảo vệ sức khỏe',
    'natural health products',
    'natural healih products',
  ];

  static final _wordRe = RegExp(r'[a-zA-ZÀ-ỹ0-9]+');

  static int _editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    final prev = List<int>.generate(b.length + 1, (j) => j);
    final curr = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = math.min(math.min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      for (var j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  static bool _fuzzyEquals(String token, String keyword, int limit) {
    if ((token.length - keyword.length).abs() > limit) return false;
    return _editDistance(token, keyword) <= limit;
  }

  static bool _fuzzyContains(String text, String keyword, {int? maxDist}) {
    final limit = maxDist ?? (keyword.length >= 7 ? 2 : 1);
    final tokens = _wordRe.allMatches(text.toLowerCase()).map((m) => m.group(0)!);
    for (final t in tokens) {
      if (_fuzzyEquals(t, keyword, limit)) return true;
    }
    return false;
  }

  /// Số trên nhãn. Phần nguyên là `0` (`0.025`, `0,025`) luôn là số thập phân; `1–3 chữ số` + nhóm 3 chữ số sau dấu
  /// chấm/phẩy (phần nguyên khác 0) đọc là hàng nghìn (xem [_isAmbiguousNumber]).
  static double? _parseNumber(String raw) {
    final s = raw.trim();
    final double? v;
    if (RegExp(r'^[1-9]\d{0,2}(,\d{3})+$').hasMatch(s)) {
      v = double.tryParse(s.replaceAll(',', ''));
    } else if (RegExp(r'^[1-9]\d{0,2}(\.\d{3})+$').hasMatch(s)) {
      v = double.tryParse(s.replaceAll('.', ''));
    } else {
      v = double.tryParse(s.replaceAll(',', '.'));
    }
    return (v != null && v.isFinite) ? v : null;
  }

  /// Đúng một dấu chấm/phẩy và đúng 3 chữ số sau, phần nguyên khác 0 (`1.000`, `2,500`): có thể là hàng nghìn hay phần
  /// thập phân. Nhiều nhóm (`1.000.000`) thì chỉ có thể là hàng nghìn.
  static bool _isAmbiguousNumber(String raw) => RegExp(r'^[1-9]\d{0,2}[.,]\d{3}$').hasMatch(raw.trim());

  /// Đơn vị OCR: bỏ hết khoảng trắng trước khi so, nên `mcgdfe`, `mgne` cũng đọc được.
  static LabelUnit? _ocrUnit(String raw) {
    final u = raw.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    return switch (u) {
      'mcgdfe' || 'µgdfe' || 'μgdfe' || 'ugdfe' => LabelUnit.ugDfe,
      'mcgrae' || 'µgrae' || 'μgrae' || 'ugrae' => LabelUnit.ugRae,
      'mgne' => LabelUnit.mgNe,
      'mg' || 'mq' || 'm9' || 'milligram' || 'milligrams' => LabelUnit.mg,
      'mcg' || 'µg' || 'μg' || 'ug' || 'meg' || 'ucg' || 'pcg' || 'u9' || 'microgram' || 'micrograms' => LabelUnit.ug,
      'iu' || 'ui' || '1u' || 'lu' || 'internationalunit' || 'internationalunits' => LabelUnit.iu,
      'g' || 'gram' || 'grams' => LabelUnit.g,
      _ => null,
    };
  }

  /// Dạng vitamin A theo chữ trên nhãn: chỉ beta-caroten, chỉ retinol, hay hỗn hợp (chưa rõ tỷ lệ: dạng chưa rõ, engine
  /// tính cả vào giới hạn).
  static String _vitAForm(String lower) {
    final beta = lower.contains('beta');
    final retinol = lower.contains('retinyl') || lower.contains('retinol') || lower.contains('preformed');
    if (beta && retinol) return NutrientForm.unknown;
    if (beta) return NutrientForm.betaCarotene;
    if (retinol) return NutrientForm.retinol;
    return NutrientForm.unknown;
  }

  static bool _hasVitAFormWord(String lower) => _vitAForm(lower) != NutrientForm.unknown || lower.contains('beta');

  static final _chunkBreakRe = RegExp(r'[;,]\s+');

  /// Tách [line] tại `;`/`, ` nằm ngoài ngoặc, kể cả trước số (khác [_splitOutsideParens]): mỗi cụm thường là một lượng
  /// kèm chữ mô tả của nó, vd. "Beta-carotene 3000 mcg RAE" | "Retinyl palmitate 500 mcg RAE".
  static List<String> _chunksOutsideParens(String line) {
    final parts = <String>[];
    var start = 0;
    for (final m in _chunkBreakRe.allMatches(line)) {
      final before = line.substring(0, m.start);
      if ('('.allMatches(before).length > ')'.allMatches(before).length) continue;
      parts.add(line.substring(start, m.start));
      start = m.end;
    }
    parts.add(line.substring(start));
    return _joinSameNutrient(parts);
  }

  /// Dạng vitamin A của lượng [amount] [unit] trên dòng nhãn [raw] (tái kiểm 03/12/2026, A2).
  ///
  /// Dòng có nhiều cụm, mỗi cụm một lượng (vd. "Beta-carotene 3000 mcg RAE, Retinyl palmitate 500 mcg RAE"): dạng theo
  /// đúng cụm chứa lượng này, không theo cả dòng (cả dòng có hai dạng thì cả hai lượng thành chưa rõ, tính cả 3.500 µg
  /// vào giới hạn). [context]: chữ dòng trước nêu vitamin A mà chưa có lượng (OCR ngắt dòng ngay sau
  /// "retinyl palmitate,"), luôn xét cùng. Không tách được cụm riêng thì xét cả dòng như trước (thận trọng).
  static String _vitAFormOf(String raw, String segmentLower, double amount, LabelUnit? unit, String context) {
    final chunks = _chunksOutsideParens(raw);
    final amountsPerChunk = [for (final c in chunks) _amountUnitRe.allMatches(c).toList()];
    if (amountsPerChunk.every((ms) => ms.length <= 1)) {
      final hits = [
        for (var k = 0; k < chunks.length; k++)
          if (amountsPerChunk[k].any((m) {
            final a = _parseNumber(m.group(1)!);
            return a != null && _sameAmount(a, amount) && _ocrUnit(m.group(2)!) == unit;
          }))
            chunks[k],
      ];
      if (hits.length == 1) {
        final text = '$context ${hits.single.toLowerCase()}';
        if (_hasVitAFormWord(text)) return _vitAForm(text);
      }
    }
    return _vitAForm('$context $segmentLower ${raw.toLowerCase()}');
  }

  static final _parenGroupRe = RegExp(r'\(([^()]*)\)?');

  /// Lượng axit folic (µg) ghi trong ngoặc của dòng folate trên dòng nhãn [raw], hoặc ở đầu dòng OCR sau [next] khi OCR
  /// tách phần ngoặc sang dòng sau, vd. "(1020 mcg folic acid)", "(folic acid 1020 mcg)". Null khi không có.
  static double? _folicAcidInParens(String raw, String? next) {
    for (final text in [raw, if (next != null && next.trimLeft().startsWith('(')) next]) {
      for (final g in _parenGroupRe.allMatches(text)) {
        final inner = g.group(1)!;
        if (!inner.toLowerCase().contains('folic')) continue;
        final m = _amountUnitRe.firstMatch(inner);
        final amount = m == null ? null : _parseNumber(m.group(1)!);
        if (amount == null || amount <= 0) continue;
        final ug = switch (_ocrUnit(m!.group(2)!)) {
          LabelUnit.ug => amount,
          LabelUnit.mg => amount * 1000,
          _ => null,
        };
        if (ug != null) return ug;
      }
    }
    return null;
  }

  /// Đoạn bắt đầu bằng phần ngoặc đã đóng trước số, vd. "(as retinyl palmitate) 500 mcg RAE": lượng nằm ngoài ngoặc là
  /// một lượng mới của dạng ghi trong ngoặc, không phải ghi lại lượng của dòng trước.
  static bool _quantityAfterParens(String line, RegExpMatch m) {
    if (!line.startsWith('(')) return false;
    final close = line.indexOf(')');
    return close >= 0 && close < m.start;
  }

  /// Chú thích dạng axit folic của dòng folate: "(as folic acid)", "pteroylmonoglutamic acid".
  static final _asFolicAcidRe = RegExp(r'\bas\s+folic\s+acid\b|pteroylmonoglutamic');

  /// Dạng methylfolate (5-MTHF), kể cả tên thương mại trong NIH DSLD: không phải axit folic, nên không thuộc giới hạn
  /// an toàn của folate (NASEM chỉ đặt giới hạn cho axit folic).
  static final _methylFolateRe = RegExp(
    r'methyl\s*-?\s*folate|methyl\s*-?\s*tetra\s*-?\s*(?:hydro\s*-?\s*)?fol|\b(?:l-?|6s-?|5-?)*mthf\b|quatrefolic|metafolin'
    r'|methylated\s+folate',
  );
  static final _folicAcidWordRe = RegExp(r'\bfolic\s+acid\b');

  /// OCR đọc liền "VitaminC", "VitaminB12" (thiếu dấu cách): tách thành "vitamin c" để khớp tên chất, nếu không dòng
  /// thành tên tự do và không kiểm giới hạn (thử trên máy 11/12/2026). Không tách "Vitamina C", "Vitamine C" (tiếng
  /// Tây Ban Nha, Pháp): chữ cái ngay sau "vitamin" ở đó không phải tên chất.
  static final _joinedVitaminRe = RegExp(r'\bvitamin([abcdek](?:-?\d{1,2})?)\b(?!\s+[a-k]\d{0,2}\b)');

  static String? _matchNutrientId(String raw) {
    final lower = raw.replaceAllMapped(_joinedVitaminRe, (m) => 'vitamin ${m[1]}');
    if (lower.contains('dfe') || _methylFolateRe.hasMatch(lower)) return 'folate';
    // "Chất (as nguồn)": chất đứng trước ngoặc là chất của dòng (21 CFR 101.36(d)), vd. "Manganese (as manganese
    // ascorbate)" là mangan, không phải vitamin C của chữ "ascorbate".
    final paren = lower.indexOf('(');
    if (paren > 0) {
      final head = _matchName(lower.substring(0, paren));
      if (head != null) return head;
    }
    return _matchName(lower);
  }

  static String? _matchName(String lower) {
    for (final (nid, keys) in _nutrientPatterns) {
      if (keys.any(lower.contains)) return nid;
    }
    for (final (nid, re) in _regexPatterns) {
      if (re.hasMatch(lower)) return nid;
    }
    // Fuzzy matching cho các lỗi OCR mất/sai 1–2 ký tự.
    for (final (kw, nid) in _fuzzyKeywords) {
      if (_fuzzyContains(lower, kw)) return nid;
    }
    for (final kw in _oneEditKeywords) {
      if (_fuzzyContains(lower, kw, maxDist: 1)) return kw;
    }
    // Tên ngắn 4 ký tự: zinc / iron (chỉ khớp fuzzy khoảng cách 1).
    if (_fuzzyContains(lower, 'zinc', maxDist: 1)) return 'zinc';
    return null;
  }

  /// Chất không có tỷ lệ hợp chất trong gói và không có mức khuyến nghị: dòng ghi tên hợp chất (vd. "Boron Citrate
  /// 200 mg") thì không rõ con số là hợp chất hay nguyên tố (chủ dự án duyệt 05/12/2026).
  static const compoundNameNutrients = {'boron', 'vanadium'};

  static final _compoundNameRe = RegExp(
    'citrat|sulfat|sulphat|vanadyl|vanadate|oxovanad|chelat|glycinat|picolinat|nicotinat|borate|boric|aspartat|'
    'gluconat|malate|orotat|ascorbat|proteinate|amino|oxide|phyto',
  );

  /// Dòng của chất [nutrientId] có thể là khối lượng hợp chất: cần xếp loại theo [classifyMineral].
  static bool _hasCompoundKinds(String? nutrientId) =>
      _mineralCompounds.containsKey(nutrientId) || compoundNameNutrients.contains(nutrientId);

  /// Xếp loại dòng canxi / sắt theo cách ghi trên nhãn (đặc tả Bổ sung 1, mục B1.8):
  /// - `Chất (as/from hợp chất) N`: lượng nguyên tố, giữ dạng (quy tắc lịch như
  ///   "uống canxi carbonat cùng bữa ăn" lọc theo dạng);
  /// - bắt đầu bằng tên hợp chất (`Calcium carbonate 1250 mg`): khối lượng hợp chất;
  /// - có tên hợp chất nhưng không rõ cách ghi: chưa rõ dạng (giới hạn tính thận trọng nhất).
  ///
  /// Bo, vanadi ([compoundNameNutrients]): có chữ tên hợp chất mà không ghi "as/from" hay "nguyên tố" thì chưa rõ dạng.
  static (String form, CompoundKind kind) classifyMineral(
    String? nutrientId,
    String text, {
    bool explicitElemental = false,
  }) {
    if (!_hasCompoundKinds(nutrientId)) return (NutrientForm.unknown, CompoundKind.elemental);
    final lower = text.toLowerCase();
    if (explicitElemental ||
        lower.contains('elemental') ||
        lower.contains('nguyên tố') ||
        _fuzzyContains(lower, 'elemental', maxDist: 2)) {
      return (NutrientForm.unknown, CompoundKind.elemental);
    }

    final compounds = _mineralCompounds[nutrientId];
    if (compounds == null) {
      final match = _compoundNameRe.firstMatch(lower);
      if (match == null) return (NutrientForm.unknown, CompoundKind.elemental);
      final before = [for (final m in _wordRe.allMatches(lower.substring(0, match.start))) m.group(0)!];
      return (
        NutrientForm.unknown,
        before.any(elementalSourceMarkers.contains) ? CompoundKind.elemental : CompoundKind.unknown,
      );
    }

    String? formId;
    var compoundStart = -1;
    for (final m in _wordRe.allMatches(lower)) {
      final token = m.group(0)!;
      for (final (fid, exact, fuzzy, dist) in compounds) {
        if (exact.any(token.contains) || _fuzzyEquals(token, fuzzy, dist)) {
          formId = fid;
          compoundStart = m.start;
          break;
        }
      }
      if (formId != null) break;
    }
    if (formId == null) return (NutrientForm.unknown, CompoundKind.elemental);

    final prefix = lower.substring(0, compoundStart);
    final prefixWords = [for (final m in _wordRe.allMatches(prefix)) m.group(0)!];
    if (prefixWords.any(elementalSourceMarkers.contains)) {
      return (formId, CompoundKind.elemental);
    }
    final leads = _bareCompoundLeadWords[nutrientId] ?? const <String>[];
    final bare =
        !prefix.contains('(') &&
        prefixWords.every((w) => leads.any((l) => w == l || (l.length >= 5 && _fuzzyEquals(w, l, 2))));
    if (bare) return (formId, CompoundKind.compound);
    return (NutrientForm.unknown, CompoundKind.unknown);
  }

  static final _segmentBreakRe = RegExp(r'[;,]\s+(?=[a-zA-ZÀ-ỹ(])');

  /// Tách [line] tại `;`/`, ` (theo [_segmentBreakRe]) nằm ngoài mọi cặp ngoặc.
  static List<String> _splitOutsideParens(String line) {
    final parts = <String>[];
    var start = 0;
    for (final m in _segmentBreakRe.allMatches(line)) {
      final before = line.substring(0, m.start);
      final depth = '('.allMatches(before).length - ')'.allMatches(before).length;
      if (depth > 0) continue;
      parts.add(line.substring(start, m.start));
      start = m.end;
    }
    parts.add(line.substring(start));
    return parts;
  }

  /// Nối đoạn không có số mà nêu một chất với đoạn sau nêu cùng chất đó, vd. "Vitamin A as retinyl palmitate" +
  /// "beta-carotene 5000 mcg RAE": là các dạng của cùng một dòng thành phần, tách ra thì mất phần retinol.
  static List<String> _joinSameNutrient(List<String> parts) {
    final out = <String>[];
    for (final part in parts) {
      if (out.isNotEmpty) {
        final prev = out.last;
        final prevNid = _matchNutrientId(prev.toLowerCase());
        if (prevNid != null && !_amountUnitRe.hasMatch(prev) && _matchNutrientId(part.toLowerCase()) == prevNid) {
          out[out.length - 1] = '${prev.trimRight()}, ${part.trim()}';
          continue;
        }
      }
      out.add(part);
    }
    return out;
  }

  /// Các đoạn kèm chỉ số dòng OCR gốc chứa đoạn đó.
  static List<(String, int)> _splitSegmentsIndexed(List<String> rawLines) {
    final segments = <(String, int)>[];
    for (var ri = 0; ri < rawLines.length; ri++) {
      final t = rawLines[ri].trim();
      if (t.isEmpty) continue;
      // Tách theo dấu `;` hoặc `, ` (không cắt dấu phẩy hàng nghìn như `1,250`, không cắt trong ngoặc như
      // "Vitamin A (as retinyl palmitate, beta-carotene)": cắt thì mất ngữ cảnh dạng của chất).
      final parts = _joinSameNutrient(_splitOutsideParens(t));
      for (final part in parts) {
        final p = part.trim();
        if (p.isEmpty) continue;
        final matches = _amountUnitRe.allMatches(p).toList();
        if (matches.length <= 1) {
          segments.add((p, ri));
        } else {
          // Nhiều cặp số + đơn vị nối liền không dấu phẩy: cắt ngay sau mỗi đơn vị.
          var start = 0;
          for (final m in matches) {
            final slice = p.substring(start, m.end).trim();
            if (slice.isNotEmpty) segments.add((slice, ri));
            start = m.end;
          }
          final tail = p.substring(start).trim();
          if (tail.isNotEmpty && RegExp(r'[a-zA-ZÀ-ỹ]{2,}').hasMatch(tail)) {
            segments.add((tail, ri));
          }
        }
      }
    }
    return segments;
  }

  static ParsedLabelPackage parsePackage(List<String> rawLines) {
    final indexed = _splitSegmentsIndexed(rawLines);
    final lines = [for (final (seg, _) in indexed) seg];
    final ingredients = <ParsedIngredientLine>[];
    String? suggestedName;
    double? suggestedBoxCount;
    double? suggestedUnitsPerServing;
    CountUnit? suggestedUnit;

    // 1. Gợi ý tên sản phẩm, khẩu phần & quy cách đóng gói.
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lower = line.toLowerCase();
      if (suggestedUnitsPerServing == null) {
        final sm = _servingSizeRe.firstMatch(lower);
        if (sm != null) {
          suggestedUnitsPerServing = _parseNumber(sm.group(1)!);
        }
      }
      final countMatch = _packCountRe.firstMatch(lower);
      if (suggestedBoxCount == null &&
          countMatch != null &&
          !lower.contains('serving') &&
          !lower.contains('khẩu phần') &&
          !lower.contains('mỗi lần')) {
        final rawCount = double.tryParse(countMatch.group(1)!);
        if (rawCount != null && rawCount.isFinite && rawCount > 0) {
          suggestedBoxCount = rawCount;
        }
        final u = countMatch.group(2)!;
        if (u.contains('softgel') || u.contains('mềm')) {
          suggestedUnit = CountUnit.softgel;
        } else if (u.contains('capsule') || u.contains('capsue') || u.contains('nang')) {
          suggestedUnit = CountUnit.capsule;
        } else if (u.contains('sachet') || u.contains('gói')) {
          suggestedUnit = CountUnit.sachet;
        } else {
          suggestedUnit = CountUnit.tablet;
        }
      }
      final nextIsAmountOnly =
          i + 1 < lines.length &&
          _amountUnitRe.hasMatch(lines[i + 1]) &&
          _matchNutrientId(lines[i + 1].toLowerCase()) == null;
      if (suggestedName == null &&
          countMatch == null &&
          !nextIsAmountOnly &&
          line.length >= 3 &&
          line.length <= 60 &&
          !_amountUnitRe.hasMatch(line) &&
          !_ignoredHeaderWords.any(lower.contains) &&
          RegExp(r'[a-zA-ZÀ-ỹ]').hasMatch(line)) {
        suggestedName = line;
      }
    }

    // 2. Phân tích từng dòng thành phần (giữ ngữ cảnh tên chất qua cửa sổ 3 dòng).
    String? pendingNutrientId;
    int pendingIndex = -99;
    final contextBuffer = <String>[];
    // Dòng OCR gốc của thành phần vừa thêm, để nhận đoạn trong ngoặc ghi lại cùng chất.
    var lastAddedRaw = -1;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lowerLine = line.toLowerCase();
      if (_ignoredHeaderWords.any(lowerLine.contains)) continue;

      final m = _amountUnitRe.firstMatch(line);
      final lineNutrient = _matchNutrientId(lowerLine);

      if (m == null) {
        // Đuôi phần ngoặc ghi lại axit folic của dòng folate vừa đọc, vd. "folic acid)" trong
        // "Folate 680 mcg DFE (400 mcg folic acid)": không làm ngữ cảnh cho số ở dòng sau (một dòng rời "400 mcg" do OCR
        // đọc lặp không thành thêm một dòng axit folic).
        final folateRestatementTail =
            lineNutrient == 'folicAcid' &&
            ingredients.isNotEmpty &&
            ingredients.last.nutrientId == 'folate' &&
            lastAddedRaw == indexed[i].$2 &&
            line.trimRight().endsWith(')');
        if (folateRestatementTail) {
          pendingNutrientId = null;
          contextBuffer.clear();
          continue;
        }
        if (lineNutrient != null) {
          pendingNutrientId = lineNutrient;
          pendingIndex = i;
          contextBuffer
            ..clear()
            ..add(line);
        } else if (pendingNutrientId != null && i - pendingIndex <= 2) {
          contextBuffer.add(line);
        }
        continue;
      }

      final amount = _parseNumber(m.group(1)!);
      if (amount == null || amount <= 0) continue;
      final ambiguous = _isAmbiguousNumber(m.group(1)!);

      final unit = _ocrUnit(m.group(2)!);

      // Đoạn trong ngoặc ghi lại cùng chất trên cùng dòng nhãn, vd.
      // "Calcium 500 mg (as calcium carbonate 1250 mg)": số trong ngoặc là khối lượng nguồn,
      // không phải thêm một lượng canxi. Bỏ đoạn này, chỉ lấy dạng nguồn cho dòng trước.
      // "Folate 680 mcg DFE (folic acid 400 mcg)": axit folic trong ngoặc là một phần của tổng folate (DFE), không
      // phải thêm một dòng; dòng folate dạng chưa rõ đã tính phần giới hạn theo cách thận trọng.
      final restatesFolate =
          lineNutrient == 'folicAcid' && ingredients.isNotEmpty && ingredients.last.nutrientId == 'folate';
      // "(as beta-carotene) 3000 mcg RAE, (as retinyl palmitate) 500 mcg RAE": phần ngoặc nêu dạng của lượng đứng sau
      // nó, không ghi lại lượng trước; bỏ thì mất 500 µg retinol.
      final separateVitA = lineNutrient == 'vitA' && _quantityAfterParens(line, m);
      if (line.startsWith('(') &&
          !separateVitA &&
          lineNutrient != null &&
          ingredients.isNotEmpty &&
          (ingredients.last.nutrientId == lineNutrient || restatesFolate) &&
          // Cùng dòng nhãn, hoặc OCR tách phần trong ngoặc sang dòng ngay sau.
          (lastAddedRaw == indexed[i].$2 || lastAddedRaw + 1 == indexed[i].$2)) {
        final prev = ingredients.last;
        if ((lineNutrient == 'calcium' || lineNutrient == 'iron') &&
            prev.compoundKind == CompoundKind.elemental &&
            prev.form == NutrientForm.unknown) {
          final (f, k) = classifyMineral(lineNutrient, line);
          if (k == CompoundKind.elemental && f != NutrientForm.unknown) {
            ingredients[ingredients.length - 1] = prev.copyWith(form: f);
          }
        }
        pendingNutrientId = null;
        contextBuffer.clear();
        continue;
      }

      String? matchedNid = lineNutrient;
      String combinedLine = line;
      // Dòng trước nêu cùng chất mà chưa có lượng (OCR ngắt giữa thành phần): chữ đó mô tả dạng của lượng này.
      final sameNutrientContext = lineNutrient != null && pendingNutrientId == lineNutrient && i - pendingIndex <= 3
          ? contextBuffer.join(' ').toLowerCase()
          : '';
      if (matchedNid == null && pendingNutrientId != null && i - pendingIndex <= 3) {
        matchedNid = pendingNutrientId;
        combinedLine = '${contextBuffer.join(' ')} $line';
      }
      pendingNutrientId = null;
      contextBuffer.clear();

      final lower = combinedLine.toLowerCase();
      final freeName = matchedNid == null ? _extractName(line, m.start) : null;
      if (matchedNid == null && (freeName == null || freeName.length < 2)) continue;

      var form = NutrientForm.unknown;
      var compoundKind = CompoundKind.elemental;

      if (_hasCompoundKinds(matchedNid)) {
        (form, compoundKind) = classifyMineral(matchedNid, combinedLine);
      } else if (matchedNid == 'vitE') {
        if (lower.contains('dl-alpha') || lower.contains('dl alpha')) {
          form = NutrientForm.synthetic2r;
        } else if (lower.contains('d-alpha') || lower.contains('d alpha')) {
          form = NutrientForm.natural2r;
        }
      } else if (matchedNid == 'vitA') {
        form = _vitAFormOf(rawLines[indexed[i].$2], lower, amount, unit, sameNutrientContext);
      } else if (matchedNid == 'folicAcid') {
        form = NutrientForm.folicAcid;
      } else if (matchedNid == 'folate' && unit != LabelUnit.ugDfe && _asFolicAcidRe.hasMatch(lower)) {
        // "Folate (as folic acid) 400 mcg": ghi theo khối lượng axit folic, 1 µg = 1,7 µg DFE (rà soát dinh dưỡng thể
        // thao 11/12/2026, mục 1). Dòng ghi theo µg DFE giữ lượng axit folic trong ngoặc như cũ.
        form = NutrientForm.folicAcid;
      } else if (matchedNid == 'folate' &&
          unit == LabelUnit.ugDfe &&
          _methylFolateRe.hasMatch(lower) &&
          !_folicAcidWordRe.hasMatch(lower)) {
        // "Folate 400 mcg DFE (as methylfolate)", DSLD "Metafolin 400 mcg DFE": ghi theo µg DFE và nói rõ methylfolate,
        // không kèm axit folic, thì không tính vào giới hạn axit folic (chủ dự án duyệt 11/12/2026). Ghi theo khối lượng
        // (vd. "L-5-MTHF 400 mcg") vẫn là dạng chưa rõ, giới hạn tính thận trọng.
        form = NutrientForm.naturalFolate;
      }

      final rawIndex = indexed[i].$2;
      ingredients.add(
        ParsedIngredientLine(
          rawLine: combinedLine,
          nutrientId: matchedNid,
          freeName: freeName,
          form: form,
          amount: amount,
          unit: unit,
          compoundKind: compoundKind,
          ambiguousAmount: ambiguous,
          folicAcidUg: matchedNid == 'folate' && unit == LabelUnit.ugDfe
              ? _folicAcidInParens(rawLines[rawIndex], rawIndex + 1 < rawLines.length ? rawLines[rawIndex + 1] : null)
              : null,
        ),
      );
      lastAddedRaw = rawIndex;
    }

    return ParsedLabelPackage(
      ingredients: _firstFiberOnly(ingredients),
      suggestedProductName: suggestedName,
      suggestedBoxRemaining: suggestedBoxCount,
      suggestedUnitsPerServing: suggestedUnitsPerServing,
      suggestedCountUnit: suggestedUnit,
      rawLines: lines,
    );
  }

  static List<ParsedIngredientLine> parseLines(List<String> rawLines) => parsePackage(rawLines).ingredients;

  /// Chuyển JSON từ Gemini Nano (on-device) thành [ParsedLabelPackage]; trả `null` nếu JSON lỗi hoặc rỗng.
  ///
  /// Đơn vị thiếu hoặc lạ thì để trống (không bao giờ mặc định `mg`). Kết quả cần qua [crossCheckAi]
  /// trước khi hiện cho người dùng.
  static ParsedLabelPackage? parseAiJson(String jsonStr, List<String> rawLines) {
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map<String, dynamic>) return null;
      final rawList = decoded['ingredients'];
      if (rawList is! List || rawList.isEmpty) return null;

      final ingredients = <ParsedIngredientLine>[];
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final name = (item['name'] as String?)?.trim() ?? '';
        final amount = (item['amount'] as num?)?.toDouble();
        if (name.isEmpty || amount == null || !amount.isFinite || amount <= 0) continue;

        final unitStr = (item['unit'] as String?)?.trim();
        final unit = LabelUnitText.parse(unitStr);
        final formText = ((item['form'] as String?) ?? '').toLowerCase();
        final explicitElemental =
            item['elemental'] == true || formText.contains('elemental') || formText.contains('nguyên tố');
        final nid = _matchNutrientId('$name $formText ${unit == LabelUnit.ugDfe ? 'dfe' : ''}'.toLowerCase());
        final combined = '$name $formText'.toLowerCase();

        var form = NutrientForm.unknown;
        var compoundKind = CompoundKind.elemental;
        if (_hasCompoundKinds(nid)) {
          // AI đã chuẩn hóa tên nên không biết nhãn ghi "(as …)" hay tên hợp chất trần.
          // Có hợp chất mà không ghi nguyên tố thì coi là chưa rõ dạng (thận trọng nhất);
          // dòng khớp chữ trên ảnh được xếp lại theo đoạn chữ đó ở [crossCheckAi].
          final (f, k) = classifyMineral(nid, combined, explicitElemental: explicitElemental);
          if (k != CompoundKind.elemental || f != NutrientForm.unknown) {
            compoundKind = CompoundKind.unknown;
          }
        } else if (nid == 'vitE') {
          if (combined.contains('dl-alpha') || combined.contains('synthetic')) {
            form = NutrientForm.synthetic2r;
          } else if (combined.contains('d-alpha') || combined.contains('natural')) {
            form = NutrientForm.natural2r;
          }
        } else if (nid == 'vitA') {
          form = _vitAForm(combined);
        } else if (nid == 'folicAcid') {
          form = NutrientForm.folicAcid;
        }

        ingredients.add(
          ParsedIngredientLine(
            rawLine: '$name $amount ${unitStr ?? ''}'.trim(),
            nutrientId: nid,
            freeName: nid == null ? name : null,
            form: form,
            amount: amount,
            unit: unit,
            compoundKind: compoundKind,
          ),
        );
      }
      if (ingredients.isEmpty) return null;

      final unitName = (decoded['unit'] as String?)?.toLowerCase().trim();
      final countUnit = CountUnit.values.where((u) => u.name == unitName).firstOrNull;
      return ParsedLabelPackage(
        ingredients: _firstFiberOnly(ingredients),
        suggestedProductName: (decoded['productName'] as String?)?.trim(),
        suggestedBoxRemaining: (decoded['boxCount'] as num?)?.toDouble(),
        suggestedUnitsPerServing: (decoded['servings'] as num?)?.toDouble(),
        suggestedCountUnit: countUnit,
        rawLines: rawLines,
        fromOnDeviceAi: true,
      );
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'supplement_label_parser');
      return null;
    }
  }

  static bool _sameAmount(double a, double b) => (a - b).abs() <= 1e-9 * math.max(1, a.abs());

  /// Đối chiếu từng dòng AI với chữ đọc từ ảnh (đặc tả Bổ sung 1, mục B1.5):
  /// - dòng khớp khi số và đơn vị có trên ảnh, bộ đọc chữ không gán cặp số đó cho dòng khác
  ///   (kể cả dòng tên tự do), và bộ đọc chữ không đọc cùng chất đó với số khác (trừ khi nhãn
  ///   ghi cùng chất bằng đơn vị khác trên cùng dòng, vd. "25 mcg (1,000 IU)");
  /// - dòng không khớp (kể cả đơn vị trống) mang `needsCheck`;
  /// - chất AI bỏ sót mà bộ đọc chữ thấy được thêm vào cuối.
  static ParsedLabelPackage crossCheckAi(ParsedLabelPackage ai, ParsedLabelPackage parsed, List<String> ocrLines) {
    final tokens = <(double, LabelUnit, String, int)>[];
    final ambiguousTokens = <(double, LabelUnit)>{};
    for (final (seg, raw) in _splitSegmentsIndexed(ocrLines)) {
      for (final m in _amountUnitRe.allMatches(seg)) {
        final amount = _parseNumber(m.group(1)!);
        final unit = _ocrUnit(m.group(2)!);
        if (amount != null && unit != null) {
          tokens.add((amount, unit, seg, raw));
          if (_isAmbiguousNumber(m.group(1)!)) ambiguousTokens.add((amount, unit));
        }
      }
    }
    bool same(ParsedIngredientLine p, double amount, LabelUnit unit) =>
        p.unit == unit && p.amount != null && _sameAmount(p.amount!, amount);

    final merged = <ParsedIngredientLine>[];
    // Dòng axit folic của AI mà bộ đọc chữ không đọc ra thành dòng riêng.
    final folicCandidates = <ParsedIngredientLine>[];
    for (final a in ai.ingredients) {
      final amount = a.amount;
      final unit = a.unit;
      if (amount == null || unit == null) {
        merged.add(a.copyWith(needsCheck: true));
        continue;
      }
      final onImage = tokens.where((t) => t.$2 == unit && _sameAmount(t.$1, amount)).toList();
      final sameToken = parsed.ingredients.where((p) => same(p, amount, unit)).toList();
      // Cặp số đó đã thuộc dòng khác của bộ đọc chữ, kể cả dòng tên tự do.
      final assignedElsewhere = sameToken.isNotEmpty && !sameToken.any((p) => p.nutrientId == a.nutrientId);
      // Bộ đọc chữ đọc cùng chất với số khác.
      final sameNutrient = a.nutrientId == null
          ? const <ParsedIngredientLine>[]
          : parsed.ingredients.where((p) => p.nutrientId == a.nutrientId).toList();
      final onImageRaws = {for (final t in onImage) t.$4};
      final dualUnit = sameNutrient.any((p) {
        final pUnit = p.unit;
        final pAmount = p.amount;
        if (pUnit == null || pAmount == null || pUnit == unit) return false;
        return tokens.any((t) => onImageRaws.contains(t.$4) && t.$2 == pUnit && _sameAmount(t.$1, pAmount));
      });
      final conflict = sameNutrient.isNotEmpty && !sameNutrient.any((p) => same(p, amount, unit)) && !dualUnit;
      if (onImage.isEmpty || assignedElsewhere || conflict) {
        merged.add(a.copyWith(needsCheck: true));
        continue;
      }
      // Axit folic ghi lại trong ngoặc của dòng folate (DFE) trên cùng dòng nhãn, vd. "Folate 680 mcg DFE (400 mcg folic
      // acid)": là một phần của folate, không thêm dòng (bộ đọc chữ cũng bỏ); thêm thì folate bị cộng hai lần.
      // Kể cả khi OCR tách phần trong ngoặc sang dòng sau hay đọc thêm một dòng rời: bộ đọc chữ không đọc ra dòng axit
      // folic đó thì xét sau vòng lặp ([_dropRestatedFolicAcid]).
      final restatesFolate = a.nutrientId == 'folicAcid' && !sameNutrient.any((p) => same(p, amount, unit));
      // Số trên ảnh viết kiểu có thể là hàng nghìn hay phần thập phân: người dùng kiểm lại.
      final ambiguous = ambiguousTokens.any((t) => t.$2 == unit && _sameAmount(t.$1, amount));
      if (a.nutrientId == 'vitA') {
        // Dạng vitamin A theo chữ trên ảnh, không chỉ theo AI: AI bỏ sót một dạng (vd. chỉ nhận beta-caroten trong
        // "retinyl palmitate and beta-carotene") thì phần retinol mất khỏi giới hạn. Khác nhau thì là dạng chưa rõ.
        // Bộ đọc chữ đọc cùng lượng thì lấy dạng của nó (theo đúng cụm chữ của lượng, kể cả dòng trước bị ngắt); không
        // thì xét các dòng ảnh có lượng này, kèm dòng trước nêu vitamin A mà chưa có lượng.
        final sameParser = sameToken.where((p) => p.nutrientId == 'vitA').firstOrNull;
        final imageForm =
            sameParser?.form ??
            _vitAForm(
              {
                for (final t in onImage) ...[
                  if (t.$4 > 0 &&
                      _matchNutrientId(ocrLines[t.$4 - 1].toLowerCase()) == 'vitA' &&
                      !_amountUnitRe.hasMatch(ocrLines[t.$4 - 1]))
                    ocrLines[t.$4 - 1],
                  ocrLines[t.$4],
                ],
              }.join(' ').toLowerCase(),
            );
        final forms = {a.form, imageForm};
        merged.add(
          a.copyWith(form: forms.length == 1 ? forms.single : NutrientForm.unknown, ambiguousAmount: ambiguous),
        );
      } else if (_hasCompoundKinds(a.nutrientId)) {
        final sameParser = sameToken.where((p) => p.nutrientId == a.nutrientId).firstOrNull;
        final (form, kind) = sameParser != null
            ? (sameParser.form, sameParser.compoundKind)
            : classifyMineral(a.nutrientId, onImage.first.$3);
        merged.add(a.copyWith(form: form, compoundKind: kind, ambiguousAmount: ambiguous));
      } else {
        // Folate µg DFE: giữ lượng axit folic bộ đọc chữ thấy trong ngoặc của cùng dòng (A3).
        final folic = a.nutrientId == 'folate'
            ? sameToken.where((p) => p.nutrientId == 'folate' && p.folicAcidUg != null).firstOrNull?.folicAcidUg
            : null;
        final line = a.copyWith(ambiguousAmount: ambiguous, folicAcidUg: folic);
        merged.add(line);
        if (restatesFolate) folicCandidates.add(line);
      }
    }

    final aiNutrients = {
      for (final a in ai.ingredients)
        if (a.nutrientId != null) a.nutrientId!,
    };
    for (final p in parsed.ingredients) {
      final nid = p.nutrientId;
      if (nid != null) {
        if (!aiNutrients.contains(nid)) merged.add(p);
        continue;
      }
      final amount = p.amount;
      // Dòng tên tự do chỉ coi là đã có khi một dòng AI tên tự do khớp ảnh mang đúng số đó;
      // dòng AI lấy nhầm số của nó (đã gắn cần kiểm) không thay được dòng này.
      final covered =
          amount != null &&
          merged.any(
            (a) =>
                a.nutrientId == null &&
                !a.needsCheck &&
                a.unit == p.unit &&
                a.amount != null &&
                _sameAmount(a.amount!, amount),
          );
      if (!covered) merged.add(p);
    }

    _dropRestatedFolicAcid(merged, folicCandidates);
    return ParsedLabelPackage(
      ingredients: merged,
      suggestedProductName: ai.suggestedProductName ?? parsed.suggestedProductName,
      suggestedBoxRemaining: ai.suggestedBoxRemaining ?? parsed.suggestedBoxRemaining,
      suggestedUnitsPerServing: ai.suggestedUnitsPerServing ?? parsed.suggestedUnitsPerServing,
      suggestedCountUnit: ai.suggestedCountUnit ?? parsed.suggestedCountUnit,
      rawLines: parsed.rawLines,
      fromOnDeviceAi: true,
    );
  }

  /// Bỏ dòng axit folic của AI (trong [candidates]) đã nằm trong dòng folate µg DFE dạng chưa rõ, vd. nhãn
  /// "Folate 680 mcg DFE (400 mcg folic acid)" mà OCR tách phần ngoặc sang dòng sau hay đọc thêm một dòng rời "400 mcg".
  /// Folate dạng chưa rõ đã tính phần giới hạn theo cách thận trọng nhất (như thể toàn bộ là axit folic), nên bỏ dòng
  /// này không làm thiếu lượng tính giới hạn; giữ lại thì folate bị cộng hai lần. Chỉ bỏ khi DFE đủ chứa lượng axit
  /// folic (1 µg axit folic = 1,7 µg DFE, chừa 5% cho làm tròn trên nhãn).
  static void _dropRestatedFolicAcid(List<ParsedIngredientLine> merged, List<ParsedIngredientLine> candidates) {
    if (candidates.isEmpty) return;
    final folateDfe = merged
        .where(
          (l) =>
              l.nutrientId == 'folate' &&
              l.unit == LabelUnit.ugDfe &&
              l.form == NutrientForm.unknown &&
              !l.needsCheck &&
              l.amount != null,
        )
        .fold<double>(0, (m, l) => math.max(m, l.amount!));
    if (folateDfe <= 0) return;
    for (final c in candidates) {
      final ug = switch (c.unit) {
        LabelUnit.ug => c.amount,
        LabelUnit.mg => c.amount == null ? null : c.amount! * 1000,
        _ => null,
      };
      if (ug == null || ug * 1.7 > folateDfe * 1.05) continue;
      merged.remove(c);
      // Giữ đúng số axit folic trên nhãn ở dòng folate (tái kiểm 03/12/2026, A3): nhãn làm tròn, vd. 1700 µg DFE với
      // 1020 µg axit folic, thì số suy ra từ DFE (1000 µg) thấp hơn số thật và bỏ sót cảnh báo.
      final k = merged.indexWhere(
        (l) =>
            l.nutrientId == 'folate' &&
            l.unit == LabelUnit.ugDfe &&
            l.form == NutrientForm.unknown &&
            !l.needsCheck &&
            l.amount == folateDfe,
      );
      if (k >= 0 && (merged[k].folicAcidUg ?? 0) < ug) merged[k] = merged[k].copyWith(folicAcidUg: ug);
    }
  }

  static final _leadingPercentRe = RegExp(r'^\s*(?:\d+(?:[.,]\d+)?\s*%\s*)+');

  static String? _extractName(String line, int matchStart) {
    final prefix = line
        .substring(0, matchStart)
        .replaceAll(RegExp(r'[:\-–()]+$'), '')
        // Số %DV của dòng trên dính vào đầu tên khi OCR ghép cột, vd. "125% Chloride" (thử trên máy 11/12/2026).
        .replaceFirst(_leadingPercentRe, '')
        .trim();
    return prefix.isEmpty ? null : prefix;
  }
}
