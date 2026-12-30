/// Bộ phân tích văn bản OCR trên nhãn thực phẩm bổ sung (thuần Dart, hỗ trợ fuzzy matching).
library;

import 'dart:math' as math;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'fold_text.dart';
import 'label_ocr/ocr_page.dart';

class ParsedIngredientLine {
  final String rawLine;
  final String? nutrientId;
  final String? freeName;
  final String form;
  final double? amount;

  /// `null` khi nhãn không ghi đơn vị hoặc đơn vị không có trong danh sách: người dùng chọn theo nhãn.
  final LabelUnit? unit;
  final CompoundKind compoundKind;

  /// Số trên nhãn có một dấu chấm/phẩy và đúng 3 chữ số sau (vd. `1.000`): đọc là hàng nghìn nhưng có thể là phần
  /// thập phân; người dùng phải kiểm qua bảng sửa dòng.
  final bool ambiguousAmount;

  /// Số có thể thiếu dấu thập phân do OCR: số nguyên có số 0 đầu ("05", "042") hay số bắt đầu bằng dấu chấm/phẩy
  /// (".35"). Người dùng phải kiểm qua bảng sửa dòng; số giữ như đọc được.
  final bool lostDecimal;

  /// Không chắc lượng thuộc chất này: hàng trên nhãn có thêm số đứng riêng ("Zinc 8 42 mcg"), hay lượng nằm gần hàng
  /// tên khác gần bằng hàng này (đặc tả label-reading-accuracy, mục 1, 2). Người dùng phải kiểm qua bảng sửa dòng.
  final bool rowUncertain;

  /// Dòng khoáng chỉ ghi tên hợp chất ("Magnesium oxide 600 mg") và gói chưa có tỷ lệ: con số có thể là khối lượng cả
  /// hợp chất, không phải lượng của chất. App không tự quy đổi; người dùng phải kiểm qua bảng sửa dòng (kiểm toán
  /// 24/12/2026, D04).
  final bool compoundNameOnly;

  /// Dòng folate µg DFE: lượng axit folic (µg) nhãn ghi kèm trong ngoặc, vd. "Folate 1700 mcg DFE (1020 mcg folic
  /// acid)"; null khi nhãn không ghi (tái kiểm 03/12/2026, A3).
  final double? folicAcidUg;

  /// Số % in sau lượng trên nhãn (cột %DV), vd. [158] trong "Thiamin 1.9 mg 158%"; rỗng khi không có hay ghi "<1%".
  /// OCR mất hay đọc nhầm dấu % thành chữ số ("133 mg 459" là 45%): hai cách đọc, cách hay gặp đứng trước. Chỉ để bắt
  /// số đọc sai (đặc tả label-reading-accuracy, mục 4).
  final List<double> labelPercents;

  /// Cách đọc khác của cùng chữ số lượng trên nhãn: thêm dấu thập phân OCR làm mất ("65" là 6,5 hay 0,65), bỏ dấu chấm
  /// đầu số không có số 0 (".25" là 25). Chỉ dùng khi lượng lệch số % trên nhãn (đặc tả label-reading-accuracy, mục 4).
  final List<double> altAmounts;

  /// Dạng trên nhãn, đúng chữ in trên nhãn: phần trong "(as …)", "(from …)", sau "as", hay tên hợp chất ("Calcium
  /// Carbonate"). Chỉ để xem (đặc tả label-reading-accuracy, mục 3); cách tính theo [form].
  final String? labelForm;

  const ParsedIngredientLine({
    required this.rawLine,
    this.nutrientId,
    this.freeName,
    this.form = NutrientForm.unknown,
    this.amount,
    this.unit,
    this.compoundKind = CompoundKind.elemental,
    this.ambiguousAmount = false,
    this.lostDecimal = false,
    this.rowUncertain = false,
    this.compoundNameOnly = false,
    this.folicAcidUg,
    this.labelPercents = const [],
    this.altAmounts = const [],
    this.labelForm,
    this.rawRows = const [],
  });

  /// Chỉ số các hàng OCR (trong dữ liệu đưa vào bộ đọc) làm ra dòng này, hàng có lượng đứng cuối: để cắt dải ảnh hàng.
  final List<int> rawRows;

  ParsedIngredientLine copyWith({
    String? form,
    CompoundKind? compoundKind,
    bool? ambiguousAmount,
    double? folicAcidUg,
    String? labelForm,
    List<int>? rawRows,
  }) => ParsedIngredientLine(
    rawLine: rawLine,
    nutrientId: nutrientId,
    freeName: freeName,
    form: form ?? this.form,
    amount: amount,
    unit: unit,
    compoundKind: compoundKind ?? this.compoundKind,
    ambiguousAmount: ambiguousAmount ?? this.ambiguousAmount,
    lostDecimal: lostDecimal,
    rowUncertain: rowUncertain,
    compoundNameOnly: compoundNameOnly,
    folicAcidUg: folicAcidUg ?? this.folicAcidUg,
    labelPercents: labelPercents,
    altAmounts: altAmounts,
    labelForm: labelForm ?? this.labelForm,
    rawRows: rawRows ?? this.rawRows,
  );

  /// Dòng này là chất khác tên [name], không tính vào vi chất nào.
  ParsedIngredientLine asOther(String name) => ParsedIngredientLine(
    rawLine: rawLine,
    freeName: name,
    amount: amount,
    unit: unit,
    ambiguousAmount: ambiguousAmount,
    lostDecimal: lostDecimal,
    rowUncertain: rowUncertain,
    labelPercents: labelPercents,
    altAmounts: altAmounts,
    labelForm: labelForm == name ? null : labelForm,
    rawRows: rawRows,
  );
}

/// Hàng có lượng và đơn vị mà bộ đọc không biết của chất nào: mục "Chưa nhận ra" ở màn Xác nhận (đặc tả
/// label-reading-accuracy, mục 5).
class UnrecognizedRow {
  const UnrecognizedRow({
    required this.text,
    required this.name,
    required this.amount,
    this.unit,
    this.rawIndex = -1,
    this.nameRawIndex,
  });

  /// Chữ đọc được của hàng (tên nếu có, và lượng).
  final String text;

  /// Phần tên đọc được (có thể rỗng khi hàng chỉ có số).
  final String name;
  final double amount;
  final LabelUnit? unit;

  /// Chỉ số hàng trong dữ liệu OCR (để cắt ảnh hàng); -1 khi không rõ.
  final int rawIndex;

  /// Hàng OCR riêng chứa [name] (tên và số bị tách hai hàng); null khi tên cùng hàng với lượng.
  final int? nameRawIndex;

  /// Các hàng OCR của hàng này, hàng có lượng đứng cuối.
  List<int> get rawRows => [?nameRawIndex, rawIndex];
}

class ParsedLabelPackage {
  final List<ParsedIngredientLine> ingredients;

  /// Hàng có lượng mà không thành dòng thành phần (xem [UnrecognizedRow]).
  final List<UnrecognizedRow> unrecognized;
  final String? suggestedProductName;
  final double? suggestedBoxRemaining;
  final double? suggestedUnitsPerServing;
  final CountUnit? suggestedCountUnit;
  final List<String> rawLines;

  const ParsedLabelPackage({
    required this.ingredients,
    this.unrecognized = const [],
    this.suggestedProductName,
    this.suggestedBoxRemaining,
    this.suggestedUnitsPerServing,
    this.suggestedCountUnit,
    this.rawLines = const [],
  });
}

/// Độ dài tối đa của chữ dạng trên nhãn (đọc được hoặc người dùng gõ).
const labelFormMaxLength = 120;

