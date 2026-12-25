/// Chấm kết quả bộ đọc nhãn so với đáp án NIH DSLD (đặc tả label-reading-accuracy, mục 6).
///
/// Một dòng đáp án (chất app theo dõi) là: đúng (đúng chất, lượng sai số 1%, đúng đơn vị); sai lọt (app ra chất đó
/// nhưng lượng hay đơn vị sai, mà không đánh dấu cần kiểm); sót (app không ra chất đó). Dòng app ra mà đáp án không có
/// chất đó là "thừa".
library;

import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/label_percent_check.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

/// Nhóm chất của DSLD (ingredientGroup) -> id chất trong gói dữ liệu.
const dsldGroupToId = {
  'Vitamin A': 'vitA',
  'Vitamin C': 'vitC',
  'Vitamin D': 'vitD',
  'Vitamin E': 'vitE',
  'Vitamin K': 'vitK',
  'Thiamin': 'thiamin',
  'Riboflavin': 'riboflavin',
  'Niacin': 'niacin',
  'Vitamin B6': 'vitB6',
  'Folate': 'folate',
  'Vitamin B12': 'vitB12',
  'Pantothenic Acid': 'pantothenic',
  'Biotin': 'biotin',
  'Choline': 'choline',
  'Calcium': 'calcium',
  'Chromium': 'chromium',
  'Copper': 'copper',
  'Fluoride': 'fluoride',
  'Iodine': 'iodine',
  'Iron': 'iron',
  'Magnesium': 'magnesium',
  'Manganese': 'manganese',
  'Molybdenum': 'molybdenum',
  'Phosphorus': 'phosphorus',
  'Selenium': 'selenium',
  'Zinc': 'zinc',
  'Potassium': 'potassium',
  'Sodium': 'sodium',
  'Chloride': 'chloride',
  'Boron': 'boron',
  'Nickel': 'nickel',
  'Vanadium': 'vanadium',
  // DSLD còn ghi nhóm theo tên vitamin nhóm B, vd. "Vitamin B5", "Vitamin B2 (Riboflavin)".
  'Vitamin B1': 'thiamin',
  'Vitamin B2': 'riboflavin',
  'Vitamin B3': 'niacin',
  'Vitamin B5': 'pantothenic',
  'Vitamin B7': 'biotin',
  'Vitamin B9': 'folate',
  'Folic Acid': 'folate',
};

/// Đơn vị của DSLD -> đơn vị trên nhãn của app.
const dsldUnitToApp = {
  'mg': LabelUnit.mg,
  'mcg': LabelUnit.ug,
  'Gram(s)': LabelUnit.g,
  'g': LabelUnit.g,
  'grams': LabelUnit.g,
  'IU': LabelUnit.iu,
  'mcg DFE': LabelUnit.ugDfe,
  'mcg RAE': LabelUnit.ugRae,
  'mg NE': LabelUnit.mgNe,
  'mg alpha-tocopherol': LabelUnit.mg,
  'mg ATE': LabelUnit.mg,
};

class TruthRow {
  final String nutrientId;
  final double amount;
  final LabelUnit? unit;
  final String name;
  final List<String> forms;
  const TruthRow(this.nutrientId, this.amount, this.unit, this.name, this.forms);
}

/// Dòng đáp án của các chất app theo dõi, từ `truth.json` (bản rút gọn bản ghi nhãn DSLD).
List<TruthRow> truthRows(Map<String, Object?> truth) {
  final out = <TruthRow>[];
  // Dòng con cùng chất với dòng cha là phần tách của lượng dòng cha ("Magnesium 106 mg (as Magnesium Malate 57 mg;
  // Magnesium Aspartate 29 mg)"): trên nhãn là một dòng.
  void walk(List<Object?> rows, [String? parentId]) {
    for (final r in rows.cast<Map<String, Object?>>()) {
      // Nhóm có thể kèm chú thích: "Vitamin A (unspecified)".
      final group = (r['ingredientGroup'] as String? ?? '').trim().replaceFirst(RegExp(r'\s*\(.*\)$'), '');
      final id = dsldGroupToId[group] ?? _idByName(group, r['name'] as String? ?? '');
      final q = r['quantity'] as num?;
      if (id != null && q != null && q != 0 && id != parentId) {
        out.add(
          TruthRow(
            id,
            q.toDouble(),
            dsldUnitToApp[r['unit']],
            r['name'] as String? ?? '',
            (r['forms'] as List? ?? const []).cast<String>(),
          ),
        );
      }
      walk(r['nested'] as List? ?? const [], id);
    }
  }

  walk(truth['rows'] as List? ?? const []);
  // Bộ đọc chỉ giữ dòng chất xơ đầu tiên (dòng tổng); dòng con ("Soluble Fiber") không tính riêng.
  final firstFiber = out.indexWhere((r) => r.nutrientId == 'fiber');
  out.removeWhere((r) => r.nutrientId == 'fiber' && !identical(r, out[firstFiber]));
  return _withoutRestatements(out);
}

