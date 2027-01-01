/// Bảng trên nhãn (đặc tả dung-nhu-nhan, mục 1): mọi hàng của NIH DSLD, đúng thứ tự, tên và lượng nguyên văn tiếng Anh,
/// kể cả hàng app không tính ([labelPanelRows]); màn chỉ hiện các hàng mà khối "Theo nhãn" chưa ghi ([otherLabelRows]).
/// Chỉ để xem; lượng để tính lấy từ `DsldLabelTable`.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'dsld_ingredient_mapper.dart';

/// Một hàng của bảng.
class LabelPanelRow {
  const LabelPanelRow({
    required this.name,
    required this.form,
    required this.level,
    required this.amount,
    required this.amounts,
    required this.isEnergy,
    this.facts = const [],
  });

  final String name;

  /// Dạng ghi trong ngoặc trên nhãn; rỗng khi không ghi.
  final String form;

  /// 0 là hàng chính, từ 1 là hàng con thụt vào.
  final int level;

  /// Lượng ("200 mg", "<1 g", "8%"); rỗng khi nhãn không ghi lượng hay ghi nhiều lượng ([amounts]).
  final String amount;

  /// Nhãn ghi nhiều lượng cho hàng này (nhiều cột khẩu phần, nhiều nhóm tuổi): mỗi lượng một dòng "1 Tablet(s): 5 mg".
  final List<String> amounts;

  /// Hàng năng lượng: bỏ khi người dùng ẩn số calo.
  final bool isEnergy;

  /// Các dòng DSLD của hàng.
  final List<DsldFact> facts;

  LabelPanelRow _atLevel(int level) => LabelPanelRow(
    name: name,
    form: form,
    level: level,
    amount: amount,
    amounts: amounts,
    isEnergy: isEnergy,
    facts: facts,
  );
}

/// Các hàng của nhãn [detail] mà thành phần đang lưu [ingredients] chưa ghi, để không hiện hai lần cùng một lượng (chủ dự
/// án yêu cầu 01/01/2027). Hàng ghi nhiều lượng (nhiều cột, nhiều nhóm tuổi) thì giữ, vì dòng đang lưu chỉ có một. Hỗn
/// hợp đã ghi mà có chất con không ghi lượng thì giữ cả tên hỗn hợp, để biết chất con thuộc đâu.
List<LabelPanelRow> otherLabelRows(DsldProductDetail detail, List<ProductIngredient> ingredients, ReferencePack pack) {
  final left = [...ingredients];
  final taken = <DsldFact>{};
  for (final MapEntry(key: line, value: fact) in DsldIngredientMapper.mapProduct(detail, pack).sources.entries) {
    final i = left.indexWhere(
      (s) =>
          s.nutrientId == line.nutrientId &&
          s.freeName?.trim() == line.freeName?.trim() &&
          s.labelAmount != null &&
          s.labelAmount == line.labelAmount &&
          s.labelUnit == line.labelUnit?.name,
    );
    if (i < 0) continue;
    left.removeAt(i);
    taken.add(fact);
  }
  final rows = labelPanelRows(detail);
  String text(LabelPanelRow r) => [r.name, r.form, r.amount].join('|').toLowerCase();
  // DSLD có chỗ gõ một hàng hai lần.
  final shown = {
    for (final r in rows)
      if (r.amounts.isEmpty && r.facts.any(taken.contains)) text(r),
  };
  final keep = [for (final r in rows) r.amounts.isNotEmpty || !shown.contains(text(r))];
  for (final (i, r) in rows.indexed) {
    if (!keep[i] || r.amount.isNotEmpty || r.amounts.isNotEmpty) continue;
    var level = r.level;
    for (var j = i - 1; j >= 0 && level > 0; j--) {
      if (rows[j].level >= level) continue;
      level = rows[j].level;
      keep[j] = true;
    }
  }
  final out = <LabelPanelRow>[];
  final above = <int>[];
  for (final (i, r) in rows.indexed) {
    while (above.isNotEmpty && above.last >= r.level) {
      above.removeLast();
    }
    if (!keep[i]) continue;
    out.add(r._atLevel(above.length));
    above.add(r.level);
  }
  return out;
}

