/// Bảng đầy đủ trên nhãn (đặc tả dung-nhu-nhan, mục 1): mọi hàng của NIH DSLD, đúng thứ tự, tên và lượng nguyên văn
/// tiếng Anh, kể cả hàng app không tính. Chỉ để xem; lượng để tính lấy từ `DsldLabelTable`.
library;

import 'package:dsld_library/dsld_library.dart';

/// Một hàng của bảng.
class LabelPanelRow {
  const LabelPanelRow({
    required this.name,
    required this.form,
    required this.level,
    required this.amount,
    required this.amounts,
    required this.isEnergy,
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