/// Chất xơ, đường bổ sung: DSLD xếp vào nhóm chung ("Fiber (unspecified)", "Sugar"), nhận theo tên dòng.
String? _idByName(String group, String name) {
  final n = name.toLowerCase();
  if (group.startsWith('Fiber') && n.contains('fiber')) return 'fiber';
  if (group.startsWith('Sugar') && n.contains('added sugar')) return 'addedSugar';
  return null;
}

/// Tên dòng nói rõ không phải alpha-tocopherol: "Gamma-Tocopherol", "Mixed Tocopherols", "Tocotrienols".
final _notAlphaRe = RegExp(
  '^(?!.*(?:alpha|vitamin e)).*(?:tocotrienol|(?:mixed|gamma|delta|beta|total).*tocopherol|tocopherols)',
  caseSensitive: false,
);

/// Bỏ dòng đáp án DSLD tách riêng mà trên nhãn chỉ là một dòng, hay không phải chất app tính:
/// - tocotrienol, tocopherol khác alpha, hỗn hợp tocopherol: DSLD xếp vào nhóm vitamin E, app (theo NASEM) chỉ tính
///   alpha-tocopherol;
/// - "Folate 680 mcg DFE (400 mcg folic acid)": DSLD ghi thêm dòng 400 mcg, app giữ trong dòng folate;
/// - "Vitamin D 20 mcg (800 IU)": DSLD ghi cả hai, app ra một dòng.
List<TruthRow> _withoutRestatements(List<TruthRow> rows) {
  final hasDfe = rows.any((r) => r.nutrientId == 'folate' && r.unit == LabelUnit.ugDfe);
  final vitDUg = {
    for (final r in rows)
      if (r.nutrientId == 'vitD' && r.unit == LabelUnit.ug) r.amount,
  };
  return [
    for (final r in rows)
      if (!(r.nutrientId == 'vitE' && r.unit != LabelUnit.iu && _notAlphaRe.hasMatch(r.name)) &&
          !(hasDfe && r.nutrientId == 'folate' && r.unit == LabelUnit.ug) &&
          !(r.nutrientId == 'vitD' && r.unit == LabelUnit.iu && vitDUg.any((ug) => (ug * 40 - r.amount).abs() < 1)))
        r,
  ];
}

/// Chuyển JSON của công cụ đọc ảnh (probe: khối, dòng, góc, từ) sang [OcrPage].
OcrPage pageFromProbe(Map<String, Object?> probe) => OcrPage([
  for (final b in (probe['blocks']! as List).cast<Map<String, Object?>>())
    for (final l in (b['lines']! as List).cast<Map<String, Object?>>())
      OcrTextLine(
        text: l['text']! as String,
        corners: [
          for (final c in (l['corners']! as List).cast<List<Object?>>())
            OcrPoint((c[0]! as num).toDouble(), (c[1]! as num).toDouble()),
        ],
        angle: (l['angle'] as num?)?.toDouble() ?? 0,
        words: [
          for (final e in (l['elements'] as List? ?? const []).cast<Map<String, Object?>>())
            OcrWord(e['text']! as String, _box(e['box']! as Map<String, Object?>)),
        ],
      ),
]);

OcrBox _box(Map<String, Object?> b) => OcrBox(
  (b['l']! as num).toDouble(),
  (b['t']! as num).toDouble(),
  (b['r']! as num).toDouble(),
  (b['b']! as num).toDouble(),
);

