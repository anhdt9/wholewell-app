/// Chấm kết quả bộ đọc nhãn so với đáp án NIH DSLD (đặc tả label-reading-accuracy, mục 6).
///
/// Một dòng đáp án (chất app theo dõi) là: đúng (đúng chất, lượng sai số 1%, đúng đơn vị); sai lọt (app ra chất đó
/// nhưng lượng hay đơn vị sai, mà không đánh dấu cần kiểm); sót (app không ra chất đó). Dòng app ra mà đáp án không có
/// chất đó là "thừa".
library;

import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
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
};

/// Đơn vị của DSLD -> đơn vị trên nhãn của app.
const dsldUnitToApp = {
  'mg': LabelUnit.mg,
  'mcg': LabelUnit.ug,
  'Gram(s)': LabelUnit.g,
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

  Map<String, Object?> toJson() => {'id': nutrientId, 'q': amount, 'u': unit?.name, 'n': name, 'f': forms};

  factory TruthRow.fromJson(Map<String, Object?> j) => TruthRow(
    j['id']! as String,
    (j['q']! as num).toDouble(),
    j['u'] == null ? null : LabelUnit.values.byName(j['u']! as String),
    j['n']! as String,
    (j['f'] as List? ?? const []).cast<String>(),
  );
}

/// Dòng đáp án của các chất app theo dõi, từ `truth.json` (bản rút gọn bản ghi nhãn DSLD).
List<TruthRow> truthRows(Map<String, Object?> truth) {
  final out = <TruthRow>[];
  void walk(List<Object?> rows) {
    for (final r in rows.cast<Map<String, Object?>>()) {
      // Nhóm có thể kèm chú thích: "Vitamin A (unspecified)".
      final group = (r['ingredientGroup'] as String? ?? '').replaceFirst(RegExp(r'\s*\(.*\)$'), '');
      final id = dsldGroupToId[group];
      final q = r['quantity'] as num?;
      if (id != null && q != null && q != 0) {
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
      walk(r['nested'] as List? ?? const []);
    }
  }

  walk(truth['rows'] as List? ?? const []);
  return out;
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
        confidence: (l['conf'] as num?)?.toDouble(),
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

  void add(LabelScore o) {
    labels += o.labels;
    rows += o.rows;
    ok += o.ok;
    wrong += o.wrong;
    flagged += o.flagged;
    missing += o.missing;
    extra += o.extra;
    labelsAllOk += o.labelsAllOk;
  }

  String pct(int n) => rows == 0 ? '-' : '${(100 * n / rows).toStringAsFixed(1)}%';

  @override
  String toString() =>
      'nhãn $labels, dòng $rows: đúng $ok (${pct(ok)}), sai lọt $wrong (${pct(wrong)}), '
      'cần kiểm $flagged (${pct(flagged)}), sót $missing (${pct(missing)}), thừa $extra, '
      'nhãn đúng hết $labelsAllOk/$labels';
}

/// Id chất của bộ đọc so với id của đáp án: axit folic ghi µg (không DFE) là dòng folate của DSLD.
String _scoreId(String id) => id == 'folicAcid' ? 'folate' : id;

final _trackedIds = {...dsldGroupToId.values, 'folicAcid'};

/// Một dòng app ra, để chấm.
typedef GotLine = ({String? id, double? amount, LabelUnit? unit, bool flagged});

GotLine gotOf(ParsedIngredientLine p) => (id: p.nutrientId, amount: p.amount, unit: p.unit, flagged: p.ambiguousAmount);

/// Dòng của đường đọc cũ ghi trong tệp OCR của công cụ đọc ảnh (`currentParsed`).
GotLine gotOfProbe(Map<String, Object?> j) => (
  id: j['nutrientId'] as String?,
  amount: (j['amount'] as num?)?.toDouble(),
  unit: j['unit'] == null ? null : LabelUnit.values.byName(j['unit']! as String),
  flagged: false,
);

bool _amountMatches(GotLine g, TruthRow w) {
  final a = g.amount;
  if (a == null || g.unit != w.unit) return false;
  return (a - w.amount).abs() <= 0.01 * (w.amount.abs() < 1 ? 1 : w.amount.abs());
}

/// Chấm một nhãn. Dòng sai mà đã đánh dấu cần kiểm tính là "cần kiểm".
LabelScore scoreLabel(List<TruthRow> want, List<GotLine> parsed) {
  final got = parsed.where((p) => _trackedIds.contains(p.id)).toList();
  final used = List<bool>.filled(got.length, false);
  final s = LabelScore()
    ..labels = 1
    ..rows = want.length;
  for (final w in want) {
    final cands = [
      for (var k = 0; k < got.length; k++)
        if (!used[k] && _scoreId(got[k].id!) == w.nutrientId) k,
    ];
    final hit = cands.where((k) => _amountMatches(got[k], w)).firstOrNull;
    if (hit != null) {
      used[hit] = true;
      s.ok++;
    } else if (cands.isNotEmpty) {
      used[cands.first] = true;
      if (got[cands.first].flagged) {
        s.flagged++;
      } else {
        s.wrong++;
      }
    } else {
      s.missing++;
    }
  }
  s.extra = used.where((u) => !u).length;
  if (s.ok == want.length && s.extra == 0) s.labelsAllOk = 1;
  return s;
}