/// Khẩu phần như nhãn in, khi nói nhiều hơn số đơn vị đang lưu của [product] ("1 Scoop(s) [30 g]"); null khi chỉ lặp lại
/// ("1 Capsule(s)").
String? printedServingOf(DsldProductDetail detail, Product product, ReferencePack pack) {
  final text = (detail.amountServing.isNotEmpty ? detail.amountServing : detail.servingSize).trim();
  if (text.isEmpty) return null;
  final units = DsldIngredientMapper.mapProduct(detail, pack).suggestedUnitsPerServing;
  final plain = !text.replaceAll(RegExp(r'\([a-z]+\)', caseSensitive: false), '').contains(RegExp(r'[(\[;]'));
  return plain && units != null && (units - product.unitsPerServing).abs() < 1e-6 ? null : text;
}

List<LabelPanelRow> labelPanelRows(DsldProductDetail detail) {
  final printed = <List<DsldFact>>[];
  for (final f in detail.facts) {
    f.sameRow && printed.isNotEmpty ? printed.last.add(f) : printed.add([f]);
  }
  return [for (final facts in printed) _row(facts)];
}

LabelPanelRow _row(List<DsldFact> facts) {
  final first = facts.first;
  final known = <({String serving, String group, String text})>[];
  for (final f in facts) {
    final text = labelAmountText(f);
    // Cùng khẩu phần, cùng lượng, chỉ khác nhóm giá trị hằng ngày: nhãn in một lần.
    if (text.isEmpty || known.any((k) => k.serving == f.serving && k.text == text)) continue;
    known.add((serving: f.serving, group: f.dvGroup, text: text));
  }
  final servings = {for (final k in known) k.serving};
  String line(({String serving, String group, String text}) k) {
    final sameServing = known.where((o) => o.serving == k.serving).length > 1;
    final head = [
      if (servings.length > 1 && k.serving.isNotEmpty) k.serving,
      if (sameServing && k.group.isNotEmpty) k.group,
    ].join(', ');
    return head.isEmpty ? k.text : '$head: ${k.text}';
  }

  return LabelPanelRow(
    name: first.ingredient,
    form: first.form,
    level: first.level,
    amount: known.length == 1 ? known.single.text : '',
    amounts: known.length > 1 ? [for (final k in known) line(k)] : const [],
    isEnergy: facts.any(_isEnergy),
    facts: facts,
  );
}

/// Lượng của [f] như nhãn in; rỗng khi nhãn không ghi.
String labelAmountText(DsldFact f) {
  final amount = f.amount.trim();
  final unit = _unitText(f);
  if (amount.isNotEmpty) return unit.isEmpty || unit == '%' ? '$amount$unit' : '$amount\u00a0$unit';
  if (f.percent.isNotEmpty) return '${f.percent}%';
  // DSLD để trống số khi nhãn ghi 0 mà vẫn ghi đơn vị (đối chiếu bản JSON của DSLD 01/01/2027).
  if (_zeroUnits.contains(unit)) return '0\u00a0$unit';
  if (_isCalorieUnit(f.unit)) return '0';
  return unit == '%' ? '0%' : '';
}

const _zeroUnits = {'g', 'mg', 'mcg', 'IU', 'kJ'};

/// Đơn vị theo cách in của nhãn: DSLD ghi "Gram(s)", "{Calories}" theo danh mục riêng của mình.
String _unitText(DsldFact f) {
  final unit = f.unit.trim();
  return switch (unit.toLowerCase()) {
    'none' => '',
    'gram(s)' || 'gram' || 'grams' || 'gm' => 'g',
    // "Calories 10": tên hàng đã là đơn vị.
    _ when _isCalorieUnit(unit) && f.ingredient.toLowerCase().contains('calorie') => '',
    'calorie(s)' || '{calories}' => 'Calories',
    _ => unit.replaceAll(RegExp('[{}]'), ''),
  };
}

bool _isCalorieUnit(String unit) =>
    const {'calorie(s)', '{calories}', 'calories', 'calorie', 'kcal', 'kcal(s)'}.contains(unit.trim().toLowerCase());

/// Nhận theo tên: DSLD có chỗ gõ nhầm đơn vị ("Total Carbohydrates" theo Calories, "Calories" theo Gram).
final _energyName = RegExp(r'^(?:total |fat )?calories(?:$| from\b| derived from\b)|^energy$', caseSensitive: false);

bool _isEnergy(DsldFact f) => _energyName.hasMatch(f.ingredient.trim());