class LabelScore {
  int labels = 0;
  int rows = 0;
  int ok = 0;
  int wrong = 0;
  int flagged = 0;
  int missing = 0;
  int extra = 0;
  int labelsAllOk = 0;

  /// Dòng đúng mà màn Xác nhận vẫn đánh dấu cần kiểm (làm phiền người dùng vô ích).
  int okFlagged = 0;

  /// Dòng sai lọt: (đáp án, chỉ số dòng app ra trong danh sách đưa vào [scoreLabel]), để in ra xem.
  final List<(TruthRow, int)> wrongLines = [];

  /// Dòng đáp án bị sót (app không ra dòng nào của chất đó), để in ra xem.
  final List<TruthRow> missingLines = [];

  void add(LabelScore o) {
    labels += o.labels;
    rows += o.rows;
    ok += o.ok;
    wrong += o.wrong;
    flagged += o.flagged;
    missing += o.missing;
    extra += o.extra;
    labelsAllOk += o.labelsAllOk;
    okFlagged += o.okFlagged;
  }

  String pct(int n) => rows == 0 ? '-' : '${(100 * n / rows).toStringAsFixed(1)}%';

  @override
  String toString() =>
      'nhãn $labels, dòng $rows: đúng $ok (${pct(ok)}), sai lọt $wrong (${pct(wrong)}), '
      'cần kiểm $flagged (${pct(flagged)}), sót $missing (${pct(missing)}), thừa $extra, '
      'nhãn đúng hết $labelsAllOk/$labels, dòng đúng mà bị đánh dấu $okFlagged';
}

/// Id chất của bộ đọc so với id của đáp án: axit folic ghi µg (không DFE) là dòng folate của DSLD.
String _scoreId(String id) => id == 'folicAcid' ? 'folate' : id;

final _trackedIds = {...dsldGroupToId.values, 'folicAcid', 'fiber', 'addedSugar'};

/// Một dòng app ra, để chấm. `flagged`: màn Xác nhận sẽ đánh dấu cần kiểm (thiếu lượng hay đơn vị, đơn vị không phù hợp
/// với chất, số mơ hồ).
typedef GotLine = ({String? id, String form, double? amount, LabelUnit? unit, bool flagged});

bool _needsReview(ReferencePack pack, String? id, String form, double? amount, LabelUnit? unit, bool compound) =>
    amount == null ||
    amount <= 0 ||
    unit == null ||
    !SupplementIngredientHelper.isUnitCompatible(
      pack,
      nutrientId: id,
      form: form,
      amount: amount,
      unit: unit,
      isCompound: compound,
    );

GotLine gotOf(ParsedIngredientLine p, ReferencePack pack) {
  // Như màn Xác nhận: lượng lệch số % mà một cách đọc khác của cùng chữ số khớp thì lấy cách đọc đó, dòng cần kiểm.
  final pick = LabelPercentCheck.pickReading(
    pack,
    nutrientId: p.nutrientId,
    form: p.form,
    amount: p.amount,
    unit: p.unit,
    percents: p.labelPercents,
    alternatives: p.altAmounts,
  );
  if (pick != null) return (id: p.nutrientId, form: p.form, amount: pick.amount, unit: p.unit, flagged: true);
  // Cùng thứ tự kiểm với màn Xác nhận (ConfirmIngredientsViewModel.reviewReason).
  final agrees = LabelPercentCheck.agrees(
    pack,
    nutrientId: p.nutrientId,
    form: p.form,
    amount: p.amount,
    unit: p.unit,
    percents: p.labelPercents,
    alternatives: p.altAmounts,
  );
  final competing = LabelPercentCheck.readingsCompete(
    pack,
    nutrientId: p.nutrientId,
    form: p.form,
    amount: p.amount,
    unit: p.unit,
    percents: p.labelPercents,
    alternatives: p.altAmounts,
  );
  final mismatch = LabelPercentCheck.check(
    pack,
    nutrientId: p.nutrientId,
    form: p.form,
    amount: p.amount,
    unit: p.unit,
    percents: p.labelPercents,
  );
  return (
    id: p.nutrientId,
    form: p.form,
    amount: p.amount,
    unit: p.unit,
    flagged:
        (p.ambiguousAmount && !agrees) ||
        ((p.lostDecimal || competing) && !agrees) ||
        (p.rowUncertain && !agrees) ||
        (p.compoundNameOnly && !agrees) ||
        mismatch != null ||
        _needsReview(pack, p.nutrientId, p.form, p.amount, p.unit, p.compoundKind == CompoundKind.compound),
  );
}