/// Phân tích các dòng text OCR thành danh sách dòng thành phần và gợi ý thông tin sản phẩm.
class SupplementLabelParser {
  // Bắt số + đơn vị, kể cả một số lỗi nhận nhầm ký tự phổ biến của OCR (mq/m9 -> mg, meg/ucg -> ug, 1u/lu -> iu).
  // `µ` là U+00B5 (ký tự micro), `μ` là U+03BC (chữ mu Hy Lạp); OCR có thể trả một trong hai.
  // Số: nhiều nhóm hàng nghìn (`1,234,567`, `1.000.000`) trước, rồi số thường, rồi số thập phân thiếu số 0 đầu (`.025`);
  // không bắt đầu giữa một số khác.
  static final _amountUnitRe = RegExp(
    r'(?<!\d)(?<!\d[.,])(\d{1,3}(?:,\d{3}){2,}|\d{1,3}(?:\.\d{3}){2,}|\d+(?:[.,]\d+)?|[.,]\d+)\s*((?:mcg|µg|μg|ug|mca|mcq|mog|meg)\s*(?:d[fe]?e|df|\(\s*dfe\s*\))|(?:mcg|µg|μg|ug|mca|mcq|mog|meg)\s*(?:rae|\(\s*rae\s*\))|mg\s*ne|micrograms?|milligrams?|grams?|international\s+units?|mcg|µg|μg|ug|meg|ucg|pcg|u9|mca|mcq|mog|mcn|ncg|mc|mg|mq|m9|ma|mo|n[g9]|(?<=\d)my|iu|iú|íu|ui|1u|lu|u|(?![kp])(?:[a-z]\s)?[a-z]{0,4}\s?ogr?a[mn]s?|g)(?![a-zA-ZÀ-ỹ])',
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
    ('vitK', ['vitamin k2', 'vitamin k1', 'vitamin k', 'vit k', 'phylloquinon', 'menaquinon']),
    ('vitB12', ['vitamin b12', 'vitamin b-12', 'cobalamin', 'cyanocobalamin', 'methylcobalamin']),
    ('thiamin', ['vitamin b1', 'vitamin b-1', 'thiamin', 'thiamine', 'benfotiamine']),
    ('riboflavin', ['vitamin b2', 'vitamin b-2', 'riboflavin']),
    ('niacin', ['vitamin b3', 'vitamin b-3', 'vitamin pp', 'niacin', 'niacinamide', 'nicotinamide']),
    ('vitB6', ['vitamin b6', 'vitamin b-6', 'pyridoxine', 'pyridoxal']),
    ('folicAcid', ['folic acid', 'axit folic', 'acid folic']),
    // Vitamin B9 là tên khác của folate (NIH ODS). "Calcium Folinate" là folate, không phải canxi, nên chất này đứng trước
    // canxi.
    ('folate', ['folate', 'methylfolate', 'dfe', 'vitamin b9', 'vitamin b-9', 'folinic', 'folinat']),
    ('biotin', ['biotin', 'vitamin b7', 'vitamin b-7']),
    ('pantothenic', ['pantothenic', 'pantothenat', 'vitamin b5', 'vitamin b-5']),
    ('choline', ['choline']),
    ('calcium', ['calcium', 'canxi', 'calci']),
    ('iron', ['iron', 'ferrous', 'ferric', 'sắt']),
    ('magnesium', ['magnesium', 'magie', 'magiê', 'magnesi']),
    ('zinc', ['zinc', 'kẽm']),
    ('selenium', ['selenium', 'selen']),
    ('copper', ['copper', 'đồng']),
    ('iodine', ['iodine', 'iốt', 'iod']),
    ('phosphorus', ['phosphorus', 'phốt pho']),
    ('potassium', ['potassium', 'kali']),
    // Vi khoáng thêm ngày 05/12/2026 (trước đó thành dòng tự do nên không kiểm giới hạn); đứng sau để tên đã nhận
    // không đổi.
    ('manganese', ['manganese', 'mangan']),
    ('molybdenum', ['molybden', 'molybdat', 'molypden', 'molipden', 'molibden']),
    ('chromium', ['chromium']),
    ('vanadium', ['vanadium', 'vanadyl', 'vanadi']),
    ('nickel', ['nickel', 'niken']),
    ('fluoride', ['fluorid', 'florua']),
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
    // "Niocin" (ảnh chụp 241646): sai một chữ.
    ('niacin', 'niacin'),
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
    // "Beta-caroten", "Betacarotene", "β-Carotene", "B-Carotene"; "beta carotenoids" là hỗn hợp.
    ('vitA', RegExp(r'(?:beta|[βß]|(?<![a-zà-ỹ0-9])b(?=[\s\-–]))[\s\-–]{0,3}caroten(?!oid)')),
    ('boron', RegExp(r'boron(?![a-zA-ZÀ-ỹ])')),
    ('boron', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*bo(?=\s*(?:$|[^a-zA-ZÀ-ỹ\s]))')),
    ('chromium', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*ch?r[oô]m(?![a-zA-ZÀ-ỹ])')),
    ('chloride', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*(?:ch?loride?|clorua)(?![a-zA-ZÀ-ỹ])')),
    ('fluoride', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*(?:fluor|flo)(?=\s*(?:$|[^a-zA-ZÀ-ỹ\s]))')),
    // Tên cũ của folate (NIH ODS), chỉ khi đứng đầu dòng: "(folacin)" sau lượng là của hàng khác.
    ('folate', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*folacin(?![a-zA-ZÀ-ỹ])')),
    // Cách viết khác trên nhãn Việt: "Cholin", "Iot", "Photpho", "Phospho" (không phải "Phospho-creatine").
    ('choline', RegExp('(?<![a-zà-ỹ])cholin(?![a-zà-ỹ])')),
    ('iodine', RegExp('(?<![a-zà-ỹ])i[oôó]t(?![a-zà-ỹ])')),
    ('phosphorus', RegExp(r'(?<![a-zà-ỹ])ph(?:[oôốó]tpho|ospho)(?=\s*(?:$|[^a-zà-ỹ\s\-–]))')),
    // Natri (rà soát chất lượng 08/12/2026, mục 1): trước đó thành dòng tự do nên không cộng vào giới hạn 2.300 mg.
    // Chỉ khi là tên đứng đầu dòng và không có chữ theo sau, nên tên muối ("Sodium Ascorbate", "Sodium Hyaluronate",
    // "Sodium Chloride") không thành natri; "Sodium (as sodium chloride)" vẫn là natri. "Sodiumn": OCR thêm chữ n.
    ('sodium', RegExp(r'^[^a-zA-ZÀ-ỹ0-9]*(?:sodiumn?|natri)(?=\s*(?:$|[^a-zA-ZÀ-ỹ\s]))')),
  ];

  /// Tên một dạng của vi chất, hay đứng làm tên hàng: axit nicotinic (niacin), axit folinic (folate), phytonadion
  /// (vitamin K) (NIH ODS, NCI Drug Dictionary), coenzym B12, methyl B12, dibencozid (vitamin B12, theo cách xếp chất
  /// của NIH DSLD); xem 26/12/2026. Xét sau tên khoáng: "Copper Nicotinic Acid" là đồng.
  static final _formNames = <(String, RegExp)>[
    ('niacin', RegExp(r'nicotinic\s+acid|a(?:cid|xit)\s+nicotinic')),
    ('vitB12', RegExp(r'(?:(?<![a-z])methyl|co[\s\-–]*enzyme?)[\s\-–]*b[\s\-–]*12(?!\d)|dibencozid')),
    ('folate', RegExp('folinic|folinat')),
    ('vitK', RegExp('phyto(?:me)?nadion')),
  ];

  static final _namePatterns = [..._regexPatterns, ..._formNames];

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

  /// Hợp chất khác, không có tỷ lệ trong gói, mà tên chỉ cách tên ở trên một, hai chữ: "glycinate" và "gluconate",
  /// "nitrate" và "citrate", "Sumalate" (tên thương mại của sắt asparto glycinat, theo NIH DSLD) và "fumarate".
  static const _lookalikeCompounds = ['glycinate', 'nitrate', 'sumalate'];

  /// [token] là tên hợp chất [keyword] mà ảnh đọc sai vài chữ, không phải một hợp chất khác có tên gần giống.
  static bool _isMisreadCompound(String token, String keyword, int limit) =>
      _fuzzyEquals(token, keyword, limit) &&
      !_lookalikeCompounds.any((other) => _editDistance(token, other) < _editDistance(token, keyword));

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
    // Các mục khác trên nhãn, không phải tên sản phẩm: mặt sau đọc trước mặt trước thì dòng đầu hợp lệ có thể là các
    // mục này (thử trên máy 16/12/2026: "Other ingredients: cellulose" thành tên).
    'dietary supplement',
    'other ingredients',
    'ingredients:',
    'contains',
    'allergen',
    'warning',
    'caution',
    'keep out of',
    'store ',
    'suggested use',
    'manufactured',
    'distributed',
    'made in',
    'cảnh báo',
    'lưu ý',
    'bảo quản',
    'sản xuất',
    'phân phối',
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

  /// Tên chất khác (không phải vi chất) mà khớp mờ trùng tên vi chất: "theanine", "tyramine" cách "thiamine" hai chữ;
  /// tỏi "Allium" cách "calcium" hai chữ. Đủ các tên như vậy trong thư viện nhãn NIH DSLD.
  static const _fuzzyDeny = {
    'theanine', 'tyramine', 'tryamine', 'diamine', 'thinkamine', 'teamine', // thiamine
    'allium', 'galium', 'gallium', 'faecium', 'cadmium', 'caesium', 'talcum', 'calcreum', // calcium
    'sceletium', 'helenium', // selenium
    'paradoxine', // pyridoxine
    'biotic', 'biovin', 'bioxin', // biotin
    'creatinol', 'resvinol', // retinol
    'sorbic', // ascorbic
    'phosphoric', // phosphorus
    'fibrous', // ferrous
  };

  static bool _fuzzyContains(String text, String keyword, {int? maxDist}) {
    final limit = maxDist ?? (keyword.length >= 7 ? 2 : 1);
    final tokens = _wordRe.allMatches(text.toLowerCase()).map((m) => m.group(0)!);
    for (final t in tokens) {
      if (_fuzzyDeny.contains(t)) continue;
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
  /// Xem `ParsedIngredientLine.lostDecimal`.
  static final _lostDecimalRe = RegExp(r'^0\d+$|^[.,]\d+$');

  static bool _isAmbiguousNumber(String raw) => RegExp(r'^[1-9]\d{0,2}[.,]\d{3}$').hasMatch(raw.trim());

  /// Đơn vị OCR: bỏ hết khoảng trắng trước khi so, nên `mcgdfe`, `mgne` cũng đọc được. "mo" có thể là mg hay mcg đọc
  /// sai: giữ lượng, để trống đơn vị cho người dùng chọn theo nhãn.
  static final _ugDfeRe = RegExp(r'^(?:mcg|µg|μg|ug|mca|mcq|mog|meg)d(?:[fe]?e|f)$');
  static final _ugRaeRe = RegExp(r'^(?:mcg|µg|μg|ug|mca|mcq|mog|meg)rae$');

  /// "Micrograms" viết đủ mà ảnh cong, lóa làm OCR mất hay thừa chữ: "micogams", "icrograms", "n ograms".
  static final _brokenMicrogramRe = RegExp(r'^[a-z]*ogr?a[mn]s?$');

  static LabelUnit? _ocrUnit(String raw) {
    // "1125 mcg (RAE)": bỏ cả ngoặc quanh DFE, RAE.
    final u = raw.toLowerCase().replaceAll(RegExp(r'[\s()]+'), '');
    // "668 mca DEE", "200 mog DE", "40 mcq RAE": OCR đọc hỏng cả hai phần của µg DFE, µg RAE.
    if (_ugDfeRe.hasMatch(u)) return LabelUnit.ugDfe;
    if (_ugRaeRe.hasMatch(u)) return LabelUnit.ugRae;
    if (_brokenMicrogramRe.hasMatch(u)) return LabelUnit.ug;
    return switch (u) {
      'mgne' => LabelUnit.mgNe,
      // "Vitamin C35 ng 103%": chữ m đọc thành n; đơn vị đoán, dòng cần kiểm ([_guessedUnits]).
      'mg' || 'mq' || 'm9' || 'ma' || 'ng' || 'n9' || 'my' || 'milligram' || 'milligrams' => LabelUnit.mg,
      'mcg' ||
      'µg' ||
      'μg' ||
      'ug' ||
      'meg' ||
      'ucg' ||
      'pcg' ||
      'u9' ||
      'mca' ||
      'mcq' ||
      'mog' ||
      'mcn' ||
      'ncg' ||
      'mc' ||
      'microgram' ||
      'micrograms' => LabelUnit.ug,
      // "U" đứng riêng sau số: OCR mất chữ I của IU ("400 U").
      'iu' ||
      'iú' ||
      'íu' ||
      'ui' ||
      '1u' ||
      'lu' ||
      'u' ||
      'internationalunit' ||
      'internationalunits' => LabelUnit.iu,
      'g' || 'gram' || 'grams' => LabelUnit.g,
      _ => null,
    };
  }

  /// Dạng vitamin A theo chữ trên nhãn: có beta-caroten mà không thấy retinol, chỉ retinol, hay hỗn hợp (chưa rõ tỷ lệ:
  /// dạng chưa rõ, engine tính cả vào giới hạn). Beta-caroten ở đây mới là khả năng, còn phải qua [_onlyBetaCarotene].
  static String _vitAForm(String lower) {
    final beta = lower.contains('beta') || _betaCaroteneAt(lower) != null;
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

  static const _betaCaroteneText = 'beta-carotene';
  static final _nameJoinRe = RegExp(r'^[ \-–—.]{1,3}$');

  /// Chỗ đầu tiên từ [from] trong [lower] ghi tên beta-caroten: "beta-carotene", "beta caroten", "betacaroten",
  /// "β-carotene", "b-carotene", kể cả OCR sai một, hai chữ ("bela-carotone"). "Beta carotenoids" (hỗn hợp),
  /// "zeta-carotene", "beta-zeacarotene" là chất khác.
  static ({int start, int end})? _betaCaroteneAt(String lower, [int from = 0]) {
    final words = _wordRe.allMatches(lower, from).toList();
    for (final (i, m) in words.indexed) {
      final w = m[0]!;
      if (w.startsWith('zeta')) continue;
      final greek = w.startsWith(RegExp('[βß]'));
      if (_fuzzyEquals(w, 'betacarotene', 2) || (greek && _fuzzyEquals(w.substring(1), 'carotene', 2))) {
        return (start: m.start, end: m.end);
      }
      final next = i + 1 < words.length ? words[i + 1] : null;
      if (next != null &&
          (w == 'b' || (greek && w.length == 1) || _fuzzyEquals(w, 'beta', 1)) &&
          _fuzzyEquals(next[0]!, 'carotene', 2) &&
          _nameJoinRe.hasMatch(lower.substring(m.end, next.start))) {
        return (start: m.start, end: next.end);
      }
    }
    return null;
  }

  /// [lower] với mọi tên beta-caroten ([_betaCaroteneAt]) viết thành "beta-carotene".
  static String _standardBeta(String lower) {
    final out = StringBuffer();
    var from = 0;
    for (var at = _betaCaroteneAt(lower); at != null; at = _betaCaroteneAt(lower, from)) {
      out.write('${lower.substring(from, at.start)}$_betaCaroteneText');
      from = at.end;
    }
    return '$out${lower.substring(from)}';
  }

  static final _betaWordRe = RegExp('beta[^a-z0-9]{0,4}([a-zà-ỹ]{4,})');

  /// Chữ "beta-carotene" trong [lower], kể cả OCR sai một hai chữ. Betatene là tên thương mại của hỗn hợp caroten tự
  /// nhiên (trường dạng của NIH DSLD). "Beta-alanine", "beta-glucan" không phải.
  static RegExpMatch? _betaCarotene(String lower) => _betaWordRe
      .allMatches(lower)
      .where((m) => m[1]!.startsWith('caroten') || m[1] == 'tene' || _fuzzyEquals(m[1]!, 'carotene', 2))
      .firstOrNull;

  /// Chữ được đứng cạnh "beta-carotene" mà phần nêu dạng vẫn chỉ nói về caroten: caroten khác, nguồn thực vật và chữ nối
  /// trong trường dạng của NIH DSLD, cùng chữ tương ứng trên nhãn tiếng Việt.
  static const _caroteneCompanions = {
    'alpha', 'gamma', 'lutein', 'zeaxanthin', 'cryptoxanthin', 'lycopene', 'astaxanthin', 'carocare', 'alphabeads', //
    'mixed', 'other', 'natural', 'organic', 'pure', 'only', 'activity', 'provitamin', 'from', 'with', 'trans', //
    'source', 'sources',
    'plant', 'algae', 'algal', 'dunaliella', 'salina', 'blakeslea', 'trispora', 'spirulina', 'carrot', 'palm', //
    'annatto',
    'marigold',
    'xanthophylls',
    'extract',
    'concentrate',
    'powder',
    'complex',
    'blend',
    'full',
    'spectrum', //
    'dưới', 'dạng', 'tiền', 'chất', 'thiên', 'nhiên', 'tổng', 'chiết', 'xuất', 'nguồn',
  };

  /// Mọi từ (từ 4 chữ cái) trong [lower] đều nói về caroten. Từ khác có thể là retinol, kể cả khi OCR đọc hỏng.
  static bool _onlyCaroteneWords(String lower) => RegExp('[a-zà-ỹ]{4,}').allMatches(lower).every((m) {
    final w = m[0]!.replaceFirst(RegExp('^beta'), '');
    return w.isEmpty ||
        w == 'tene' ||
        w.startsWith('caroten') ||
        _caroteneCompanions.contains(w) ||
        _fuzzyEquals(w, 'carotene', 2);
  });

  /// [lower] có chữ của vitamin A có sẵn (retinol và este của nó, dầu gan cá), kể cả OCR sai một hai chữ.
  static bool _namesRetinol(String lower) => const [
    ('retinyl', 2),
    ('retinol', 2),
    ('preformed', 2),
    ('palmitate', 2),
    ('acetate', 1),
    ('liver', 0),
  ].any((k) => _fuzzyContains(lower, k.$1, maxDist: k.$2));

  /// Tên "vitamin a" (OCR có thể đọc hỏng chữ "vitamin": "vanin a", "min a", "vitamina").
  static final _vitANameRe = RegExp(r'(?:\b[a-z]{2,9}[\s\-]+|vit[a-z]{0,6})a\b');
  static final _proVitaminARe = RegExp(
    r'(?:pro[\s\-]*|tiền\s+(?:(?:chất|tố)\s+)?(?:của\s+)?|precursor\s+(?:of|to)\s+)vitamin\s*a\b|'
    r'\bvitamin\s*a\s+precursor\b',
  );

  /// Mở đầu phần nêu dạng ngay sau lượng: "(as beta-carotene)", "(5000 IU)", "as beta-carotene".
  static final _formAfterAmountRe = RegExp(r'[^a-zà-ỹ(\n]*(?:\(|(?=(?:as|from)\s))');
  static final _leadGroupRe = RegExp(r'^[^a-zà-ỹ(]*\([^()]*\)?');
  static final _anyLetterRe = RegExp('[a-zà-ỹ]');

  /// Chữ nối còn treo ở cuối: phần nêu dạng chưa hết ("as beta-carotene and"). Dấu phẩy chỉ tính khi còn trong ngoặc
  /// ("Beta-carotene, 3000 mcg" là đủ).
  static final _danglingRe = RegExp(r'(?:\b(?:and|with|plus|và)|[&+/])\s*$|\([^()]*,\s*$');

  /// Chữ nối mở đầu: beta-caroten là phần thêm vào vitamin A ("Vitamin A/Beta Carotene complex", "(with beta-carotene)").
  static final _addedPartRe = RegExp(r'^\s*(?:[,&+/]|(?:and|with|plus|và)\s)');

  /// "100%", "100% natural": trọn phần beta-caroten, không phải một phần.
  static final _wholeShareRe = RegExp(r'(?<![\d.,])100(?![\d.,])\s*%?');
  static final _shareRe = RegExp(r'%|(?<![a-z\d])\d');

  /// Nhãn nói rõ lượng vitamin A này chỉ là beta-caroten (kiểm toán 24/12/2026, D01). Beta-caroten không tính vào giới hạn
  /// an toàn, nên chỉ nhận khi đọc được trọn phần nêu dạng và ở đó chỉ có caroten. Dạng chưa rõ (tính cả vào giới hạn) khi:
  /// - có nguồn khác hay chữ lạ (OCR đọc hỏng): "as beta-carotene and vitamin A acetate", "… and vitomin A odmitute",
  ///   "Vitamin A/Beta Carotene";
  /// - chỉ nêu một phần: "43% as beta-carotene", "5,000 IU as beta-carotene";
  /// - phần nêu dạng chưa hết: "as beta-carotene and" mà hàng dưới không đọc ra phần còn lại.
  ///
  /// [head]: chữ tới trước lượng; [after]: chữ sau lượng, gồm phần còn lại của hàng và vài hàng dưới, mỗi hàng một dòng.
  /// Phần của chất khác trên hàng ghép (hai cột) không xét.
  static bool _onlyBetaCarotene(String head, String after) {
    String norm(String s) => _standardBeta(_roundBrackets(s.toLowerCase())).replaceAll(_proVitaminARe, ' ');
    // Phần đọc ra tên chất khác thì không nói về vitamin A.
    bool ofVitaminA(String s) => (_matchNutrientId(s) ?? 'vitA') == 'vitA';

    // Trước lượng: từ sau tên "vitamin A"; không đọc ra tên thì từ ngoặc hay chữ "beta-carotene" đầu tiên.
    final h = norm(head);
    final name = _vitANameRe.allMatches(h).where((m) => _depthAt(h, m.start) == 0).firstOrNull;
    final start =
        name?.end ?? [h.indexOf('('), _betaCarotene(h)?.start ?? -1].where((i) => i >= 0).fold<int>(h.length, math.min);
    // Không có tên: chữ bỏ qua nêu retinol, hay ngoặc mở từ hàng trên mà không thấy phần đầu, thì không chắc.
    if (name == null && (_namesRetinol(h.substring(0, start)) || _closesUnopened(h))) return false;
    final own = StringBuffer(h.substring(start));

    // Sau lượng: đọc tới dấu đóng của ngoặc đang mở, có thể ở vài hàng dưới, bỏ phần của chất khác. Không thấy dấu đóng
    // (OCR đọc sót) thì trả null.
    final flow = norm(after);
    int? readToClose(int from) {
      final end = _unopenedCloseAt(flow.substring(from));
      if (end < 0) return null;
      flow.substring(from, from + end).split('\n').where(ofVitaminA).forEach((part) => own.write(' $part'));
      own.write(')');
      return from + end + 1;
    }

    var at = 0;
    if (_openParensBetween([h.substring(start)], 0, 1) > 0) {
      final closed = readToClose(_percentAfterRe.matchAsPrefix(flow)?.end ?? 0);
      if (closed == null && _danglingRe.hasMatch(h)) return false;
      if (closed == null) own.write(')');
      at = closed ?? 0;
    } else if (_danglingRe.hasMatch(h)) {
      return false;
    }
    while (true) {
      final g = _formAfterAmountRe.matchAsPrefix(flow, at);
      if (g == null) break;
      final inParens = g[0]!.endsWith('(');
      final stop = flow.indexOf(RegExp(inParens ? r'[(\n]' : r'[(),;\d\n]'), g.end);
      final cut = stop < 0 ? flow.length : stop;
      final close = inParens ? _unopenedCloseAt(flow.substring(g.end)) : -1;
      final end = close < 0 ? cut : g.end + close + 1;
      // Ngoặc đứng ngay trước một lượng khác là của lượng đó: "…, (as retinyl palmitate) 500 mcg RAE".
      final next = flow.indexOf(RegExp('[^ .…*]'), end);
      if (next >= 0 && _amountUnitRe.matchAsPrefix(flow, next) != null) break;
      own.write(g[0]);
      if (close >= 0) {
        readToClose(g.end);
      } else {
        final text = flow.substring(g.end, cut);
        if (_danglingRe.hasMatch(inParens ? '($text' : text)) return false;
        own.write(inParens ? '$text)' : text);
      }
      at = end;
    }
    // Hàng ngay dưới nêu thêm nguồn khác mà không có lượng riêng: "(and vitamin A palmitate)".
    final under = flow.split('\n').skip(1).firstOrNull ?? '';
    final lead = _leadGroupRe.stringMatch(under) ?? under;
    if (_namesRetinol(lead) && ofVitaminA(lead) && !_ignoredHeaderWords.any(under.contains)) {
      final m = _amountUnitRe.allMatches(under).where((m) => _depthAt(under, m.start) == 0).firstOrNull;
      final ownAmount = m != null && (lead == under || !_anyLetterRe.hasMatch(under.substring(lead.length, m.start)));
      if (!ownAmount) return false;
    }

    var found = false;
    final text = own.toString().replaceAll(RegExp(r'\s+'), ' ');
    for (final (i, part) in [_outsideParens(text), ..._outerGroups(text)].indexed) {
      final beta = _betaCarotene(part);
      if (beta == null && (!ofVitaminA(part) || _vitaminAliasRe.hasMatch(_formCore(part)))) continue;
      if (!_onlyCaroteneWords(part)) return false;
      if (beta == null) continue;
      if (_addedPartRe.hasMatch(part)) return false;
      // Ngoài ngoặc, số đứng sau "beta-carotene" là số % của nhãn, không phải phần của beta-caroten.
      final share = (i == 0 ? part.substring(0, beta.end) : part).replaceAll(_wholeShareRe, ' ');
      if (_shareRe.hasMatch(share)) return false;
      found = true;
    }
    return found;
  }

  /// Chữ được đứng cạnh tên beta-caroten mà con số vẫn là khối lượng của chính nó: "Natural Beta-Carotene", "cis- and
  /// trans-Beta-Carotene". Chữ khác có thể nói con số là của nguyên liệu hay hỗn hợp ("Beta-Carotene Powder").
  static const _plainNameWords = {
    'natural', 'pure', 'synthetic', 'total', 'all', 'trans', 'cis', 'and', //
    'tự', 'thiên', 'nhiên', 'tổng', 'hợp',
  };
  static final _nameWordRe = RegExp('[a-zà-ỹ]{3,}');

  /// Tên in trên nhãn của hàng mang tên beta-caroten, từ chữ trước lượng [head]: "Beta-Carotene (from D. salina)",
  /// "Provitamin A (beta-carotene)". Null khi hàng mang tên khác ("Vitamin A (as beta-carotene)"), hay con số có thể là
  /// của nguyên liệu, hỗn hợp ([_plainNameWords], "Beta-Carotene 10% 20 mg").
  static String? _betaCaroteneName(String head) {
    final own = _roundBrackets(_ownHead(head));
    final t = own.substring(_unopenedCloseAt(own) + 1);
    final outside = _outsideParens(t);
    final source = _wordRe.allMatches(outside).where((m) => _isSourceWord(foldVietnameseChars(m[0]!))).firstOrNull;
    final name = outside.substring(0, source?.start);
    final text = _standardBeta(name.toLowerCase());
    final others = text.replaceAll(_betaCaroteneText, ' ').replaceAll(_proVitaminARe, ' ');
    if (_nameWordRe.allMatches(others).any((w) => !_plainNameWords.contains(w[0]))) return null;
    final at = text.indexOf(_betaCaroteneText);
    if (at >= 0) return text.contains('%', at) ? null : _cleanForm(name);
    if (!_proVitaminARe.hasMatch(text)) return null;
    return _cleanForm(_outerGroups(t).where((g) => _betaCaroteneAt(g.toLowerCase()) != null).firstOrNull);
  }

  static final _simpleGroupRe = RegExp(r'\([^()]*\)');
  static final _vitAWordRe = RegExp(r'(?<![a-z])vit(?:amin)?\.?\s*a(?![a-z])');
  static final _restateWordRe = RegExp(
    '(?<![a-z])(?:of|to|as|la|voi|khoang|about|approx[a-z]*|activity|value|hoat tinh)(?![a-z])',
  );

  /// Ngoặc của hàng mang tên beta-caroten chỉ nêu lại lượng theo vitamin A: "(5000 IU Vitamin A)", "(tương đương 5000 IU
  /// vitamin A)", "(1500 mcg RAE)", "(as Vitamin A)".
  static bool _restatesVitaminA(String group) {
    var t = foldVietnameseChars(group);
    for (final re in [_amountUnitRe, _vitAWordRe, _givesRe, _restateWordRe]) {
      t = t.replaceAll(re, ' ');
    }
    return !_anyLetterRe.hasMatch(t);
  }

  static String _withoutRestatements(String s) =>
      _roundBrackets(s).replaceAllMapped(_simpleGroupRe, (m) => _restatesVitaminA(m[0]!) ? ' ' : m[0]!);

  static final _shortWordAfterRe = RegExp(r'^[\s(]*([a-z]{2,3})(?![a-zà-ỹ])');

  /// Số µg của hàng mang tên beta-caroten là lượng vitamin A, không phải khối lượng beta-caroten: cạnh nó có số %
  /// ([hasPercent]; chỉ vitamin A có giá trị hằng ngày), có "RE" hay "RAE" đọc sai, hay ngoặc ghi "(as Vitamin A)".
  static bool _microgramsAsVitaminA(String head, String after, {required bool hasPercent}) {
    if (hasPercent) return true;
    final next = _shortWordAfterRe.firstMatch(after.toLowerCase())?[1];
    if (next != null && _fuzzyEquals(next, 'rae', 1)) return true;
    return _simpleGroupRe
        .allMatches(_roundBrackets('$head $after'))
        .map((m) => foldVietnameseChars(m[0]!))
        .any((g) => _vitAWordRe.hasMatch(g) && !_amountUnitRe.hasMatch(g) && _restatesVitaminA(g));
  }

  /// Dòng beta-caroten ghi [ug] µg là một phần của tổng vitamin A ở dòng khác trên nhãn ([others]: các dòng vitamin A còn
  /// lại), vd. DSLD 273145 "Vitamin A 1500 mcg" gồm "Beta-Carotene 900 mcg" và "Vitamin A Palmitate 600 mcg". Con số khi
  /// đó là µg vitamin A như dòng tổng, không phải khối lượng beta-caroten. Dòng chỉ có retinol không chứa nó. Dòng ghi IU
  /// không so được; trên nhãn DSLD, µg cạnh dòng IU là khối lượng (37238: 25.000 IU và 15.000 µg).
  static bool betaCaroteneWithinTotal(double ug, Iterable<({String form, double? amount, LabelUnit? unit})> others) =>
      others.any((o) {
        if (o.form == NutrientForm.retinol || o.form == NutrientForm.betaCaroteneMass) return false;
        final factor = switch (o.unit) {
          LabelUnit.ug || LabelUnit.ugRae => 1,
          LabelUnit.mg => 1000,
          _ => 0,
        };
        return (o.amount ?? 0) * factor >= ug * (1 - 1e-9);
      });

  /// Dạng vitamin E theo chữ trên nhãn. [unclear]: nhìn trên ảnh không rõ là "d" hay "dl" (`DlAlphaCheck`).
  static String _vitEForm(String lower, {required bool unclear}) {
    if (lower.contains('dl-alpha') || lower.contains('dl alpha')) return NutrientForm.synthetic2r;
    return _dAlphaRe.hasMatch(lower) && !unclear ? NutrientForm.natural2r : NutrientForm.unknown;
  }

  static String _folateForm(String lower, LabelUnit? unit) {
    // "Folate (as folic acid) 400 mcg": ghi theo khối lượng axit folic, 1 µg = 1,7 µg DFE (rà soát dinh dưỡng thể
    // thao 11/12/2026, mục 1). Dòng ghi theo µg DFE giữ lượng axit folic trong ngoặc như cũ.
    if (unit != LabelUnit.ugDfe) {
      return _asFolicAcidRe.hasMatch(lower) ? NutrientForm.folicAcid : NutrientForm.unknown;
    }
    // "Folate 400 mcg DFE (as methylfolate)", DSLD "Metafolin 400 mcg DFE": ghi theo µg DFE và nói rõ methylfolate,
    // không kèm axit folic, thì không tính vào giới hạn axit folic (chủ dự án duyệt 11/12/2026). Ghi theo khối lượng
    // (vd. "L-5-MTHF 400 mcg") vẫn là dạng chưa rõ, giới hạn tính thận trọng.
    return isMethylFolateOnly(lower) ? NutrientForm.naturalFolate : NutrientForm.unknown;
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
  static final _folicWordRe = RegExp(r'\bfolic\b');

  /// Chữ dạng [text] nói methylfolate và không nhắc axit folic (vd. trường dạng của NIH DSLD "L-5-Methyltetrahydrofolate,
  /// Calcium Salt").
  static bool isMethylFolateOnly(String text) {
    final lower = text.toLowerCase();
    return _methylFolateRe.hasMatch(lower) && !_folicAcidWordRe.hasMatch(lower);
  }

  /// OCR đọc liền "VitaminC", "VitaminB12" (thiếu dấu cách): tách thành "vitamin c" để khớp tên chất, nếu không dòng
  /// thành tên tự do và không kiểm giới hạn (thử trên máy 11/12/2026). Không tách "Vitamina C", "Vitamine C" (tiếng
  /// Tây Ban Nha, Pháp): chữ cái ngay sau "vitamin" ở đó không phải tên chất.
  /// OCR tách số hiệu vitamin B khỏi chữ B ("Vitamin B 12 0.3 mcg", ảnh chụp 241646): gộp lại khi sau số hiệu còn một
  /// con số (lượng), để "B 12" không bị đọc thành lượng 12 của "vitamin B".
  static final _spacedBVitaminRe = RegExp(
    r'(\bvit(?:amin)?\.?\s*b)\s+(1|2|3|5|6|7|9|12)(?=\s+\d)',
    caseSensitive: false,
  );

  static final _joinedVitaminRe = RegExp(r'\bvitamin([abcdek](?:-?\d{1,2})?)\b(?!\s+[a-k]\d{0,2}\b)');

  /// "Vit. C", "Vit B6", "Vit.D3", "VitB12", "Vit. PP".
  static final _shortVitaminRe = RegExp(
    r'(?<![a-zà-ỹ\d])vit(?:\.\s*|\s+|(?=[bdk]-?\d))(?=(?:[abcdek](?:-?\d{1,2})?|pp)(?![a-zà-ỹ\d]))',
  );

  /// Hàng chỉ ghi số hiệu của vitamin rồi tới lượng: "B12 200 mcg", "B-6 (as P5P) 18 mg", "D3: 1000 IU". Không có lượng
  /// ngay sau ("85%" OCR đọc thành "B5") hay chữ cái không có số ("C 500 mg") thì không nhận.
  static final _numberedVitaminRe = RegExp(
    r'^[^a-zà-ỹ0-9]*(b-?(?:12|[1235679])|d-?[23]|k-?[12])(?!\d)(?=\s*(?:\([^()]*\)+)?[\s:,.…]*\d)',
  );

  /// Tên khoáng tách âm trên nhãn Việt ("Can xi", "Ma-giê", "I-ốt", "Phốt-pho"): viết liền để khớp tên chất.
  static final _splitMineralRe = RegExp(
    r'(?<![a-zà-ỹ])(?:can[\s\-–]xi|ma[\s\-–]gi[eê]|i[\s\-–][oôốó]t|ph[oôốó]t[\-–]pho)(?![a-zà-ỹ])',
    caseSensitive: false,
  );
  static final _syllableGapRe = RegExp(r'[\s\-–]');

  /// Dấu Latin mà OCR hay thêm vào chữ tiếng Anh ("Vitamín", "Caçper", "Mançanese"). Không bỏ dấu tiếng Việt (ắ, ẽ,
  /// ồ, ố, ô) để khớp tên tiếng Việt như cũ.
  static String _foldLatin(String s) => s.replaceAllMapped(RegExp('[íìïîçñéèëáàâóòöúùü]'), (m) {
    const map = {
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ç': 'c', 'ñ': 'n', 'é': 'e', 'è': 'e', 'ë': 'e', //
      'á': 'a', 'à': 'a', 'â': 'a', 'ó': 'o', 'ò': 'o', 'ö': 'o', 'ú': 'u', 'ù': 'u', 'ü': 'u',
    };
    return map[m[0]]!;
  });

  /// Chữ [lower] (đã viết thường) để khớp tên chất: bỏ dấu Latin OCR thêm vào, viết đủ chữ "vitamin".
  static String _matchable(String lower) =>
      _foldLatin(lower)
          .replaceAllMapped(_joinedVitaminRe, (m) => 'vitamin ${m[1]}')
          .replaceAll(_shortVitaminRe, 'vitamin ');

  /// Tên thành phần không phải vi chất mà có chữ của vi chất: "Calcium Fructoborate" (nguồn bo), "Magnesium Stearate"
  /// (tá dược), "Caprylic Acid (from Magnesium Caprylate)", "Creatine (as magnesium creatine chelate)", "Inositol (as
  /// inositol niacinate)". Chỉ xét chữ ngoài ngoặc, trước số đầu tiên: "Magnesium (as magnesium caprylate)" vẫn là
  /// magie, "Niacin (as Niacinamide) 20 mg 125% Inositol" (hai cột ghép) vẫn là niacin.
  static final _nonNutrientNameRe = RegExp(
    r'fructoborate|stearate|caprylic|creatine|inositol|glucosamine|aspartic|methylbutyrate|chondroitin',
  );

  /// Nicotinamide riboside và nicotinamide mononucleotide (NMN) có chữ của niacin nhưng không được bán hay ghi nhãn là
  /// nguồn niacin; giới hạn của niacin là cho hai dạng bổ sung nicotinic acid và nicotinamide, nên NAD cũng không tính
  /// (NIH ODS, tờ Niacin cho chuyên gia, xem 25/12/2026). "Niacin (as nicotinamide riboside)" vẫn là niacin vì nhãn ghi
  /// vậy.
  static final _nadCompoundRe = RegExp(
    r'(?:nicotin|niacin)[a-z]*[\s\-–]*(?:ribosid|mono[\s\-–]*nucleotid|adenine?)[a-z]*',
  );
  static final _parenTextRe = RegExp(r'\([^()]*\)?');

  static final _otherTocopherolRe = RegExp('mixed|gamma|delta|beta|tocotri|total|blend|complex|hỗn hợp|[βγδ]');
  static final _gammaVitaminERe = RegExp(r'(?:gamma|delta|beta)[\s\-–]*vit(?:amin)?\.?\s*e(?![a-z])');

  static bool _tocopherolWord(String w) =>
      w.contains('tocopher') || _fuzzyEquals(w, 'tocopherol', 2) || _fuzzyEquals(w, 'tocopherols', 2);

  static final _nonAlphaRe = RegExp(r'\bnon[\s\-–]*alpha');

  /// "alpha", kể cả OCR sai một chữ, hay "α-tocopherol" mà OCR đọc thành "a-tocopherol". "Non-alpha" thì không.
  static bool _namesAlpha(String text) {
    final t = text.replaceAll(_nonAlphaRe, ' ');
    return _alphaSignRe.hasMatch(t) ||
        _wordRe.allMatches(t).any((m) => m[0]!.contains('alpha') || _fuzzyEquals(m[0]!, 'alpha', 1));
  }

  static final _alphaSignRe = RegExp(r'α|(?<![a-z])a[\s\-–]*tocoph');

  /// Hàng [lower] mang tên tocopherol khác alpha hay hỗn hợp tocopherol: "Gamma-Tocopherol 270 mg", "Mixed Tocopherols
  /// 60 mg", "Gamma-Vitamin E Complex". Mức khuyến nghị và giới hạn của vitamin E chỉ tính alpha-tocopherol (NASEM
  /// 2000), nên hàng này là thành phần khác, không cộng vào vitamin E (kiểm toán 24/12/2026, D04).
  ///
  /// Chỉ khi tên nói rõ. Vẫn là vitamin E, giới hạn tính thận trọng, khi:
  /// - tên có "vitamin E" hay alpha, hoặc không nói loại ("Tocopheryl Acetate");
  /// - tocopherol chỉ ở phần nguồn: trong ngoặc, sau "as", "from", trước ngoặc đóng mở từ hàng trên;
  /// - lượng ghi IU, đơn vị hoạt tính của vitamin E.
  static bool _isOtherTocopherol(String lower) {
    final t = lower.substring(_unopenedCloseAt(lower) + 1);
    final outside = _outsideParens(t);
    final source = _wordRe.allMatches(outside).where((m) => _isSourceWord(foldVietnameseChars(m[0]!))).firstOrNull;
    final name = outside.substring(0, source?.start);
    final tocopherols = [for (final m in _wordRe.allMatches(name)) m[0]!].where(_tocopherolWord);
    final gammaE = _gammaVitaminERe.hasMatch(name);
    if ((tocopherols.isEmpty && !gammaE) || _namesAlpha(name)) return false;
    if (!gammaE && (_hasKey(t, 'vitamin e') || _hasKey(t, 'vit e') || _misreadVitamin(t) == 'vitE')) return false;
    if (_amountUnitRe.allMatches(t).any((m) => _ocrUnit(m[2]!) == LabelUnit.iu)) return false;
    // "Tocopherols (as d-alpha tocopherol)": nguồn chỉ có alpha.
    if (_outerGroups(t).any((g) => _namesAlpha(g) && !_namesOther(g))) return false;
    return gammaE || tocopherols.any((w) => w.endsWith('s')) || _namesOther(name);
  }

  /// [text] nói tocopherol khác alpha, hỗn hợp hay tổng, kể cả OCR sai một chữ.
  static bool _namesOther(String text) =>
      _otherTocopherolRe.hasMatch(text) ||
      _nonAlphaRe.hasMatch(text) ||
      _wordRe.allMatches(text).any((m) => const ['mixed', 'gamma', 'delta'].any((k) => _fuzzyEquals(m[0]!, k, 1)));

  /// Chất mà [raw] nêu tên. [ownRow]: [raw] là tên của chính hàng, không phải phần nguồn của chất khác, nên hàng mang tên
  /// tocopherol khác alpha không phải vitamin E ([_isOtherTocopherol]). [exact]: không nhận tên khớp gần.
  static String? _matchNutrientId(String raw, {bool ownRow = false, bool exact = false}) {
    if (_nonNutrientNameRe.hasMatch(raw.replaceAll(_parenTextRe, ' ').split(RegExp(r'\d')).first)) return null;
    final lower = _matchable(raw)
        .replaceFirstMapped(_numberedVitaminRe, (m) => 'vitamin ${m[1]}')
        .replaceAll(_nadCompoundRe, 'nad');
    if (lower.contains('dfe') || _methylFolateRe.hasMatch(lower)) return 'folate';
    final nid = _nutrientOf(lower, exact: exact);
    return ownRow && nid == 'vitE' && _isOtherTocopherol(lower) ? _nutrientOf(lower, notE: true, exact: exact) : nid;
  }

  /// [text] có đúng chữ tên của chất [nutrientId]. Tên khớp gần chỉ để đỡ lỗi OCR: với chữ gõ sẵn (thư viện nhãn DSLD) thì
  /// tên cây, tên chất khác cũng có thể gần giống tên vi chất.
  static bool namesExactly(String text, String nutrientId) =>
      _matchNutrientId(text.toLowerCase(), exact: true) == nutrientId;

  /// Chất mà chữ gõ sẵn [name] nêu tên, chỉ khớp đúng chữ; null khi là chất khác.
  static String? nutrientNamed(String name) => _matchNutrientId(name.toLowerCase(), ownRow: true, exact: true);

  /// [name] nêu chất [nutrientId] chỉ bằng tên một dạng ([_formNames]): "Nicotinic Acid", "Calcium Folinate". "Niacin
  /// (Nicotinic Acid)" thì không, vì có tên của chính chất.
  static bool isFormName(String name, String nutrientId) {
    final lower = _matchable(name.toLowerCase());
    return _formNames.any(
      (e) => e.$1 == nutrientId && e.$2.hasMatch(lower) && _matchNutrientId(lower.replaceAll(e.$2, ' ')) != nutrientId,
    );
  }

  /// [name] chỉ gồm tên của chất [nutrientId], có thể kèm chữ "complex": "Calcium {Complex}", "Vitamin A/Beta Carotene
  /// complex", "G.T.F. Chromium".
  static bool isOnlyNutrientName(String name, String nutrientId) {
    var rest = _matchable(name.toLowerCase()).replaceAll('complex', ' ');
    final keys = [
      for (final (id, ks) in _nutrientPatterns)
        if (id == nutrientId) ...ks,
    ]..sort((a, b) => b.length.compareTo(a.length));
    for (final k in keys) {
      rest = rest.replaceAll(k, ' ');
    }
    for (final (id, re) in _regexPatterns) {
      if (id == nutrientId) rest = rest.replaceAll(re, ' ');
    }
    return !RegExp('[a-zà-ỹ]{3}').hasMatch(rest);
  }

  static String? _nutrientOf(String lower, {bool notE = false, bool exact = false}) {
    // "Chất (as nguồn)": chất đứng trước ngoặc là chất của dòng (21 CFR 101.36(d)), vd. "Manganese (as manganese
    // ascorbate)" là mangan, không phải vitamin C của chữ "ascorbate".
    final paren = lower.indexOf('(');
    // Đoạn mở đầu bằng ngoặc của hàng trên rồi tới tên chất ("(14% as beta-carotene) Vitamin B6 3 mg"): tên ngoài ngoặc.
    if (paren == 0) {
      final outside = _matchName(_outsideParens(lower), notE: notE, exact: exact);
      if (outside != null) return outside;
    }
    if (paren > 0) {
      final name = lower.substring(0, paren);
      // "Vitamin B9 (as Folic Acid) 400 mcg": số hiệu không nói dạng, lượng là của axit folic ghi trong ngoặc.
      if (_folateAliasRe.hasMatch(name) && _matchName(lower, notE: notE, exact: exact) == 'folicAcid') {
        return 'folicAcid';
      }
      final head = _matchName(name, notE: notE, exact: exact);
      if (head != null) return head;
    }
    return _matchName(lower, notE: notE, exact: exact);
  }

  static final _folateAliasRe = RegExp(r'^[^a-z]*(?:vitamin b-?9|folacin)[^a-z]*$');

  static final _letterRe = RegExp('[a-zA-ZÀ-ỹ]');

  /// Chữ "vitamin" OCR đọc sai một, hai chữ ("Vilamin C", "Yitamin E", "Viłamin D3", "VilaminC", "Vtamin D"), đứng
  /// trước chữ cái của vitamin. Chữ phải mở đầu bằng v/y/w/n hay "ita" (mất chữ V): "L-Glutamine", "stamina" không phải.
  static final _misreadVitaminRe = RegExp(
    r'(?<![^\s(\[|])((?:[vywn]|ita)\S{3,7}?)\s*([abcdek])(?:\s*-?\s*(\d{1,2}))?(?![a-zà-ỹ\d])',
  );

  /// "Vincamine" (từ cây dừa cạn), "Vitashine" (tên thương mại của vitamin D3) không phải "vitamin E" đọc sai.
  static const _notVitaminWords = {'vincamin', 'vitashin'};

  static String? _misreadVitamin(String lower) {
    for (final m in _misreadVitaminRe.allMatches(lower)) {
      final word = m[1]!;
      // "Vitamins", "Vitamina", "Vitamine" là chữ thật, không phải đọc sai.
      if (word.startsWith('vitamin') || _notVitaminWords.contains(word)) continue;
      // "Vtarnin": chữ m đọc thành "rn".
      if (![word, word.replaceAll('rn', 'm')].any((w) => _fuzzyEquals(w, 'vitamin', 2))) continue;
      final nid = _matchName('vitamin ${m[2]}${m[3] ?? ''}');
      // "Vtamn b9 as cholecalciero": chữ "vitamin" đã đọc sai thì "b9" hay là "D3" đọc sai (ảnh nhãn 178320).
      if (nid != null && nid != 'folate') return nid;
    }
    return null;
  }

  static final _twoWordsRe = RegExp(r'([a-z]{5,9})\s+([a-z]{3,6})\b');

  /// "Dietary Fiber" OCR đọc sai ("Dietary Fber", "Dietary Fibe", "Dietery Fiber").
  static bool _misreadFiber(String lower) =>
      _twoWordsRe.allMatches(lower).any((m) => _fuzzyEquals(m[1]!, 'dietary', 2) && _fuzzyEquals(m[2]!, 'fiber', 1));

  /// Chất mà bảng Nutrition Facts luôn in lượng (không chỉ %).
  static const _massRequired = {'fiber', 'sodium', 'addedSugar'};

  /// [key] có trong [lower]; khóa ngắn (≤ 5 ký tự) phải đứng đầu một từ: "iod" không khớp "Standardiod", "iron" không
  /// khớp "environment", "kali" không khớp "alkaline".
  static bool _hasKey(String lower, String key) => _keyIndex(lower, key) >= 0;

  /// Vị trí của [key] trong [lower] theo luật của [_hasKey]; -1 khi không có. Khóa "vitamin c", "vit d"… không được có
  /// một từ theo ngay sau: "Vitamin CysteineCystine" (OCR ghép hai hàng) không phải vitamin C. Một hai chữ dính sau vẫn
  /// nhận: dấu chú thích † OCR đọc thành chữ ("Vitamin CT", "Vitamin Dt"), "vitamin d3".
  static int _keyIndex(String lower, String key) {
    if (_vitaminKeyRe.hasMatch(key)) {
      var i = lower.indexOf(key);
      while (i >= 0) {
        if (!_wordAfterRe.hasMatch(lower.substring(i + key.length)) &&
            !_vitaminThenWordRe.hasMatch(lower.substring(i + key.length - 1))) {
          return i;
        }
        i = lower.indexOf(key, i + 1);
      }
      return -1;
    }
    if (key.length > 5) return lower.indexOf(key);
    final otherWord = _otherWordAfter[key];
    var i = lower.indexOf(key);
    while (i >= 0) {
      if ((i == 0 || !_letterRe.hasMatch(lower[i - 1])) &&
          !(otherWord?.hasMatch(lower.substring(i + key.length)) ?? false)) {
        return i;
      }
      i = lower.indexOf(key, i + 1);
    }
    return -1;
  }

  /// Chữ ngay sau khóa ngắn cho biết đó là chất khác: tảo vôi hóa "calcified", "calcined"; "calcifediol", "calcitriol";
  /// xương rồng "Selenicereus"; gia vị Ấn Độ "Kali Mirch", "Kali Jeeri".
  static final _otherWordAfter = {
    'calci': RegExp(r'^(?:f[ei]|ne|tr|to|di)'),
    'selen': RegExp('^icer'),
    'kali': RegExp(r'^[\s\-]*(?:mir|j[ei]|mus)'),
  };

  /// "Bitartrate" là dạng của choline khi không có tên nào khác đứng trước: "(as choline" ở hàng trên rồi "bitartrate)",
  /// hay "choline" OCR đọc sai ("Cholin Bitartrate"). "DMAE Bitartrate", "Potassium Bitartrate" là chất khác.
  static bool _cholineBitartrate(String lower) {
    final at = lower.indexOf('bitartrat');
    return at >= 0 &&
        _lettersRe
            .allMatches(lower.substring(0, at))
            .every((m) => _fuzzyEquals(m[0]!, 'choline', 2) || _isSourceWord(m[0]!));
  }

  static final _lettersRe = RegExp('[a-zà-ỹ]{3,}');

  /// Khóa dạng "vitamin x", "vit x" (một chữ cái, có thể kèm số).
  static final _vitaminKeyRe = RegExp(r'^vit(?:amin)? [a-k](?:-?\d{1,2})?$');
  static final _wordAfterRe = RegExp('^[a-zà-ỹ]{3}');

  /// Chữ cái của khóa "vitamin a", "vitamin c" thật ra mở đầu một từ khác: "Vitamin and Mineral Blend", "Vitamin
  /// Co-Factor Complex".
  static final _vitaminThenWordRe = RegExp(r'^(?:and\b|co[\s\-]*(?:factor|enzym))');
  static final _blendRe = RegExp(r'\bblend\b');

  /// Chữ đứng trước tên chất (ngoài ngoặc) có từ hai từ: hàng có thể ghép chữ của cột hay hàng khác ("Do not purchase
  /// if outer seal is broken or Metafolin…"), hay là tên thành phần khác có chữ của chất ("SPORTs Calcium Pyruvate",
  /// "AlphaSize alpha-glyceryl phosphoryl choline"). Tên chất chỉ có trong ngoặc nguồn mà trước ngoặc là chữ khác
  /// ("Advanced Formula Chloride (as Potassium Chloride)", "nesium (from Magnesium Oxide)") cũng vậy. Chỉ xét tên khớp
  /// đúng chữ; tên đọc sai (khớp gần) không xét.
  static bool _nameAfterOtherWords(String head, String nid) {
    final keys = [
      for (final (id, ks) in _nutrientPatterns)
        if (id == nid) ...ks,
    ];
    if (keys.isEmpty) return false;
    final lower = _matchable(head.toLowerCase());
    final outside = _outsideParens(lower);
    // "EFA Fiber Blend 636 mg": lượng của cả hỗn hợp, không phải của chất.
    if (_blendRe.hasMatch(outside)) return true;
    int first(String s) =>
        keys.map((k) => _keyIndex(s, k)).where((i) => i >= 0).fold(-1, (a, b) => a < 0 || b < a ? b : a);
    final at = first(outside);
    if (at < 0) {
      // Tên chỉ có trong ngoặc: trước ngoặc có chữ mà không nhận ra chất nào (kể cả khớp gần).
      return first(lower) >= 0 && RegExp('[a-z]{3,}').hasMatch(outside) && _matchName(outside) == null;
    }
    final words = RegExp('[a-z]{3,}').allMatches(outside.substring(0, at)).length;
    return words >= 2;
  }

  static String? _matchName(String lower, {bool notE = false, bool exact = false}) {
    for (final (nid, keys) in _nutrientPatterns) {
      if (notE && nid == 'vitE') continue;
      if (keys.any((k) => _hasKey(lower, k))) return nid;
    }
    for (final (nid, re) in _namePatterns) {
      if (re.hasMatch(lower)) return nid;
    }
    if (_cholineBitartrate(lower)) return 'choline';
    if (exact) return null;
    if (_misreadVitamin(lower) case final nid?) return nid;
    if (_misreadFiber(lower)) return 'fiber';
    if (_betaCaroteneAt(lower) != null) return 'vitA';
    // Fuzzy matching cho các lỗi OCR mất/sai 1–2 ký tự.
    for (final (kw, nid) in _fuzzyKeywords) {
      if (notE && nid == 'vitE') continue;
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
    if (explicitElemental || _saysElemental(text)) return (NutrientForm.unknown, CompoundKind.elemental);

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
        if (exact.any(token.contains) || _isMisreadCompound(token, fuzzy, dist)) {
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

  /// Khoáng mà nhãn hay ghi theo khối lượng hợp chất: tên (đã bỏ dấu) và ký hiệu hóa học, để nhận lượng của chính chất
  /// ghi kèm, vd. "tương đương 10 mg kẽm", "48 mg Mg2+" (kiểm toán 24/12/2026, D04). Natri, clorua chỉ nhận khi là tên
  /// đứng riêng nên không có ở đây.
  static const _elements = <String, (String names, String symbol)>{
    'calcium': ('calcium|canxi|calci', 'Ca'),
    'iron': ('iron|sat', 'Fe'),
    'magnesium': ('magnesium|magnesi|magie|magne', 'Mg'),
    'zinc': ('zinc|kem', 'Zn'),
    'selenium': ('selenium|selen', 'Se'),
    'copper': ('copper|dong', 'Cu'),
    'iodine': ('iodine|iodide|iod|iot', 'I'),
    'phosphorus': ('phosphorus|phot ?pho|phospho', 'P'),
    'potassium': ('potassium|kali', 'K'),
    'manganese': ('manganese|mangan', 'Mn'),
    'molybdenum': ('molybdenum|molybden|molypden|molipden|molibden', 'Mo'),
    'chromium': ('chromium|crom', 'Cr'),
    'boron': ('boron|bo', 'B'),
    'vanadium': ('vanadium|vanadi', 'V'),
    'fluoride': ('fluoride|florua|flo', 'F'),
  };

  /// Chữ của tên hợp chất khoáng (đã bỏ dấu): theo tên dòng khoáng trong NIH DSLD và cách viết trên nhãn Việt. "Oxidase",
  /// "antioxidant", "superoxide dismutase" không phải oxit.
  static final _saltRe = RegExp(
    '(?<!anti|super)ox(?:id|yd|it)(?!a)|carbonat|cacbonat|citrat|sul(?:f|ph)at|sunfat|gluconat|glucarat|saccharat|'
    'fumarat|lactat(?!i)|ch?lorid|clorua|phosphat|photphat|picolinat|nicotinat|glycin|chelat|malat|aspart|orotat|'
    'ascorbat|taur(?:in)?at|threonat|succin|acetat|axetat|selen(?:it|at)|molybdat|methion|histidin|arginat|lysinat|'
    r'pidolat|carnosin|amino|protein|yeast(?!\W*free)|nam men|edta|ethylenediamin|\bhmb\b|butyrat|pyruvat|folinat|'
    r'casein|glutarat|capro|caprylat|octanoat|undecylenat|propionat|formate\b|salicylat|sorbat|silicat|nitrat|phytat|'
    r'pangamat|apatit|\bmch[ac]\b|'
    r'\baep\b|bentonit|docusat|acesulfam|chlorophyl|lipoic|polysac+harid|polymaltos|carbonyl|coral|san ho|'
    'algae|seaweed|tao bien|lithothamn',
  );

  /// Iốt, flo là phần âm của muối: "iodide", "fluoride" đứng riêng là tên chất, có tên kim loại đứng trước mới là hợp
  /// chất ("Potassium Iodide").
  static final _halideRe = RegExp(
    r'\b(?:potassium|sodium|calcium|stannous|kali|natri)\s+(?:iod(?:id|ua|at)|fluorid|florua)',
  );

  /// Tên hợp chất hay gặp, để nhận cả khi OCR đọc sai một, hai chữ ("Oxlde", "Citrale").
  static const _saltWords = [
    'oxide', 'carbonate', 'citrate', 'sulfate', 'gluconate', 'fumarate', 'lactate', 'chloride', 'phosphate', //
    'picolinate', 'glycinate', 'bisglycinate', 'chelate', 'malate', 'aspartate', 'orotate', 'threonate', 'acetate',
    'methionine',
  ];

  /// Chữ đứng trước tên hợp chất cho biết đó là nguồn, con số là của chất: "as", "from", "dưới dạng", "từ", kể cả các
  /// cách OCR hay đọc sai ("las", "fas", "os", "rom", "trom") hay đọc dính ("asPotassium"). Rộng hơn
  /// [elementalSourceMarkers]: ở đây chỉ để không bắt người dùng kiểm thừa, không đổi số.
  static final _sourceWordRe = RegExp(
    '^(?:.?as|[odiz]s|a[f5]|form|dang|tu|nguon|'
    '(?:as|from)(?:di|tri|mono)?(?:calcium|magnesium|zinc|copper|cupric|mangan|chromi|potassium|sodium|ferr|iron|selen|'
    r'molyb)\w*)$',
  );

  static bool _isSourceWord(String word) => _sourceWordRe.hasMatch(word) || _fuzzyEquals(word, 'from', 1);

  /// Ngoặc nêu phần thêm vào, không phải tên hợp chất: "(with vitamin C ascorbate)".
  static final _addedGroupRe = RegExp(r'^\s*(?:with|plus|and|va|kem|\+|&)(?![a-z])');

  static final _anyAmountRe = RegExp(r'\d\s*(?:mg|mcg|[µμu]g|g)(?![a-z])');

  static String _roundBrackets(String s) => s.replaceAll(RegExp(r'[\[{]'), '(').replaceAll(RegExp(r'[\]}]'), ')');

  /// Bỏ dấu, viết thường, đổi mọi loại ngoặc thành ngoặc tròn; độ dài giữ nguyên nên vị trí không đổi.
  static String _foldBrackets(String s) => _roundBrackets(foldVietnameseChars(s));

  /// Vị trí tên hợp chất của khoáng [nid] trong [part] (đã qua [_foldBrackets]); -1 khi không có.
  static int _saltAt(String nid, String part) {
    if (nid == 'iodine' || nid == 'fluoride') return _halideRe.firstMatch(part)?.start ?? -1;
    final m = _saltRe.firstMatch(part);
    if (m != null) return m.start;
    for (final w in _wordRe.allMatches(part)) {
      if (_saltWords.any((s) => _fuzzyEquals(w[0]!, s, s.length >= 9 ? 2 : 1))) return w.start;
    }
    return -1;
  }

  /// [part] nêu hợp chất của khoáng [nid] mà không có chữ cho biết đó là nguồn đứng trước ("tự nhiên" không phải "từ").
  static bool _bareSalt(String nid, String part) {
    final at = _saltAt(nid, part);
    if (at < 0) return false;
    final before = part.substring(0, at).replaceAll('tu nhien', ' ');
    return !_wordRe.allMatches(before).any((w) => _isSourceWord(w[0]!));
  }

  /// Phần tên [name] (trước lượng) của dòng khoáng [nid] nêu hợp chất mà không nói con số là lượng của chất: "Magnesium
  /// oxide", "Zinc (zinc gluconate)". Ngoặc ghi riêng lượng của hợp chất ("Kẽm (kẽm gluconat 70 mg)") thì con số ngoài
  /// ngoặc là của chất.
  static bool _namesSalt(String nid, String name) {
    if (!_elements.containsKey(nid)) return false;
    final t = _foldBrackets(name);
    return _bareSalt(nid, _outsideParens(t)) ||
        _outerGroups(t).any((g) => !_anyAmountRe.hasMatch(g) && !_addedGroupRe.hasMatch(g) && _bareSalt(nid, g));
  }

  /// Phần của [head] (chữ trước lượng của dòng) là tên của chính dòng: bỏ lượng và số % của cột bên cạnh đứng trước
  /// ("… fumarate) 1 mg 6% Molybdenum").
  static String _ownHead(String head) {
    var from = 0;
    for (final m in _amountUnitRe.allMatches(head)) {
      if (_depthAt(head, m.start) <= 0) from = _percentAfterRe.matchAsPrefix(head, m.end)?.end ?? m.end;
    }
    return head.substring(from);
  }

  /// Chỗ hết chữ dẫn trước tên (chữ đã bỏ dấu): "Thành phần:", "Mỗi viên chứa", "Each softgel contains".
  static final _leadInEndRe = RegExp(
    r'(?::(?!\d)|(?<![a-z])(?:contains?|provides?|co chua|chua|cung cap)(?![a-z]))\s*:?\s*',
  );

  /// [head] bỏ chữ dẫn đứng trước tên: "Thành phần (1 viên): Beta caroten", "Mỗi viên chứa Beta caroten". Chữ dẫn có
  /// tên một chất ("Vitamin A: beta-carotene") thì giữ, vì đó mới là tên của dòng.
  static String _withoutLeadIn(String head) {
    final folded = foldVietnameseChars(head);
    final end = _leadInEndRe
        .allMatches(folded)
        .where((m) => _depthAt(head, m.start) <= 0 && _anyLetterRe.hasMatch(folded.substring(m.end)))
        .lastOrNull
        ?.end;
    return end == null || _matchName(head.substring(0, end).toLowerCase()) != null ? head : head.substring(end);
  }

  /// Ngoặc mà hàng [row] đóng lại mở từ một trong ba hàng ngay trên bằng "as", "from"…, vd. "Potassium (from EDTA
  /// dipotassium magnesium salt" trên "dihydrate, potassium bicarbonate) 390 mg": tên hợp chất trong đó là nguồn.
  static bool _sourceOpenedAbove(List<String> rows, int row) {
    final above = _foldBrackets(rows.sublist(math.max(0, row - 3), row).join(' ')).split(')').last;
    return _wordRe.allMatches(above).any((w) => _isSourceWord(w[0]!));
  }

  /// "Magnesium oxide 400 mg (60% elemental)": tỷ lệ, không nói con số là lượng nguyên tố.
  static final _elementalShareRe = RegExp(r'\d\s*%\s*(?:of\s+)?(?:elementa\w{0,2}|nguyen to)(?![a-z])');

  /// "Element" trong tên hàng, "nguyên tố vi lượng" không phải "elemental".
  static final _elementNounRe = RegExp(r'\belements?\b|nguyen to(?=\s+(?:vi|da)\s+luong)');

  /// Nhãn nói rõ lượng là lượng nguyên tố ("elemental", "nguyên tố"), kể cả OCR đọc sai một, hai chữ.
  static bool _saysElemental(String text) {
    final t = foldVietnameseChars(text).replaceAll(_elementalShareRe, ' ').replaceAll(_elementNounRe, ' ');
    return t.contains('elemental') || t.contains('nguyen to') || _fuzzyContains(t, 'elemental', maxDist: 2);
  }

  /// "tương đương", "equiv.", "providing"… (đã bỏ dấu). [_equalsRe]: chỉ các chữ nói hai lượng là một.
  static const _equals = r'equiv[a-z]*|equals?|tuong duong|tuong ung|td';
  static final _equalsRe = RegExp('(?<![a-z])(?:$_equals)(?![a-z])|[=≈]');
  static final _startsWithEquals = RegExp('^[\\s,;:.(]*(?:$_equals)(?![a-z])');

  /// "100 micrograrmsequiv. to Pyridoxine (Vitamin B6) 600 micrograms": khối lượng muối đọc hỏng đứng trước tên vitamin.
  static final _saltEqualsRe = RegExp(r'^\D{0,40}\d.*?equiv[a-z]*\.?\s+to\s+', caseSensitive: false);
  static final _endsWithEquals = RegExp('(?<![a-z])(?:$_equals)[\\s.]*\$');
  static final _givesRe = RegExp(
    '(?<![a-z])(?:$_equals|eq|provid(?:es|ing|e)|yield(?:s|ing)?|suppl(?:ies|ying|y)|deliver(?:s|ing)?|'
    'contain(?:s|ing)?|cung cap|co chua|chua)(?![a-z])|[=≈]',
  );

  /// "(100 mg elemental magnesium per capsule)": lượng của một viên, không phải của cả khẩu phần như số trên hàng.
  static final _perUnitRe = RegExp(
    r'^\s*(?:(?:per|moi|trong|/)(?!\s*(?:(?:1|mot|moi)\s+)?(?:serving|khau phan))|each)',
  );

  /// Đầu cụm hay đầu hàng nói tiếp về lượng vừa đọc: ngoặc, "tương đương"…
  static final _clauseLeadRe = RegExp(r'^[\s,;:.\-–—]*(?:\(|(?=[=≈a-z]))');

  static const _elementalWord = r'(?:elementa\w{0,2}|nguyen to)';

  /// Tên khoáng [nid] (đã bỏ dấu) đứng ngay sau lượng: "10 mg kẽm", "65 mg of elemental iron", "10 mg elemental".
  static RegExp _elementAfterRe(String nid) => RegExp(
    '^\\s*(?:(?:of|la|pure|ion|ionic)\\s+)*(?:$_elementalWord\\s+)?(?:${_elements[nid]!.$1})(?![a-z])(?:\\s+$_elementalWord)?'
    '|^\\s*(?:of\\s+)?$_elementalWord(?![a-z])',
  );

  /// Tên khoáng [nid] (đã bỏ dấu) đứng ngay trước lượng: "kẽm 10 mg", "kẽm nguyên tố: 10 mg", "calcium (Ca) 500 mg".
  static RegExp _elementBeforeRe(String nid) => RegExp(
    '(?<![a-z])(?:(?:$_elementalWord\\s+)?(?:${_elements[nid]!.$1})(?:\\s*\\(\\s*[a-z]{1,3}\\d?\\+*\\s*\\))?(?:\\s+$_elementalWord)?|$_elementalWord)'
    r'[\s:=~.\-–]*$',
  );

  /// Ký hiệu hóa học của khoáng [nid] (đúng chữ hoa, chữ thường): "48 mg Mg2+", "Zn 10 mg".
  static RegExp _symbolAfterRe(String nid) => RegExp('^\\s*${_elements[nid]!.$2}(?![A-Za-zÀ-ỹ])');
  static RegExp _symbolBeforeRe(String nid) =>
      RegExp('(?<![A-Za-zÀ-ỹ])${_elements[nid]!.$2}(?:\\s?\\d?\\s?\\+{1,2})?[\\s:=~.\\-–]*\$');

  /// Khối lượng tính bằng µg; null khi không phải đơn vị khối lượng.
  static double? _massUg(Match m) {
    final amount = _parseNumber(m.group(1)!);
    return amount == null || amount <= 0 ? null : _ugOf(amount, _ocrUnit(m.group(2)!));
  }

  static double? _ugOf(double amount, LabelUnit? unit) => switch (unit) {
    LabelUnit.ug => amount,
    LabelUnit.mg => amount * 1e3,
    LabelUnit.g => amount * 1e6,
    _ => null,
  };

  /// Lượng của chính khoáng [nid] ghi trong [text] (mỗi cụm hay hàng một dòng), và chỗ phần ghi đó kết thúc: "(tương
  /// đương 10 mg kẽm)", "equiv. zinc 5 mg", "(65 mg elemental iron)". Null khi không có, hay có nhiều số khác nhau.
  ///
  /// [namesSalt]: tên dòng nêu hợp chất, nên lượng của chất trong ngoặc là đủ ("Zinc sulfate 220 mg (zinc 50 mg)"). Tên
  /// không nêu hợp chất thì phải có chữ "elemental", "nguyên tố" hay "tương đương": "Magnesium 100 mg (magnesium 50 mg
  /// per capsule)" không đổi lượng.
  static ({RegExpMatch match, int end})? _elementAmount(String text, String nid, {required bool namesSalt}) {
    final t = _foldBrackets(text);
    final all = _amountUnitRe.allMatches(text).toList();
    ({RegExpMatch match, int end})? found;
    for (final (i, m) in all.indexed) {
      final mass = _massUg(m);
      if (mass == null) continue;
      final open = _enclosingParen(t, m.start);
      // Chữ sát trước lượng: từ lượng trước (hay phần vừa nhận) hoặc từ ngoặc gần nhất.
      final from = [
        if (i > 0) all[i - 1].end,
        open >= 0 ? open + 1 : t.lastIndexOf(')', m.start) + 1,
        ?found?.end,
      ].reduce(math.max);
      if (from > m.start) continue;
      final before = t.substring(from, m.start);
      // Chữ sát sau lượng: tới lượng sau, hết ngoặc, hay (ngoài ngoặc) hết hàng.
      final close = _unopenedCloseAt(t.substring(m.end));
      final lineEnd = open < 0 ? t.indexOf('\n', m.end) : -1;
      final to = [
        i + 1 < all.length ? all[i + 1].start : t.length,
        if (open >= 0 && close >= 0) m.end + close,
        if (lineEnd >= 0) lineEnd,
      ].reduce(math.min);
      final after = t.substring(m.end, to);
      final lead = _elementBeforeRe(nid).firstMatch(before);
      var tail = _elementAfterRe(nid).firstMatch(after);
      // "1000 mg elemental magnesium 100 mg": tên đứng sát trước lượng sau là của lượng sau.
      if (tail != null &&
          open < 0 &&
          after.substring(tail.end).trim().isEmpty &&
          i + 1 < all.length &&
          to == all[i + 1].start) {
        if (!_givesRe.hasMatch(before)) tail = null;
      }
      final symbol = _symbolAfterRe(nid).firstMatch(text.substring(m.end, m.end + after.length));
      if (lead == null &&
          tail == null &&
          symbol == null &&
          !_symbolBeforeRe(nid).hasMatch(text.substring(from, m.start))) {
        continue;
      }
      // "10 mg kẽm gluconat", "potassium iodide 196 mcg": lượng của hợp chất.
      final rest = after.substring(tail?.end ?? symbol?.end ?? 0).split(RegExp('[,;()]')).first;
      if ((tail != null && _bareSalt(nid, rest)) || (lead != null && _halideRe.hasMatch(before))) continue;
      if (_perUnitRe.hasMatch(rest)) continue;
      final elemental = RegExp(_elementalWord).hasMatch('${lead?[0] ?? ''} ${tail?[0] ?? ''}');
      final stated = namesSalt ? open >= 0 || _givesRe.hasMatch(before) : _equalsRe.hasMatch(before);
      if (!elemental && !stated) continue;
      final end = open >= 0 && close >= 0 ? m.end + close + 1 : m.end + (tail?.end ?? symbol?.end ?? 0);
      if (found == null) {
        found = (match: m, end: end);
      } else if (!_sameAmount(_massUg(found.match)!, mass)) {
        return null;
      }
    }
    return found;
  }

  /// Vị trí ngoặc mở gần nhất còn chưa đóng trước [index]; -1 khi không ở trong ngoặc.
  static int _enclosingParen(String s, int index) {
    var depth = 0;
    for (var i = index - 1; i >= 0; i--) {
      if (s[i] == ')') depth++;
      if (s[i] == '(' && --depth < 0) return i;
    }
    return -1;
  }

  /// Cụm hay hàng [line] nói tiếp về lượng của khoáng [nid] vừa đọc: mở đầu bằng ngoặc, "tương đương"…; sau dòng nêu hợp
  /// chất ([namesSalt]) thì cả "Elemental Magnesium 100 mg", "Kẽm nguyên tố: 10 mg".
  static bool _continuesAmount(String line, String nid, {required bool namesSalt}) {
    final t = _foldBrackets(line);
    final lead = _clauseLeadRe.firstMatch(t);
    if (lead == null) return false;
    if (lead[0]!.endsWith('(')) return true;
    final rest = t.substring(lead.end);
    if (_givesRe.matchAsPrefix(rest) != null) return true;
    final names = _elements[nid]!.$1;
    return namesSalt &&
        RegExp('$_elementalWord\\s+(?:$names)(?![a-z])|(?:$names)\\s+$_elementalWord').matchAsPrefix(rest) != null;
  }

  static bool _sameNutrient(String? a, String? b) => a == b || {a, b}.containsAll(const {'folate', 'folicAcid'});

  /// Mở đầu phần nêu dạng ở hàng dưới lượng: đầu hàng là ngoặc, "as", "from" hay "d-alpha"; giữa hàng thì phải có ngoặc
  /// và "as", "from". OCR hay đọc dấu ngoặc mở thành "[", "{" hay chữ dính liền ("las").
  static final _formBelowRe = RegExp(
    r'^[\s|]*(?:\((?!\s*(?:as|os|from)\s)|[(\[{lf]?\s*(as|os|from)\s+|(?=dl?[- ]alpha))|[(\[{]\s*(as|os|from)\s+',
    caseSensitive: false,
  );

  /// Phần nêu dạng của chất [nid] trong [row]: chữ của phần đó, có đọc ra ngoặc mở và ngoặc đóng không, chữ đứng trước và
  /// đứng sau. Null khi không có.
  static ({String text, bool opened, bool closed, String before, String after})? _formPartOf(String row, String nid) {
    for (final m in _formBelowRe.allMatches(row)) {
      final rest = row.substring(m.end);
      final close = _unopenedCloseAt(rest);
      final text = close < 0 ? rest : rest.substring(0, close);
      if (!_sameNutrient(_matchNutrientId(text.toLowerCase()), nid)) continue;
      return (
        text: (m[1] ?? m[2]) == null ? text : 'as $text',
        opened: m[0]!.contains(RegExp(r'[(\[{]')),
        closed: close >= 0,
        before: row.substring(0, m.start),
        after: close < 0 ? '' : rest.substring(close + 1),
      );
    }
    return null;
  }

  /// Hàng của [p] không nêu dạng mà hàng ngay dưới nêu dạng của đúng chất đó, vd. "Vitamin E 90 mg 600%" rồi "(as
  /// dl-alpha tocopheryl acetate)": tính như in cùng hàng.
  ///
  /// Chữ của cột bên cạnh có thể lẫn vào hàng dưới ("Gel (as d-alpha tocopheryl acetate USP/NF) Q-Gel®"). Có chữ đứng
  /// trước thì phần nêu dạng có thể là của chất kia ("Silicon (as Choline-Stabilized Orthosilicic Acid)"), nên chỉ nhận
  /// khi đó là dạng chỉ chất này mới có.
  static ParsedIngredientLine _withFormBelow(ParsedIngredientLine p, List<String> rows, Set<int> unclearAlpha) {
    final nid = p.nutrientId;
    if (nid == null || p.amount == null || p.rawRows.isEmpty) return p;
    final at = p.rawRows.last + 1;
    // Vòng đọc đã lấy chữ dạng của hàng dưới.
    final attached = p.rawRows.first == at;
    if (at >= rows.length || (p.labelForm != null && !attached)) return p;
    final part =
        _formPartOf(rows[at], nid) ??
        (attached
            ? (
                text: rows[at],
                opened: false,
                closed: rows[at].contains('(') && _openParensBetween(rows, at, at + 1) == 0,
                before: '',
                after: '',
              )
            : null);
    if (part == null) return p;
    // Lượng cùng hàng, không có tên riêng: là lượng của phần nêu dạng đó, chưa chắc của cả [p].
    final tail = _outsideParens(part.closed ? part.after : part.text);
    final m = _amountUnitRe.firstMatch(tail);
    final ownAmount = m != null && (!part.closed || !_letterRe.hasMatch(tail.substring(0, m.start)));
    final before = _outsideParens(part.before).trim();
    if (!attached && (ownAmount || _amountUnitRe.hasMatch(before) || _matchNutrientId(before.toLowerCase()) != null)) {
      return p;
    }
    // Phần nêu dạng chưa hết: đọc tiếp tới hàng có dấu đóng ngoặc.
    final used = [at];
    final parts = [part.text];
    var closed = part.closed;
    for (var k = at + 1; !closed && k < rows.length && k <= at + 2 && !_amountUnitRe.hasMatch(rows[k]); k++) {
      final close = _unopenedCloseAt(rows[k]);
      parts.add(close < 0 ? rows[k] : rows[k].substring(0, close));
      closed = close >= 0;
      used.add(k);
    }
    final text = closed ? parts.join(' ') : part.text;

    var form = p.form;
    if (form == NutrientForm.unknown && p.compoundKind == CompoundKind.elemental && !_danglingRe.hasMatch('($text')) {
      final lower = text.toLowerCase();
      // Dạng tính nhẹ hơn "chưa rõ" chỉ nhận khi chắc phần nêu dạng nói về cả lượng của [p]; ngoặc mở từ hàng có lượng thì
      // không chắc: "Vitamin A 900 mcg RAE (40%" rồi "as beta-carotene)".
      final unsure = ownAmount || _openParensBetween([p.rawLine], 0, 1) > 0;
      // Các hàng kề bên, xa hơn khi không thấy ngoặc đóng: nhắc "dl" hay axit folic thì có thể là dạng trộn.
      final end = math.min(closed ? used.last + 2 : at + 4, rows.length);
      final near = [p.rawLine, ...rows.getRange(at, end)].join(' ').toLowerCase();
      switch (nid) {
        case 'vitE':
          final mixed = _vitEForm(near, unclear: true) == NutrientForm.synthetic2r;
          form = _vitEForm(lower, unclear: unsure || mixed || used.any(unclearAlpha.contains));
        case 'folate' when p.folicAcidUg == null && !unsure:
          form = _folateForm(lower, p.unit);
          if (form == NutrientForm.naturalFolate && _folicWordRe.hasMatch(near)) form = NutrientForm.unknown;
        case 'vitA':
          form = _vitAForm('${p.rawLine} $text'.toLowerCase());
          if (form == NutrientForm.betaCarotene) {
            final amount = _amountOf(p.rawLine)!;
            final after = [
              '${p.rawLine.substring(amount.end)} (${part.text}${part.closed ? ')' : ''}${part.after}',
              ...rows.skip(at + 1).take(2),
            ].join('\n');
            final whole = !unsure && part.opened && closed && before.isEmpty;
            if (!whole || !_onlyBetaCarotene(p.rawLine.substring(0, amount.start), after)) form = NutrientForm.unknown;
          }
        case 'calcium' || 'iron':
          final (f, kind) = classifyMineral(nid, lower);
          if (kind == CompoundKind.elemental) form = f;
      }
    }
    final known = form != p.form;
    final labelForm = closed && (known || before.isEmpty) && _usableForm(text) ? _cleanForm(text) : null;
    if (!known && (p.labelForm != null || labelForm == null)) return p;
    return p.copyWith(
      form: form,
      labelForm: p.labelForm ?? labelForm,
      rawRows: {
        ...closed ? used : [at],
        ...p.rawRows,
      }.toList(),
    );
  }

  /// `, ` hay `;` rồi chữ; hoặc dấu phẩy dính liền chữ hoa (nhãn viết liền, OCR mất dấu cách: "…(0%DV),Sodium 55mg");
  /// hoặc sau số % của một lượng OCR đọc mất chữ số ("Vit. E Zmg 50% Vit. B, 2mg 120%": 2 mg không phải của vitamin E).
  static final _segmentBreakRe = RegExp(
    r'[;,]\s+(?:[;,]\s*)*(?=[a-zA-ZÀ-ỹ(])|[;,](?=[A-Z])'
    r'|(?<=\s[a-zA-Z]{1,2}\s?(?:mg|mcg)\s+\d{1,4}\s*%)\s+(?=[a-zA-ZÀ-ỹ])',
  );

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

  /// Đầu hàng còn lại của "… equiv. to" hàng trên: "to Vitamin A 225 micrograms RE".
  static final _equalsToRe = RegExp(r'^\s*(?:equiv\w*\.?\s+)?to\s+(?=vi?t)', caseSensitive: false);

  static final _asSourceRe = RegExp(r'\(\s*(?:as|from)\b|\s[l{\[(|]as\b', caseSensitive: false);

  /// Dòng ghép của "Magnesium (magnesium bisglycinate," với "magnesium oxide) 200 mg", để giữ đủ các dạng. Hàng trên có
  /// thể lẫn chữ của cột bên cạnh ("…bisglycinate, A factor in the"): chỉ giữ cụm có tên hợp chất. Null khi hàng trên
  /// không mở phần nguồn, hay hàng này có ngoặc riêng.
  static String? _joinedSource(String context, String line, String nid) {
    final open = context.indexOf('(');
    if (open <= 0 || context.contains(')') || line.contains('(')) return null;
    if (_matchNutrientId(context.substring(0, open).toLowerCase()) != nid) return null;
    final kept = [
      for (final c in context.substring(open + 1).split(','))
        if (_formWordRe.hasMatch(c.toLowerCase())) c.trim(),
    ];
    return kept.isEmpty ? null : '${context.substring(0, open)}(${kept.join(', ')}, $line';
  }

  /// Hàng khoáng ghi lượng của chính chất liền với lượng hợp chất, không có ngoặc: "Kẽm gluconat 70 mg tương đương 10 mg
  /// kẽm", "Kẽm gluconat tương đương 10 mg kẽm 70 mg". Trả chỗ kết thúc phần ghi đó, tính từ đầu [p], để không cắt rời nó
  /// khỏi tên; null khi lượng [m] hay lượng kế tiếp [next] không phải của chất đứng đầu đoạn.
  static int? _elementClauseEnd(String p, int start, RegExpMatch m, RegExpMatch? next) {
    final nid = _matchNutrientId(p.substring(start, m.start).toLowerCase());
    if (nid == null || !_elements.containsKey(nid)) return null;
    final further = next == null ? null : _amountUnitRe.allMatches(p, next.end).firstOrNull;
    final part = p.substring(start, further?.start);
    final found = _elementAmount(part, nid, namesSalt: _namesSalt(nid, p.substring(start, m.start)));
    if (found == null) return null;
    final at = start + found.match.start;
    return at == m.start || at == next?.start ? start + found.end : null;
  }

  /// Số % của cột bên trái dính vào đầu hàng ("125% Chloride 72 mg", "50% Selenium 55 mcg"): không thuộc hàng này. "29%
  /// as beta-carotene" là phần nêu dạng, giữ.
  static final _otherColumnPercentRe = RegExp(
    r'^(?:\d{1,4}(?:[.,]\d+)?\s*%+[\s*†‡|]*)+(?=[a-zA-ZÀ-ỹ]{3})(?!(?:from|daily)\b)',
    caseSensitive: false,
  );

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
        final p = part.trim().replaceFirst(_otherColumnPercentRe, '');
        if (p.isEmpty) continue;
        // Chỉ cắt ở lượng nằm ngoài ngoặc: "Calcium (S. cerevisiae; 2000 mg) 100 mg" là một thành phần.
        final matches = [
          for (final m in _amountUnitRe.allMatches(p))
            if (_depthAt(p, m.start) == 0) m,
        ];
        if (matches.length <= 1) {
          segments.add((p, ri));
        } else {
          // Nhiều cặp số + đơn vị nối liền không dấu phẩy: cắt ngay sau mỗi đơn vị.
          var start = 0;
          for (final (k, m) in matches.indexed) {
            if (m.start < start) continue;
            final last = _elementClauseEnd(p, start, m, k + 1 < matches.length ? matches[k + 1] : null) ?? m.end;
            // Số % ngay sau lượng thuộc lượng đó ("Vitamin A 3,500 IU 70% Phosphorus 50 mg").
            final end = _percentAfterRe.matchAsPrefix(p, last)?.end ?? last;
            final slice = p.substring(start, end).trim();
            if (slice.isNotEmpty) segments.add((slice, ri));
            start = end;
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

  /// "400 IU" OCR đọc thành "4001U"/"400lU": chữ I đọc thành 1 hay l dính vào số.
  static final _iuAsDigitRe = RegExp(r'(?<=\d)[1lI]U\b');

  /// Các dạng khác OCR đọc "IU": "400 |L", "600 IJ", "10 1L", "2000 |U", "400|1U", "1000 1.U.", "400 1.0.".
  static final _iuOcrRe = RegExp(r'(?<=\d)\s?(?:[|lI1]{1,2}[UJL]|[1lI|]\.\s?(?:[Uu]\.?|[O0]\.))(?![a-zA-Z0-9])');

  /// Dấu chấm dẫn dòng giữa tên và lượng ("Niacinamide......30 mg", "(… gluconate).1 mg"): bỏ, không thì thành số
  /// ".30", ".1". Số thập phân thiếu số 0 đầu có dấu cách trước (" .025 mg") vẫn giữ.
  static final _leaderRunRe = RegExp(r'\.{3,}');

  /// Số thập phân thiếu số 0 đầu (" .025 mg"): thêm số 0 trước khi bỏ dấu chấm dẫn dòng, không thì "...... .025 mg"
  /// thành 25 mg.
  static final _leadingZeroDecimalRe = RegExp(r'(?<=\s)\.(?=0\d)');

  /// Dấu chấm sót trước lượng có từ hai chữ số, chữ số đầu khác 0 (" .25 mg", " .680 mcg"); " .025 mg", " .5 mg" giữ.
  static final _strayLeaderDotRe = RegExp(r'(?<=\s)\.(?=[1-9]\d)');

  static final _leaderDotsRe = RegExp(r'(?:\.\s?){2,}|…+|(?<=[a-zA-Z)])\.(?=\d)');

  /// Chữ O đọc nhầm thay số 0 giữa các chữ số hay ngay trước đơn vị: "1Omg" là 10 mg.
  /// Số 1 đọc thành chữ I hay l ngay trước đơn vị: "Manganese Img" là 1 mg.
  static final _letterOneBeforeUnitRe = RegExp(r'(?<=\s)[Il](?=(?:mg|mcg|g)\b)');

  static final _letterOInNumberRe = RegExp(r'(?<=\d)[oO](?=\d|\s*(?:mg|mcg|ma|iu)\b)', caseSensitive: false);

  /// Số 0 đọc thành chữ dính sau số, ngay trước đơn vị: "Magnesium 10G mg" là 100 mg, không phải 10 g. Số đoán, dòng
  /// cần kiểm (trừ khi khớp số %).
  static final _letterAsZeroRe = RegExp(r'(?<=\d)[GQDCc](?=\s*(?:mg|mcg)\b)');

  /// "Selenium 55 m 100%": đơn vị chỉ còn chữ "m", sau đó là số %. Trước lượng không có số khác ngoài số của vitamin.
  static final _cutUnitRe = RegExp(
    r'^((?:\D|(?<=[a-z]-?)\d{1,2}(?=[\s),]))*?)(\d+(?:[.,]\d+)?)\s*m(?=\s+\d{1,3}\s*%)',
    caseSensitive: false,
  );

  /// Chất mà nhãn luôn in bằng µg, để đoán đơn vị cụt ([_cutUnitRe]). Không có chất in bằng cả hai đơn vị (đồng,
  /// mangan) hay có đơn vị riêng (folate, vitamin A).
  static const _alwaysMicrograms = {'vitD', 'vitK', 'vitB12', 'biotin', 'iodine', 'selenium', 'chromium', 'molybdenum'};

  /// Hàng có đơn vị cụt, viết lại với đơn vị nhãn luôn in của chất đó; null khi không phải hay không chắc đơn vị nào.
  /// Đơn vị đoán, dòng cần kiểm.
  static String? _withCutUnit(String row) {
    final l = row.replaceFirst(_otherColumnPercentRe, '');
    final m = _cutUnitRe.firstMatch(l);
    if (m == null) return null;
    // Hàng phải mở đầu bằng đúng tên chất: "Phgsohonis fps Dicalcium Phosphate) 20 m 2%" không phải canxi.
    final nid = _bareNutrientRow(m[1]!, nameOnlyRow: true);
    final unit = _alwaysMicrograms.contains(nid) ? 'mcg' : (_milliScale.contains(nid) ? 'mg' : null);
    return unit == null ? null : '${m[1]}${m[2]} $unit${l.substring(m.end)}';
  }

  /// "d-alpha" là một từ riêng: không khớp "mixed alpha".
  static final _dAlphaRe = RegExp(r'\bd[- ]alpha');

  /// [uncertainRows]: chỉ số hàng trong [rows] mà bước dựng bảng không chắc lượng thuộc hàng nào.
  /// [rereadRows]: hàng lấy từ lần đọc thứ hai của một ảnh (`LabelSecondRead`) → hàng đầu tiên của ảnh đó; chất đã có
  /// dòng cùng lượng từ lần đọc đầu của chính ảnh đó thì không thêm dòng nữa.
  static ParsedLabelPackage parsePackage(
    List<String> rows, {
    Set<int> uncertainRows = const {},
    Map<int, int> rereadRows = const {},
  }) {
    // "d\uFFFD-alpha": nhìn trên ảnh không rõ là "d" hay "dl" (`DlAlphaCheck`), nên hàng đó không nhận dạng tự nhiên.
    final unclearAlpha = {
      for (final (i, l) in rows.indexed)
        if (l.contains(unreadableChar)) i,
    };
    final rawLines = unclearAlpha.isEmpty ? rows : [for (final l in rows) l.replaceAll(unreadableChar, '')];
    final guessedDigitRows = {
      for (final (i, l) in rows.indexed)
        if (_letterAsZeroRe.hasMatch(l) || _withCutUnit(l) != null) i,
    };
    // Nhãn kẻ dấu chấm dẫn dòng ("Biotin........ 300 mcg"): OCR hay để sót một dấu chấm trước lượng (" .5000 mcg").
    final dotLeaders = rawLines.where(_leaderRunRe.hasMatch).length >= 3;
    final indexed = _splitSegmentsIndexed([
      for (final l in rawLines)
        (dotLeaders ? l.replaceAll(_strayLeaderDotRe, '') : (_withCutUnit(l) ?? l))
            .replaceAll(_leadingZeroDecimalRe, '0.')
            .replaceAll(_leaderDotsRe, ' ')
            .replaceAll(_letterOInNumberRe, '0')
            .replaceAll(_letterAsZeroRe, '0')
            .replaceAll(_iuAsDigitRe, ' IU')
            .replaceAll(_iuOcrRe, ' IU')
            .replaceAll(_letterOneBeforeUnitRe, '1')
            .replaceAllMapped(_spacedBVitaminRe, (m) => '${m[1]}${m[2]}')
            .replaceAllMapped(_splitMineralRe, (m) => m[0]!.replaceAll(_syllableGapRe, '')),
    ]);
    final lines = [for (final (seg, _) in indexed) seg];
    final ingredients = <ParsedIngredientLine>[];
    final unrecognized = <UnrecognizedRow>[];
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
          // Câu hay phần nối của câu dòng trên (vd. "stearic acid."), không phải tên.
          !RegExp(r'[.,;]$').hasMatch(line.trimRight()) &&
          RegExp(r'[a-zA-ZÀ-ỹ]').hasMatch(line)) {
        suggestedName = line;
      }
    }

    // 2. Phân tích từng dòng thành phần (giữ ngữ cảnh tên chất qua cửa sổ 3 dòng).
    String? pendingNutrientId;
    int pendingIndex = -99;
    final contextBuffer = <String>[];
    // Đoạn [i] còn gần tên chất đang chờ lượng. Phần ngoặc nêu dạng vitamin A tràn xuống hàng dưới có thể bị tách thành
    // nhiều đoạn tại dấu phẩy ("Vitamin A (as" rồi "retinyl palmitate, natural, beta-carotene)"): còn trong ngoặc thì vẫn
    // tính là gần, không thì mất phần retinol.
    bool inPendingVitA(int i) =>
        pendingNutrientId == 'vitA' &&
        indexed[i].$2 - indexed[pendingIndex].$2 <= 2 &&
        _openParensBetween(contextBuffer, 0, contextBuffer.length) > 0;
    bool nearPending(int i, int segments) =>
        pendingNutrientId != null && (i - pendingIndex <= segments || inPendingVitA(i));
    // Dòng OCR gốc của thành phần vừa thêm, để nhận đoạn trong ngoặc ghi lại cùng chất.
    var lastAddedRaw = -1;
    // Chỉ số đoạn của từng thành phần (để chèn dòng chưa có lượng đúng thứ tự trên nhãn).
    final order = <int>[];
    // Hàng có tên chất mà không đọc được lượng (OCR mất hay đọc hỏng số, đơn vị): (đoạn, chất). Hàng không có dòng sau
    // mượn tên thì ra một dòng chưa có lượng để người dùng nhập theo nhãn, thay vì bỏ mất.
    final nameOnly = <int, (String, String)>{};
    // Bảng Nutrition Facts của thực phẩm được in vitamin, khoáng chỉ bằng % ("Vitamin A 45%", 21 CFR 101.9(c)(8)), khác
    // Supplement Facts phải in lượng: hàng chỉ có % ở đó không phải hàng mất lượng.
    final allLower = rawLines.join(' ').toLowerCase();
    final percentOnlyAllowed = !(allLower.contains('nutrition facts') && !allLower.contains('supplement'));
    // Chất xơ, natri, đường bổ sung trên Nutrition Facts luôn in lượng (21 CFR 101.9(c)(4), (6)): hàng chỉ có % là
    // hàng mất lượng.

    // Lượng của chính khoáng [nid] mà nhãn ghi kèm lượng hợp chất, ở dòng [text] (đoạn [i]) hay ở cụm, hàng ngay sau.
    // Phần ghi kèm ở sau được cắt khỏi [lines] để không thành một dòng riêng. [rest]: chữ còn lại sau phần đó.
    ({RegExpMatch match, String text, String rest, List<int> rows})? statedElement(
      int i,
      String text,
      String nid, {
      required bool namesSalt,
    }) {
      final parts = [text];
      var found = _elementAmount(text, nid, namesSalt: namesSalt);
      final used = <int>[];
      for (var k = i + 1; found == null && k < lines.length && k <= i + 3; k++) {
        if (indexed[k].$2 - indexed[i].$2 > 2) break;
        final open = _openParensBetween([_foldBrackets(parts.join('\n'))], 0, 1) > 0;
        final waiting = used.isNotEmpty && !used.any((u) => _amountUnitRe.hasMatch(lines[u]));
        if (!open && !waiting && !_continuesAmount(lines[k], nid, namesSalt: namesSalt)) break;
        parts.add(lines[k]);
        used.add(k);
        found = _elementAmount(parts.join('\n'), nid, namesSalt: namesSalt);
      }
      if (found == null) return null;
      final all = parts.join('\n');
      final rest = all.substring(found.end);
      var row = used.isEmpty ? text : all.substring(0, found.end).replaceAll('\n', ' ');
      for (final u in used) {
        lines[u] = u == used.last && rest.length < lines[u].length
            ? lines[u].substring(lines[u].length - rest.length)
            : '';
      }
      // "Kẽm gluconat tương đương 10 mg kẽm 70 mg": số đứng ngay sau, cùng hàng, là khối lượng hợp chất.
      final k = i + 1;
      if (used.isEmpty && namesSalt && rest.trim().isEmpty && k < lines.length && indexed[k].$2 == indexed[i].$2) {
        final whole = _amountUnitRe.matchAsPrefix(lines[k]);
        final mass = whole == null ? null : _massUg(whole);
        if (mass != null && mass > _massUg(found.match)!) {
          row = '$row ${whole![0]}';
          lines[k] = lines[k].substring(whole.end);
        }
      }
      return (match: found.match, text: row, rest: rest, rows: [for (final u in used) indexed[u].$2]);
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lowerLine = line.toLowerCase();
      var m = _amountOf(line);
      // Tên chất đứng trước lượng là tên của lượng đó; chữ sau lượng có thể là tên ở cột bên cạnh ("Vitamin A
      // (Beta Carotene) 11,000 IU 220% Folate (5-MTHF)"). Không có tên trước lượng thì xét cả đoạn.
      // Tocopherol trên hàng này là nguồn của vitamin E khi hàng có số % giá trị hằng ngày (chỉ vitamin E có số đó), hay
      // khi phần nguồn mở từ hàng trên chưa hết ("Vitamin E (as d-alpha tocopherol and").
      final context = contextBuffer.join(' ');
      final sourceOfE =
          (_percentAfterRe.matchAsPrefix(line, m?.end ?? line.length)?[1] ?? '0') != '0' ||
          (pendingNutrientId == 'vitE' &&
              nearPending(i, 3) &&
              (_openParensBetween([context], 0, 1) > 0 || _danglingRe.hasMatch(context)));
      final headNutrient = m == null
          ? null
          : _matchNutrientId(line.substring(0, m.end).toLowerCase(), ownRow: !sourceOfE);
      var lineNutrient = headNutrient ?? _matchNutrientId(lowerLine, ownRow: !sourceOfE);
      // Tên chất chỉ có sau lượng thì lượng đó của hàng hay cột khác ("|Tanin B:) 24 mg 200%| Iron 18 mg 100%", chữ
      // mặt bên "… 264mg Iodine …"): lấy lượng đầu tiên đứng sau tên; không có thì hàng không chắc. Trừ đường bổ sung:
      // Nutrition Facts in lượng trước tên ("Includes 3g Added Sugars", 21 CFR 101.9(c)(6)(iii)).
      var amountBeforeName = false;
      if (m != null && headNutrient == null && lineNutrient != null && lineNutrient != 'addedSugar') {
        final first = m;
        RegExpMatch? after;
        String? afterId;
        for (final x in _amountUnitRe.allMatches(line)) {
          if (x.start < first.end) continue;
          afterId = _matchNutrientId(line.substring(0, x.end).toLowerCase(), ownRow: true);
          if (afterId != null) {
            after = x;
            break;
          }
        }
        if (after != null) {
          m = after;
          lineNutrient = afterId;
        } else {
          amountBeforeName = true;
        }
      }
      // Dòng tiêu đề bảng bỏ qua; trừ dòng có chất và lượng mà kèm "% DV" (nhãn viết liền: "Iron 1 mg (6% DV)").
      if (_ignoredHeaderWords.any(lowerLine.contains) && (m == null || lineNutrient == null)) continue;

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
        // Hàng ngay dưới chỉ có phần dạng của dòng vừa đọc: "Vitamin C 500 mg" rồi "(as ascorbic acid)".
        if ((line.startsWith('(') || RegExp(r'^as\b', caseSensitive: false).hasMatch(line)) &&
            ingredients.isNotEmpty &&
            indexed[i].$2 == lastAddedRaw + 1 &&
            ingredients.last.labelForm == null &&
            (lineNutrient == null || lineNutrient == ingredients.last.nutrientId)) {
          final lf = _labelFormOf(line);
          if (lf != null) {
            ingredients[ingredients.length - 1] = ingredients.last.copyWith(
              labelForm: lf,
              rawRows: [indexed[i].$2, ...ingredients.last.rawRows],
            );
            continue;
          }
        }
        if (lineNutrient != null) {
          final bare = _bareNutrientRow(line);
          final ri = indexed[i].$2;
          // Bảng in thành đoạn văn ("…, Zinc (as Zinc oxide) 1.4 mg, Copper (as Cupric oxide) …"): hàng có nhiều đoạn,
          // đoạn có phần nguồn mà mất lượng vẫn là một chất. Danh sách thành phần không có lượng thì không tính.
          final inProse =
              (_asSourceRe.hasMatch(line) || _equalsToRe.hasMatch(line)) &&
              indexed.any((e) => e.$2 == ri && _amountUnitRe.hasMatch(e.$1));
          if (bare != null &&
              (inProse || indexed.where((e) => e.$2 == ri).length == 1) &&
              (percentOnlyAllowed || !_percentOnlyRe.hasMatch(line) || _massRequired.contains(bare)) &&
              !_zeroPercentRe.hasMatch(line)) {
            nameOnly[i] = (bare, line);
          }
          if (lineNutrient != 'vitA' || !inPendingVitA(i)) contextBuffer.clear();
          contextBuffer.add(line);
          pendingNutrientId = lineNutrient;
          pendingIndex = i;
        } else if (nearPending(i, 2)) {
          contextBuffer.add(line);
        }
        continue;
      }

      final amount = _parseNumber(m.group(1)!);
      if (amount == null || amount <= 0) continue;
      if (_doseLimitRe.hasMatch(line.substring(0, m.start))) continue;
      // Hàng không chắc: thêm một số đứng riêng ngoài ngoặc trước lượng ("Zinc 8 42 mcg": OCR ghép hai hàng, không biết
      // số nào đúng), hay bước dựng bảng không chắc lượng thuộc hàng nào.
      // Đơn vị cụt hay hỏng ("63 mc", "35 mcn", "20 ncg") là dấu OCR đọc kém hàng đó: lượng cũng có thể sai.
      final rowUncertain =
          amountBeforeName ||
          _strayNumberBefore(line, m.start) ||
          _percentBefore(line, m.start) ||
          uncertainRows.contains(indexed[i].$2) ||
          guessedDigitRows.contains(indexed[i].$2) ||
          _isGuessedUnit(m.group(2)!) ||
          _letterGluedBefore(line, m.start) ||
          _garbledPercentAfterRe.hasMatch(line.substring(m.end));

      final unit = _ocrUnit(m.group(2)!);
      // "Thiamine nitrate 700 micrograms equiv. to Thiamine (Vitamin B1)" mà lượng của vitamin ở hàng dưới hay không đọc
      // được: 700 là khối lượng của muối. Ra dòng chưa có lượng; hàng dưới mở đầu bằng số thì là lượng của vitamin.
      final after = foldVietnameseChars(line.substring(m.end).toLowerCase());
      if (lineNutrient != null &&
          !_elements.containsKey(lineNutrient) &&
          _startsWithEquals.hasMatch(after) &&
          !_amountUnitRe.hasMatch(after) &&
          _matchNutrientId(after) == lineNutrient) {
        nameOnly[i] = (lineNutrient, line);
        contextBuffer.clear();
        pendingNutrientId = null;
        if (i + 1 < lines.length && RegExp(r'^\W*\d').hasMatch(lines[i + 1])) {
          pendingNutrientId = lineNutrient;
          pendingIndex = i;
          contextBuffer.add(line);
        }
        continue;
      }
      // Lượng IU đứng cùng đoạn với chất không tính bằng IU ("Vitamin E) 3 IU ,Iodine (as …"): của hàng khác.
      if (unit == LabelUnit.iu && lineNutrient != null && !_iuNutrients.contains(lineNutrient)) {
        nameOnly[i] = (lineNutrient, line);
        pendingNutrientId = null;
        contextBuffer.clear();
        continue;
      }
      final labelPercents = [..._percentsAfter(line, m.end), ..._percentsBefore(line, m.start)];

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
      final rawIndex = indexed[i].$2;
      // Phần ngoặc dài tràn xuống vài hàng: "Iodine 3,000 mcg (as potassium iodide 1,400 mcg, sodium iodide" rồi
      // "1,400 mcg, molecular iodine [from kelp] 200 mcg)". Hàng nằm trong ngoặc mở từ hàng trên (hay đóng ngoặc
      // chưa mở) mà nêu cùng chất là phần tách của lượng trên, không phải thêm một dòng.
      final insideParen =
          (line.startsWith('(') && (lastAddedRaw == rawIndex || lastAddedRaw + 1 == rawIndex)) ||
          (lastAddedRaw >= 0 &&
              rawIndex > lastAddedRaw &&
              rawIndex - lastAddedRaw <= 3 &&
              (_openParensBetween(rawLines, lastAddedRaw, rawIndex) > 0 || _closesUnopened(line)));
      // Folate ghi theo µg DFE sau dòng folate ghi theo khối lượng: lượng DFE là lượng khai trên nhãn, không phải phần tách.
      final folateDfeTotal =
          lineNutrient == 'folate' &&
          unit == LabelUnit.ugDfe &&
          ingredients.isNotEmpty &&
          ingredients.last.nutrientId == 'folate' &&
          ingredients.last.unit != LabelUnit.ugDfe;
      if (insideParen &&
          !separateVitA &&
          !folateDfeTotal &&
          lineNutrient != null &&
          ingredients.isNotEmpty &&
          (ingredients.last.nutrientId == lineNutrient || restatesFolate)) {
        var prev = ingredients.last;
        // "Calcium 500 mg" rồi hàng "(as calcium carbonate 1250 mg)": dạng trên nhãn của dòng trước.
        if (prev.labelForm == null) {
          final lf = _labelFormOf(line.substring(0, m.start));
          if (lf != null) {
            ingredients[ingredients.length - 1] = prev = prev.copyWith(
              labelForm: lf,
              rawRows: [rawIndex, ...prev.rawRows],
            );
          }
        }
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
      var rawRows = [rawIndex];
      // Dòng trước nêu cùng chất mà chưa có lượng (OCR ngắt giữa thành phần): chữ đó mô tả dạng của lượng này.
      final sameNutrientContext = lineNutrient != null && pendingNutrientId == lineNutrient && nearPending(i, 3)
          ? contextBuffer.join(' ').toLowerCase()
          : '';
      // Chỉ mượn tên ở trên khi dòng này không có tên riêng ("(as …) 25 mcg", "as … 900 mcg", "25 mcg"); "5-HTP 150 mg"
      // ngay sau "Zinc (as …" chưa có lượng là thành phần khác, mượn thì kẽm nhận 150 mg.
      // "Manganese (as" rồi "Manganese sulfate monohydrate) 1 mg": phần nguồn mở ngoặc ở hàng trên, đóng ngay trước lượng.
      // Chữ của phần nguồn OCR đọc hỏng thì không phải tên riêng của hàng.
      final head0 = line.substring(0, m.start);
      final openAbove = contextBuffer.join(' ');
      final closesSource =
          pendingIndex == i - 1 &&
          _closesUnopened(head0) &&
          !openAbove.contains(')') &&
          _matchNutrientId(openAbove.split('(').first.toLowerCase()) == pendingNutrientId;
      if (closesSource && matchedNid == pendingNutrientId) {
        final joined = _joinedSource(contextBuffer.join(' '), line, matchedNid!);
        if (joined != null) {
          combinedLine = joined;
          rawRows = {for (var k = pendingIndex; k <= i; k++) indexed[k].$2}.toList();
          nameOnly.remove(pendingIndex);
        }
      }
      // "terahydrate) 5 micrograms": tên chỉ là phần cuối của ngoặc mở ở hàng trên.
      final sourceUnsure = matchedNid == null && _closesUnopened(head0) && _hasOwnName(line, m.start);
      if (matchedNid == null && nearPending(i, 3) && (closesSource || !_hasOwnName(line, m.start))) {
        matchedNid = pendingNutrientId;
        combinedLine = '${contextBuffer.join(' ')} $line';
        rawRows = {for (var k = pendingIndex; k <= i; k++) indexed[k].$2}.toList();
        nameOnly.remove(pendingIndex);
      } else if (matchedNid != null &&
          pendingNutrientId == matchedNid &&
          nearPending(i, 3) &&
          !_hasOwnName(line, m.start) &&
          _namesSalt(matchedNid, contextBuffer.join(' '))) {
        // "Kẽm gluconat" rồi "(tương đương 10 mg kẽm) 70 mg": tên hợp chất ở hàng trên.
        combinedLine = '${contextBuffer.join(' ')} $line';
        rawRows = {for (var k = pendingIndex; k <= i; k++) indexed[k].$2}.toList();
      }
      pendingNutrientId = null;
      contextBuffer.clear();

      final lower = combinedLine.toLowerCase();
      final freeName = matchedNid == null ? _extractName(line, m.start) : null;
      if (matchedNid == null && (freeName == null || freeName.length < 2)) {
        // Phần ngoặc nêu lại lượng của dòng vừa đọc ("(400 mcg Folic Acid)" dưới dòng folate): không phải hàng riêng.
        if (line.startsWith('(') && lastAddedRaw >= 0 && rawIndex - lastAddedRaw <= 1) continue;
        // Không đọc ra tên: hàng vào mục "Chưa nhận ra". OCR hay tách tên và số thành hai hàng: hàng ngay trên chỉ có
        // chữ (không có lượng, không phải tiêu đề) thì là tên.
        final prev = i > 0 ? lines[i - 1] : '';
        final prevName =
            i > 0 &&
                _amountOf(prev) == null &&
                !_ignoredHeaderWords.any(prev.toLowerCase().contains) &&
                RegExp('[a-zA-ZÀ-ỹ]{2}').hasMatch(prev)
            ? prev.trim()
            : '';
        unrecognized.add(
          UnrecognizedRow(
            text: prevName.isEmpty ? line.trim() : '$prevName ${line.trim()}',
            name: prevName,
            amount: amount,
            unit: unit,
            rawIndex: rawIndex,
            nameRawIndex: prevName.isEmpty || indexed[i - 1].$2 == rawIndex ? null : indexed[i - 1].$2,
          ),
        );
        continue;
      }

      var form = NutrientForm.unknown;
      var compoundKind = CompoundKind.elemental;
      String? betaName;
      final head = combinedLine.substring(0, combinedLine.length - line.length + m.start);

      // "Calcium pantothenate 2.18 mg, equiv. to pantothenic acid 2 mg": lượng của vitamin là số sau, số trước là khối
      // lượng của muối. Khoáng có cách đọc riêng ([statedElement]).
      final salt = ingredients.lastOrNull;
      final saltMass = salt?.amount == null ? null : _ugOf(salt!.amount!, salt.unit);
      final ownMass = _massUg(m);
      final equalsLead =
          _startsWithEquals.hasMatch(foldVietnameseChars(head)) ||
          // "… 258.7 micrograms equiv." rồi "to Vitamin A 225 micrograms RE".
          (salt != null && _equalsToRe.hasMatch(head) && _endsWithEquals.hasMatch(foldVietnameseChars(salt.rawLine)));
      String? saltForm;
      if (equalsLead &&
          salt != null &&
          matchedNid != null &&
          salt.nutrientId == matchedNid &&
          !_elements.containsKey(matchedNid) &&
          rawIndex - lastAddedRaw <= 1 &&
          saltMass != null &&
          ownMass != null &&
          ownMass <= saltMass) {
        saltForm = salt.labelForm;
        ingredients.removeLast();
        order.removeLast();
      }

      // Khoáng ghi bằng tên hợp chất (kiểm toán 24/12/2026, D04): nhãn ghi kèm lượng của chính chất thì lấy số đó. Số ghi
      // kèm lớn hơn cả hợp chất là đọc sai một trong hai: giữ số của dòng, dòng cần kiểm.
      final ownHead = _ownHead(head);
      final namesSalt =
          matchedNid != null &&
          _namesSalt(matchedNid, ownHead) &&
          !(_closesUnopened(_foldBrackets(ownHead)) && _sourceOpenedAbove(rawLines, rawRows.first));
      final stated = matchedNid == null || !_elements.containsKey(matchedNid)
          ? null
          : statedElement(i, combinedLine, matchedNid, namesSalt: namesSalt);
      final wholeMass = _massUg(m);
      final conflict = stated != null && wholeMass != null && _massUg(stated.match)! > wholeMass * (1 + 1e-9);
      final element = conflict ? null : stated;
      final quantity = element?.match ?? m;
      final quantityUnit = _ocrUnit(quantity.group(2)!);

      if (_hasCompoundKinds(matchedNid)) {
        // Lượng đã là của chất: xếp như "Chất (as hợp chất)", giữ dạng cho quy tắc lịch.
        (form, compoundKind) = classifyMineral(
          matchedNid,
          element != null ? 'as $head' : (conflict ? head : combinedLine),
        );
      } else if (matchedNid == 'vitE') {
        form = _vitEForm(lower, unclear: rawRows.any(unclearAlpha.contains));
      } else if (matchedNid == 'vitA') {
        form = _vitAFormOf(rawLines[rawIndex], lower, amount, unit, sameNutrientContext);
        if (form == NutrientForm.betaCarotene) {
          final after = StringBuffer(line.substring(m.end));
          for (var k = i + 1; k < lines.length && indexed[k].$2 <= rawIndex + 3; k++) {
            after.write('${indexed[k].$2 == indexed[k - 1].$2 ? ' ' : '\n'}${lines[k]}');
          }
          // "Vitamin A" ở hàng trên thì "Beta Carotene 900 mcg" là dạng của nó, không phải tên riêng.
          final own = _withoutLeadIn(head);
          final name = sameNutrientContext.isEmpty ? _betaCaroteneName(own) : null;
          if (!(name == null
              ? _onlyBetaCarotene('$sameNutrientContext $head', '$after')
              : _onlyBetaCarotene(_withoutRestatements(own), _withoutRestatements('$after')))) {
            form = NutrientForm.unknown;
          } else if (name != null) {
            betaName = name;
            final mass =
                unit == LabelUnit.g ||
                unit == LabelUnit.mg ||
                (unit == LabelUnit.ug &&
                    !_microgramsAsVitaminA(head, line.substring(m.end), hasPercent: labelPercents.isNotEmpty));
            if (mass) form = NutrientForm.betaCaroteneMass;
          }
        }
      } else if (matchedNid == 'folicAcid') {
        form = NutrientForm.folicAcid;
      } else if (matchedNid == 'folate') {
        form = _folateForm(lower, unit);
      }

      // Tên hợp chất đứng trước chữ "tương đương": "Kẽm gluconat tương đương 10 mg kẽm".
      final gives = element == null ? null : _givesRe.firstMatch(foldVietnameseChars(head));
      final nameHead = _withoutLeadIn(gives == null ? head : head.substring(0, gives.start));
      // Phần tên: chữ mượn từ hàng trên (nếu có) và chữ trước lượng.
      final labelForm =
          betaName ??
          saltForm ??
          (equalsLead ? null : _labelFormOf(nameHead.replaceFirst(_saltEqualsRe, ''))) ??
          _labelFormAfter(line.substring(m.end)) ??
          (namesSalt || (matchedNid != null && isFormName(ownHead, matchedNid)) ? _compoundNameOf(nameHead) : null);
      // "Mixed Tocopherols 60 mg": chữ đó đã là tên dòng, không lặp lại ở chỗ dạng.
      final formIsName =
          freeName != null &&
          labelForm == _cleanForm(freeName) &&
          _wordRe.allMatches(freeName.toLowerCase()).any((w) => _tocopherolWord(w[0]!));
      ingredients.add(
        ParsedIngredientLine(
          rawLine: element?.text ?? combinedLine,
          nutrientId: matchedNid,
          freeName: freeName,
          form: form,
          amount: _parseNumber(quantity.group(1)!),
          unit: quantityUnit,
          compoundKind: compoundKind,
          // Số mơ hồ: dấu chấm/phẩy có thể là hàng nghìn. Số thiếu số 0 đầu (".025 mg") không cần kiểm (rà soát A1).
          ambiguousAmount: _isAmbiguousNumber(quantity.group(1)!),
          lostDecimal: _lostDecimalRe.hasMatch(quantity.group(1)!.trim()),
          rowUncertain:
              rowUncertain ||
              sourceUnsure ||
              (conflict && namesSalt) ||
              _isGuessedUnit(quantity.group(2)!) ||
              _mixedRow(line, m, matchedNid) ||
              _offScale(quantityUnit, matchedNid) ||
              (matchedNid != null && _nameAfterOtherWords(head, matchedNid)),
          compoundNameOnly:
              namesSalt &&
              element == null &&
              compoundKind == CompoundKind.elemental &&
              (conflict || !_saysElemental(combinedLine)),
          folicAcidUg: matchedNid == 'folate' && unit == LabelUnit.ugDfe
              ? _folicAcidInParens(rawLines[rawIndex], rawIndex + 1 < rawLines.length ? rawLines[rawIndex + 1] : null)
              : null,
          labelPercents: labelPercents.isEmpty && element != null ? _percentsAfter(element.rest, 0) : labelPercents,
          altAmounts: _altReadings(quantity.group(1)!),
          labelForm: formIsName ? null : labelForm,
          rawRows: {...rawRows, ...?element?.rows}.toList(),
        ),
      );
      lastAddedRaw = rawIndex;
      order.add(i);
      // Nhãn hai cột: sau lượng (và số %) là tên chất ở cột bên cạnh mà OCR không đọc được lượng ("Vitamin A 1125 mcg
      // 125% Selenium (as sodium selenate)"). Ra một dòng chưa có lượng (nếu chất không có dòng khác kèm lượng) để
      // người dùng nhập theo nhãn, thay vì bỏ mất.
      final tail = line.substring(_percentAfterRe.matchAsPrefix(line, m.end)?.end ?? m.end).trim();
      final tailNid = _bareNutrientRow(tail, nameOnlyRow: true);
      if (tailNid != null &&
          tailNid != matchedNid &&
          !_zeroPercentRe.hasMatch(tail) &&
          (percentOnlyAllowed || !_percentOnlyRe.hasMatch(tail) || _massRequired.contains(tailNid)) &&
          !nameOnly.containsKey(i)) {
        nameOnly[i] = (tailNid, tail);
      }
    }

    // Chất đã có dòng kèm lượng (lượng ở hàng khác) thì không thêm dòng chưa có lượng.
    String same(String? id) => id == 'folicAcid' ? 'folate' : id ?? '';
    final withAmount = {for (final l in ingredients) same(l.nutrientId)};
    for (final MapEntry(key: i, value: (nid, text)) in nameOnly.entries) {
      if (withAmount.contains(same(nid))) continue;
      withAmount.add(same(nid));
      final at = order.indexWhere((o) => o > i);
      final pos = at < 0 ? ingredients.length : at;
      ingredients.insert(
        pos,
        ParsedIngredientLine(rawLine: text, nutrientId: nid, labelForm: _labelFormOf(text), rawRows: [indexed[i].$2]),
      );
      order.insert(pos, i);
    }

    for (var k = 0; k < ingredients.length; k++) {
      ingredients[k] = _withFormBelow(ingredients[k], rawLines, unclearAlpha);
    }

    // Hàng của lần đọc thứ hai mang theo chất lần đầu đã đọc đúng ("Iron (as Ferus fumarate) 1.9 mg", "Iron (as Fers
    // fumarate) 1.9 mg"): cùng ảnh, cùng lượng là cùng hàng. Hai dạng khác nhau đã nhận ra, hay hai ảnh khác nhau (có thể
    // là hai bảng) thì giữ cả hai.
    bool rereadOf(ParsedIngredientLine o, ParsedIngredientLine l) {
      final from = l.rawRows.isEmpty ? null : rereadRows[l.rawRows.last];
      return from != null &&
          l.nutrientId != null &&
          l.amount != null &&
          l.rawRows.every(rereadRows.containsKey) &&
          o.rawRows.every((r) => r >= from && r < l.rawRows.last && !rereadRows.containsKey(r)) &&
          (o.form == l.form || o.form == NutrientForm.unknown || l.form == NutrientForm.unknown);
    }

    // Cùng một hàng đọc hai lần (nhãn in hai lần, hay bước dựng bảng lấy lại): giữ một dòng, không thì màn Xác nhận
    // coi là hai dòng trùng chất. Chỉ bỏ khi chữ của hàng, chất, dạng, lượng, đơn vị đều trùng. Một lần đọc được hàng
    // dạng bên dưới, lần kia không: giữ dòng có dạng.
    final kept = <ParsedIngredientLine>[];
    for (final l in ingredients) {
      final k = kept.indexWhere(
        (o) =>
            (o.nutrientId, o.amount, o.unit) == (l.nutrientId, l.amount, l.unit) &&
            (o.rawLine == l.rawLine
                ? o.form == l.form || o.labelForm == null || l.labelForm == null
                : _sameRowReread(o, l) || rereadOf(o, l)),
      );
      if (k < 0) {
        kept.add(l);
      } else if (kept[k].form == NutrientForm.unknown && l.form != NutrientForm.unknown) {
        kept[k] = l;
      }
    }

    // "Vtamin 25 mcg (1000 IU)": OCR mất chữ cái của vitamin, không biết là vitamin nào. Trùng lượng với một vitamin đã
    // đọc ra (lần đọc kia đủ chữ) thì là cùng hàng; không thì vào mục "Chưa nhận ra", không thành chất khác.
    for (final l in [...kept]) {
      final name = l.freeName?.trim().toLowerCase();
      if (l.nutrientId != null || name == null || !_fuzzyEquals(name, 'vitamin', 2)) continue;
      kept.remove(l);
      if (kept.any((o) => o.nutrientId != null && o.amount == l.amount && o.unit == l.unit)) continue;
      unrecognized.add(
        UnrecognizedRow(
          text: l.rawLine.trim(),
          name: l.freeName!,
          amount: l.amount!,
          unit: l.unit,
          rawIndex: l.rawRows.last,
        ),
      );
    }

    // Hàng mang tên một dạng ("Nicotinic Acid 15 mg") bên cạnh hàng của chính chất đó ("Niacin 100 mg") mà không có số %
    // riêng là phần của lượng kia: chất khác, không cộng thêm.
    final formRows = [
      for (final l in kept) l.nutrientId != null && l.amount != null && isFormName(_nameOf(l.rawLine), l.nutrientId!),
    ];
    for (final (k, l) in [...kept].indexed) {
      if (!formRows[k] || l.labelPercents.isNotEmpty) continue;
      final ownRow = kept.indexed.any(
        (o) => !formRows[o.$1] && o.$2.amount != null && same(o.$2.nutrientId) == same(l.nutrientId),
      );
      if (ownRow) kept[k] = l.asOther(_nameOf(l.rawLine));
    }

    // Beta-caroten ghi µg là phần của tổng vitamin A ở dòng khác.
    final vitaminA = [
      for (final l in kept)
        if (l.nutrientId == 'vitA') l,
    ];
    for (var k = 0; k < kept.length; k++) {
      final l = kept[k];
      if (l.form != NutrientForm.betaCaroteneMass || l.unit != LabelUnit.ug) continue;
      final others = [
        for (final o in vitaminA)
          if (!identical(o, l)) (form: o.form, amount: o.amount, unit: o.unit),
      ];
      if (betaCaroteneWithinTotal(l.amount!, others)) kept[k] = l.copyWith(form: NutrientForm.betaCarotene);
    }

    return ParsedLabelPackage(
      ingredients: _firstFiberOnly(kept),
      unrecognized: unrecognized,
      suggestedProductName: suggestedName,
      suggestedBoxRemaining: suggestedBoxCount,
      suggestedUnitsPerServing: suggestedUnitsPerServing,
      suggestedCountUnit: suggestedUnit,
      rawLines: [for (final (seg, _) in indexed) seg],
    );
  }

  static List<ParsedIngredientLine> parseLines(List<String> rawLines) => parsePackage(rawLines).ingredients;

  /// Hai dòng cùng chất, cùng lượng mà chữ chỉ khác một, hai chữ cái ("Vtamin E) 3 IU", "Ntamin E) 3 IU"): một hàng đọc
  /// hai lần. Chữ số khác nhau ("Vitamin D2", "Vitamin D3") hay dạng khác nhau thì là hai hàng thật.
  static bool _sameRowReread(ParsedIngredientLine a, ParsedIngredientLine b) {
    if (a.nutrientId == null || a.amount == null || a.form != b.form || a.labelForm != b.labelForm) return false;
    String digits(String s) => s.replaceAll(RegExp(r'\D'), '');
    return digits(a.rawLine) == digits(b.rawLine) && _fuzzyEquals(a.rawLine, b.rawLine, 2);
  }

  static bool _sameAmount(double a, double b) => (a - b).abs() <= 1e-9 * math.max(1, a.abs());

  /// Số ngoặc còn mở sau các hàng nhãn [from]..[to) (không tính ngoặc đóng thừa).
  static int _openParensBetween(List<String> rawLines, int from, int to) {
    var depth = 0;
    for (var k = from; k < to; k++) {
      for (final ch in rawLines[k].split('')) {
        if (ch == '(') depth++;
        if (ch == ')' && depth > 0) depth--;
      }
    }
    return depth;
  }

  /// Hàng có ngoặc đóng mà trước đó trong hàng chưa mở: phần cuối của ngoặc mở từ hàng trên.
  static bool _closesUnopened(String line) => _unopenedCloseAt(line) >= 0;

  /// Vị trí ngoặc đóng đầu tiên mà trước đó trong hàng chưa mở; -1 khi không có.
  static int _unopenedCloseAt(String line) {
    var depth = 0;
    for (var i = 0; i < line.length; i++) {
      if (line[i] == '(') depth++;
      if (line[i] == ')' && --depth < 0) return i;
    }
    return -1;
  }

  static int _depthAt(String s, int index) {
    final before = s.substring(0, index);
    return '('.allMatches(before).length - ')'.allMatches(before).length;
  }

  /// Lượng của dòng: lượng đầu tiên ngoài ngoặc; không có thì lượng đầu tiên (dòng nằm trong ngoặc).
  static RegExpMatch? _amountOf(String line) {
    final all = _amountUnitRe.allMatches(line).toList();
    if (all.isEmpty) return null;
    return all.where((m) => _depthAt(line, m.start) <= 0).firstOrNull ?? all.first;
  }

  static final _standaloneNumberRe = RegExp(r'(?<![\w.,\-/])\d+(?:[.,]\d+)?(?![\w.,%\-/])');

  /// Trước lượng, cùng tầng ngoặc với lượng, có một số đứng riêng (không dính chữ như "B12", "5-HTP", "D3"). Cùng tầng
  /// để bắt cả khi OCR mất dấu ")": "Vitamin D3 (as Cholecalciferol 2930 44 mg".
  static bool _strayNumberBefore(String line, int amountStart) {
    final head = line.substring(0, amountStart);
    final depth = _depthAt(line, amountStart);
    return _standaloneNumberRe.allMatches(head).any((n) => _depthAt(head, n.start) == depth);
  }

  /// Chữ cái dính ngay trước lượng ("Thiamine Nitrate A4 mg", "t5 mg"): OCR đọc hỏng một chữ số hay dấu thập phân của
  /// lượng.
  static bool _letterGluedBefore(String line, int amountStart) =>
      amountStart > 0 && _letterRe.hasMatch(line[amountStart - 1]);

  /// Số % ngay sau lượng có chữ cái xen giữa chữ số ("2mg 1s3%"): OCR đọc kém hàng này, lượng cũng có thể sai.
  static final _garbledPercentAfterRe = RegExp(r'^[\s.…*]*\d*[a-zA-Z]+\d+\s*%|^[\s.…*]*\d+[a-zA-Z]+\d*\s*%');

  static final _percentRe = RegExp(r'(?<![\d.,])\d{1,4}(?:[.,]\d+)?\s*%');

  /// Trước lượng, ngoài ngoặc, có số %: bảng in % sau lượng, nên % đứng trước là của hàng hay cột khác, lượng có thể
  /// cũng lệch hàng (bảng in nghiêng: "Pantothenic Acid 20% 260mg", 260 mg là của hàng dưới). "(14% as
  /// beta-carotene)" trong ngoặc không tính.
  static bool _percentBefore(String line, int amountStart) => _percentsBefore(line, amountStart).isNotEmpty;

  /// Số % ngoài ngoặc nằm ngay trước lượng, giữa tên và lượng (không có chữ xen giữa): "Iron 7% 1.2 mg" thì 7. "80%
  /// Magnesium 120 mg" thì không (80% của cột bên cạnh, đứng trước tên).
  static List<double> _percentsBefore(String line, int amountStart) {
    final head = line.substring(0, amountStart);
    return [
      for (final n in _percentRe.allMatches(head))
        if (_depthAt(head, n.start) == 0 &&
            !RegExp('[A-Za-zÀ-ỹ]').hasMatch(head.substring(n.end)) &&
            RegExp('[A-Za-zÀ-ỹ]').hasMatch(head.substring(0, n.start)))
          ?_parseNumber(n[0]!.replaceAll('%', '').trim()),
    ];
  }

  /// Chữ ngoài ngoặc (bỏ phần trong ngoặc, kể cả ngoặc mở mà OCR mất dấu đóng).
  static String _outsideParens(String s) {
    final out = StringBuffer();
    var depth = 0;
    for (final ch in s.split('')) {
      if (ch == '(') depth++;
      if (depth == 0) out.write(ch);
      if (ch == ')' && depth > 0) depth--;
    }
    return out.toString();
  }

  /// Chữ trong từng cặp ngoặc ngoài cùng, gồm cả ngoặc lồng bên trong: "(as Betatene(R) carotenoids, acetate)" là một
  /// phần. Ngoặc mở mà OCR mất dấu đóng thì lấy tới hết.
  static List<String> _outerGroups(String s) {
    final groups = <StringBuffer>[];
    var depth = 0;
    for (final ch in s.split('')) {
      if (ch == ')' && depth > 0) depth--;
      if (ch == '(' && depth++ == 0) {
        groups.add(StringBuffer());
      } else if (depth > 0) {
        groups.last.write(ch == '(' || ch == ')' ? ' ' : ch);
      }
    }
    return [for (final g in groups) '$g'];
  }

  static final _sourceHeaderRe = RegExp(
    r'((?:[a-zA-Z][\w\-]*\s+){0,2}[a-zA-Z][\w\-]*)\s*\(\s*(?:as|from|os)\b',
    caseSensitive: false,
  );

  /// Hàng nhãn có dấu hai hàng bị ghép (hai cột, chữ nhỏ sát nhau): lượng có thể của chất khác (đặc tả
  /// label-reading-accuracy, mục 1, 2). Dòng thành "cần kiểm", không đổi số.
  /// - Hai chất khác nhau cùng có phần nguồn "(as …)": "Vitamin B6 (as … and Potassium (as Potassium Chloride) 4 mg".
  /// - Ngoài ngoặc, sau lượng có tên chất khác: "Thiamin (as …) 80 mg 2500% Zinc (as zinc citrate".
  /// - Lượng nằm trong ngoặc chưa đóng mà sau còn lượng khác: "Magnesium (from 2000 mg Magtein® 144 mg 34%".
  static bool _mixedRow(String line, RegExpMatch m, String? nid) {
    if (nid == null) return false;
    String same(String? id) => id == 'folicAcid' ? 'folate' : id ?? '';
    final headers = {
      for (final h in _sourceHeaderRe.allMatches(_matchable(line.toLowerCase())))
        if (_matchNutrientId(h[1]!) case final id?) same(id),
    };
    if (headers.length > 1) return true;
    final tail = _outsideParens(line.substring(m.end)).toLowerCase();
    final other = tail.trim().isEmpty ? null : _matchNutrientId(tail);
    if (other != null && same(other) != same(nid)) return true;
    return _depthAt(line, m.start) > 0 && _amountUnitRe.hasMatch(line.substring(m.end));
  }

  /// Câu cảnh báo quá liều in cạnh bảng: "When taken in excess of 3000 micrograms retinol equivalents, vitamin A can
  /// cause birth defects". Lượng đó không phải thành phần.
  static final _doseLimitRe = RegExp(
    r'(?:\bexcess\s+(?:\S{1,2}\s+)?of|\bmore\s+than|\bexceed(?:s|ing)?|\bgreater\s+than|vượt\s+quá|nhiều\s+hơn|không\s+quá)(?:\s+\d{1,2})?\s*$',
    caseSensitive: false,
  );

  /// Chất nhãn được ghi bằng IU: vitamin A, D, E (FDA, hướng dẫn đổi đơn vị 2019).
  static const _iuNutrients = {'vitA', 'vitD', 'vitE'};

  /// Phần trước lượng có tên riêng: chữ (từ 3 chữ cái) ngoài ngoặc, không phải "as"/"from" mở đầu phần dạng.
  static bool _hasOwnName(String line, int amountStart) {
    final head = line.substring(0, amountStart).trim();
    if (head.isEmpty || head.startsWith('(')) return false;
    if (RegExp(r'^(as|from)\b', caseSensitive: false).hasMatch(head)) return false;
    return RegExp('[a-zA-ZÀ-ỹ]{3,}').hasMatch(_outsideParens(head));
  }

  /// Hàng chỉ có tên và số %, có thể vài cặp trên một hàng ("Vitamin A 30% Vitamin C 50%", "Vitamin B-6 50% Folic
  /// Acid 45%", "Vitamin A 4% • Calcium 35%"); số 0 có thể đọc thành chữ O. Số đứng riêng trước % ("Potassium 80 2%") là
  /// lượng mất đơn vị, không phải hàng chỉ có %.
  static final _percentOnlyRe = RegExp(
    r'^(?:\s*(?:[^\s%(]*[a-zA-Z•\-][^\s%(]*\s+)*(?:\d+(?:[.,]\d+)?|[oO])\s*%[\s*†‡•.]*)+$',
  );

  /// Số % đứng ngay sau lượng (cách bằng khoảng trắng, dấu phẩy hay dấu sao chú thích); "<1%" không tính.
  static final _percentAfterRe = RegExp(
    r'[\s,;:*†‡.…]*(?:\([^()]{0,40}\)[\s,;:*†‡.…]*)?(\d{1,3}(?:,\d{3})+|\d+(?:[.,]\d+)?)\s*%',
  );

  /// Số nguyên đứng riêng ngay sau lượng, không có dấu %: OCR mất dấu % ("Iron 14 mg 70") hay đọc nó thành chữ số.
  static final _bareNumberAfterRe = RegExp(r'[\s,;:*†‡.…]*(\d{2,5})(?![\d.,%a-zA-ZÀ-ỹ])');

  /// Số % sau lượng (xem [ParsedIngredientLine.labelPercents]). Số đứng riêng từ hai chữ số: chính số đó, hoặc bỏ chữ
  /// số cuối (dấu % đọc thành chữ số); chữ số cuối là 9 thì cách sau đứng trước. Một chữ số thì có thể là chú thích.
  static List<double> _percentsAfter(String line, int amountEnd) {
    final pm = _percentAfterRe.matchAsPrefix(line, amountEnd);
    if (pm != null) {
      final raw = pm.group(1)!;
      final v = _parseNumber(raw);
      if (v == null || v <= 0) return const [];
      // "45%" đọc thành "459%": chữ số 9 cuối có thể là dấu % đọc nhầm.
      final cut = RegExp(r'^\d{2,}9$').hasMatch(raw) ? double.parse(raw.substring(0, raw.length - 1)) : null;
      return [v, if (cut != null && cut > 0) cut];
    }
    final bm = _bareNumberAfterRe.matchAsPrefix(line, amountEnd);
    if (bm == null) return const [];
    final digits = bm.group(1)!;
    final whole = double.parse(digits);
    final cut = double.parse(digits.substring(0, digits.length - 1));
    // "13%" đọc thành "1370": dấu % đọc thành "70".
    final cut2 = digits.length >= 3 && digits.endsWith('70')
        ? double.parse(digits.substring(0, digits.length - 2))
        : null;
    return [if (digits.endsWith('9')) cut, ?cut2, whole, if (!digits.endsWith('9')) cut].where((v) => v > 0).toList();
  }

  static const _guessedUnits = {'mc', 'mcn', 'ncg', 'ng', 'n9', 'my'};

  /// Đơn vị [raw] đoán từ chữ OCR đọc hỏng: lượng cũng có thể sai, dòng cần kiểm.
  static bool _isGuessedUnit(String raw) {
    final u = raw.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    return _guessedUnits.contains(u) || (_brokenMicrogramRe.hasMatch(u) && !u.startsWith('microgram'));
  }

  /// Chất in bằng µg hay vài mg: lượng tính bằng gam là OCR đọc hỏng. Chất in bằng mg trở lên (vitamin E, C, khoáng
  /// đa lượng, choline): lượng tính bằng µg là OCR đọc hỏng. Chỉ để đánh dấu hàng cần kiểm, không đổi số.
  static const _microScale = {
    'vitA',
    'vitD',
    'vitK',
    'folate',
    'folicAcid',
    'vitB12',
    'biotin',
    'iodine',
    'selenium',
    'chromium',
    'molybdenum',
    'copper',
    'manganese',
    'fluoride',
    'boron',
    'nickel',
    'vanadium',
  };
  static const _milliScale = {
    'vitE',
    'vitC',
    'calcium',
    'magnesium',
    'potassium',
    'phosphorus',
    'sodium',
    'chloride',
    'choline',
  };

  /// Đơn vị lệch hẳn cỡ thường in của chất ("Iodine 301g", "Vitamin E 16 mcg"): OCR đọc hỏng số hay đơn vị.
  static bool _offScale(LabelUnit? unit, String? nutrientId) =>
      (unit == LabelUnit.g && _microScale.contains(nutrientId)) ||
      (unit == LabelUnit.ug && _milliScale.contains(nutrientId));

  static final _formLeadRe = RegExp(r'^(?:as|from|provided\s+as|providing)\b[\s:]*', caseSensitive: false);

  /// Chữ trong ngoặc chỉ là tên khác của vitamin ("Vitamin B-1", "B6", "D3", "Vitamin PP"), không phải dạng.
  static final _vitaminAliasRe = RegExp(
    r'^(?:(?:vitamin|vit\.?)?\s*(?:[a-k](?:[\s\-]?\d{1,2})?|pp)|cobalamin)$',
    caseSensitive: false,
  );

  /// Tên khác của vitamin mà OCR đọc hỏng: "(VitamiğB6)", "(Vtanin D3)", "(Vtamin".
  static bool _isMisreadAlias(String t) {
    final m = RegExp(r'^(\S+?)\s*(?:[a-k](?:\s?-?\d{1,2})?)?$', caseSensitive: false).firstMatch(t);
    return m != null && _fuzzyEquals(m[1]!.toLowerCase(), 'vitamin', 2);
  }

  /// Dạng trên nhãn từ phần tên của hàng (trước lượng), xem [ParsedIngredientLine.labelForm]. Ngoặc có "as"/"from"
  /// đứng trước các ngoặc khác; ngoặc chỉ có tên khác của vitamin, số kèm đơn vị hay % không phải dạng.
  static String? _labelFormOf(String head) {
    final h = head.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (h.isEmpty) return null;
    final groups = [for (final g in _parenGroupRe.allMatches(h)) g.group(1)!.trim()];
    final usable = groups.where(_usableForm).toList();
    var pick = usable.where(_formLeadRe.hasMatch).firstOrNull ?? usable.firstOrNull;
    final outside = h.replaceAll(_parenGroupRe, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (pick == null) {
      final asm = RegExp(r'\bas\s+(.+)$', caseSensitive: false).firstMatch(outside);
      if (asm != null) pick = asm.group(1);
    }
    // Tên hợp chất trần: "Calcium Carbonate", "Magnesium Bisglycinate Chelate".
    if (pick == null && outside.contains(' ') && _formWordRe.hasMatch(outside.toLowerCase())) pick = outside;
    return _cleanForm(pick);
  }

  /// Tên hợp chất của dòng khoáng khi [_labelFormOf] không nhận ra ("Canxi san hô", "Zinc Alpha-Ketoglutarate ("): phần
  /// tên của dòng, bỏ câu của cột bên cạnh đứng trước.
  static String? _compoundNameOf(String head) =>
      _cleanForm(_ownHead(head).replaceFirst(RegExp(r'[\s(\[{.]+$'), '').split(RegExp(r'[.;•]\s+')).last);

  /// Chữ của tên hợp chất, muối, este hay dạng hóa học thường gặp trên nhãn.
  static final _formWordRe = RegExp(
    r'carbonat|citrat|sulfat|sulphat|oxid(?:e|\b)|oxyd|chelat|glycinat|picolinat|gluconat|fumarat|malat|aspartat|'
    'orotat|ascorbat|c?h?lorid|iodid|selenit|selenat|phosphat|acetat|palmitat|succinat|mononitrat|hcl|threonat|'
    'lactat|bitartrat|molybdat|nicotinat|cobalamin|calciferol|tocopher|pyridox|folate|mthf',
  );

  /// Dạng ghi sau lượng: "Vitamin D 25 mcg (as cholecalciferol)", "Magnesium 100 mg as magnesium glycinate". Chỉ nhận
  /// phần có "as"/"from".
  static String? _labelFormAfter(String tail) {
    final asm = RegExp(r'^[\s,]*as\s+([^()%]+)', caseSensitive: false).firstMatch(tail);
    if (asm != null) return _cleanForm(asm.group(1));
    for (final g in _parenGroupRe.allMatches(tail)) {
      // Có tên chất khác trước ngoặc ("125% Selenium (as sodium selenate)": hai cột ghép) thì ngoặc không thuộc dòng này.
      if (RegExp('[a-zA-ZÀ-ỹ]{4,}').hasMatch(tail.substring(0, g.start).replaceAll(_parenGroupRe, ' '))) return null;
      final c = g.group(1)!.trim();
      if (_formLeadRe.hasMatch(c) && _usableForm(c)) return _cleanForm(c);
    }
    return null;
  }

  /// "(43% as beta-carotene)": bỏ phần trăm đứng đầu, giữ dạng.
  static final _leadPercentFormRe = RegExp(r'^\d+(?:[.,]\d+)?\s*%\s*');

  /// "(as 800 IU of retinyl palmitate)", "(K-1 as phylloquinone)": bỏ phần trước tên dạng.
  static final _amountOfFormRe = RegExp(
    r'^(?:(?:as|from)\s+)?\d[\d.,]*\s*[a-zA-Zµμ]{1,4}\.?\s+of\s+',
    caseSensitive: false,
  );
  static final _midAsRe = RegExp(r'^[^()]{1,12}?\s+as\s+', caseSensitive: false);

  static String _formCore(String c) => c
      .trim()
      .replaceFirst(_leadPercentFormRe, '')
      .replaceFirst(_amountOfFormRe, '')
      .replaceFirst(_midAsRe, '')
      .replaceFirst(_formLeadRe, '')
      .trim();

  static bool _usableForm(String c) {
    final t = _formCore(c);
    if (t.length < 3 || t.contains('%') || _vitaminAliasRe.hasMatch(t) || _isMisreadAlias(t)) return false;
    return !_amountUnitRe.hasMatch(t);
  }

  /// Ngoặc, dấu câu, dấu đầu dòng, số thứ tự ("• ", "1. ") ở hai đầu chữ dạng.
  static final _formEdgesRe = RegExp(r'^(?:[\s(\[,;:.*†‡•·▪–—-]|\d{1,2}[.)]\s)+|[\s)\],;:.*†‡-]+$');

  static String? _cleanForm(String? raw) {
    if (raw == null) return null;
    final t = _formCore(raw).replaceAll(_formEdgesRe, '').trim();
    if (t.length < 3 || !RegExp('[a-zA-ZÀ-ỹ]{3}').hasMatch(t)) return null;
    return t.length > labelFormMaxLength ? t.substring(0, labelFormMaxLength) : t;
  }

  /// Xem [ParsedIngredientLine.altAmounts]: số nguyên 2–4 chữ số thì thêm dấu thập phân ở từng chỗ (trừ số tận cùng
  /// bằng 0); ".25" thì bỏ dấu.
  static List<double> _altReadings(String raw) {
    final t = raw.trim();
    if (RegExp(r'^[.,][1-9]\d*$').hasMatch(t)) return [double.parse(t.substring(1))];
    if (!RegExp(r'^\d{2,4}$').hasMatch(t)) return const [];
    // Phần thập phân tận cùng bằng 0 ("110" thành 11,0 hay 1,10; "20" thành 0,20) bỏ: nhãn không in số 0 thừa; số lệch
    // khi đó thường do số % đọc sai chứ không phải lượng.
    return [
      for (var i = 0; i < t.length; i++)
        if (!t.endsWith('0')) double.parse('0${t.substring(0, i)}.${t.substring(i)}'),
    ].where((v) => v > 0).toList();
  }

  static final _vitaminLetterRe = RegExp(r'^[a-k](?:-?\d{1,2})?$');

  /// Hàng bảng mở đầu bằng đúng tên một chất rồi tới ngoặc, số hay dấu %, vd. "Niacin 5%", "Linc (from Zinc Sulfate)",
  /// "Riboflavin (vitamin B2) L50", "Vitamin C las ascorbic acid)": trả chất. Hàng danh sách thành phần ("Calcium
  /// Sulfate"), hàng chỉ có tên ("Sodium") trả null; [nameOnlyRow]: nhận cả hàng chỉ có tên (phần cột bên cạnh sau
  /// lượng, "250% Chromium").
  static String? _bareNutrientRow(String line, {bool nameOnlyRow = false}) {
    final t = _matchable(line.toLowerCase().replaceFirst(_equalsToRe, '')).replaceFirst(RegExp(r'^[^a-z0-9(]+'), '');
    // "(as" OCR hay đọc thành "las", "{as", "[as".
    final cut = RegExp(r'[(%]|(?<![a-z\-\d])\d|(?<=\s)[l|\[{]?as\b').firstMatch(t);
    final end = cut?.start ?? (nameOnlyRow ? t.replaceFirst(RegExp(r'[\s.,:;*†‡]+$'), '').length : 0);
    if (end == 0) return null;
    final words = t.substring(0, end).trim().split(RegExp(r'\s+'));
    if (words.length == 1) return words.single.length >= 4 ? _matchName(words.single) : null;
    if (words.length == 2 && _fuzzyEquals(words[0], 'vitamin', 2) && _vitaminLetterRe.hasMatch(words[1])) {
      return _matchName('vitamin ${words[1]}');
    }
    if (words.length == 2 && words[1] == 'acid') return _matchName(words.join(' '));
    // "Dietary Fiber", OCR có thể mất một chữ ("Dietary Fber").
    if (words.length == 2 && _misreadFiber(words.join(' '))) return 'fiber';
    return null;
  }

  /// "Iron 0%": nhãn ghi chất không có trong sản phẩm.
  static final _zeroPercentRe = RegExp(r'(?<![\d.,])0\s*%');

  static final _leadingPercentRe = RegExp(r'^\s*(?:\d+(?:[.,]\d+)?\s*%\s*)+');

  /// Tên trên nhãn (chữ trước lượng) của hàng [row].
  static String _nameOf(String row) => _extractName(row, _amountOf(row)?.start ?? row.length) ?? row.trim();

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