/// Dòng của đường đọc cũ ghi trong tệp OCR của công cụ đọc ảnh (`currentParsed`).
GotLine gotOfProbe(Map<String, Object?> j, ReferencePack pack) {
  final id = j['nutrientId'] as String?;
  final form = j['form'] as String? ?? NutrientForm.unknown;
  final amount = (j['amount'] as num?)?.toDouble();
  final unit = j['unit'] == null ? null : LabelUnit.values.byName(j['unit']! as String);
  return (id: id, form: form, amount: amount, unit: unit, flagged: _needsReview(pack, id, form, amount, unit, false));
}

bool _amountMatches(GotLine g, TruthRow w) {
  var a = g.amount;
  if (a == null) return false;
  // Vitamin D: nhãn ghi cả IU và µg, đáp án lấy một trong hai; 40 IU = 1 µg (FDA).
  if (w.nutrientId == 'vitD' && g.unit == LabelUnit.iu && w.unit == LabelUnit.ug) {
    a = a / 40;
  } else if (w.nutrientId == 'vitD' && g.unit == LabelUnit.ug && w.unit == LabelUnit.iu) {
    a = a * 40;
  } else if (g.unit != w.unit) {
    return false;
  }
  return (a - w.amount).abs() <= 0.01 * (w.amount.abs() < 1 ? 1 : w.amount.abs());
}

/// Chấm một nhãn. Dòng sai mà đã đánh dấu cần kiểm tính là "cần kiểm".
LabelScore scoreLabel(List<TruthRow> want, List<GotLine> parsed) {
  // Hai dòng cùng chất có thể là cùng lượng: màn Xác nhận đánh dấu cả hai (có thể gấp đôi).
  bool repeated(int i) => parsed.indexed.any(
    (other) =>
        other.$1 != i && other.$2.id == parsed[i].id && EditableIngredient.formsMayMatch(other.$2.form, parsed[i].form),
  );
  final gotIndex = [
    for (final (i, p) in parsed.indexed)
      if (_trackedIds.contains(p.id)) i,
  ];
  final got = [
    for (final i in gotIndex)
      repeated(i)
          ? (id: parsed[i].id, form: parsed[i].form, amount: parsed[i].amount, unit: parsed[i].unit, flagged: true)
          : parsed[i],
  ];
  final used = List<bool>.filled(got.length, false);
  final s = LabelScore()
    ..labels = 1
    ..rows = want.length;
  // Ghép các cặp khớp đúng trước (nhãn có thể có hai dòng cùng chất, vd. folate µg DFE và axit folic), rồi mới tới dòng
  // còn lại.
  final matched = List<bool>.filled(want.length, false);
  for (final (wi, w) in want.indexed) {
    for (var k = 0; k < got.length; k++) {
      if (!used[k] && _scoreId(got[k].id!) == w.nutrientId && _amountMatches(got[k], w)) {
        used[k] = true;
        matched[wi] = true;
        s.ok++;
        if (got[k].flagged) s.okFlagged++;
        break;
      }
    }
  }
  for (final (wi, w) in want.indexed) {
    if (matched[wi]) continue;
    final k = [
      for (var k = 0; k < got.length; k++)
        if (!used[k] && _scoreId(got[k].id!) == w.nutrientId) k,
    ].firstOrNull;
    if (k == null) {
      s.missing++;
      s.missingLines.add(w);
    } else {
      used[k] = true;
      if (got[k].flagged) {
        s.flagged++;
      } else {
        s.wrong++;
        s.wrongLines.add((w, gotIndex[k]));
      }
    }
  }
  s.extra = used.where((u) => !u).length;
  if (s.ok == want.length && s.extra == 0) s.labelsAllOk = 1;
  return s;
}
