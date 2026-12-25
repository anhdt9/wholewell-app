/// Dòng nạp (một chất của một lần ghi) và cách gom thành [IntakeItem] cho engine (refactor-plan, PR 2).
///
/// Một quy tắc duy nhất cho lượng tính giới hạn an toàn, dùng chung cho nhật ký (`journal_db`), cờ vượt giới hạn
/// theo lịch và phản hồi sau khi ghi; `tools/reference_engine.py` làm y hệt (`item_from_lines`, `lines_touch_ul`).
library;

import 'dri.dart';
import 'models.dart';
import 'reference_pack.dart';

/// Các số chính của một món: năng lượng, đạm, béo, bột đường. Với món ăn, app phân biệt "0" và "chưa rõ" cho bốn số này.
const mainFoodAmounts = ['energyKcal', 'protein', 'fat', 'carbohydrate'];

class IntakeLine {
  final String? nutrientId;
  final String? freeName;
  final IntakeSource source;
  final String? form;

  /// [amounts] là số nhỏ nhất có thể, lượng thật có thể cao hơn: dạng chưa rõ, đổi đơn vị theo cách thận trọng, hoặc món
  /// nhà nấu chỉ cộng được phần đã biết vì có nguyên liệu thiếu số.
  final bool uncertain;
  final double? labelAmount;
  final String? labelUnit;

  /// Lượng theo khóa của engine, đã đổi đơn vị và nhân số khẩu phần.
  final Map<String, double> amounts;

  /// Lượng tính giới hạn khi khác [amounts] (vd. vitamin E tự nhiên ghi theo IU).
  final Map<String, double>? ulAmounts;

  /// Dạng trên nhãn của lần uống (chữ in trên nhãn), chỉ để hiện; engine không dùng.
  final String? labelForm;

  const IntakeLine({
    this.nutrientId,
    this.freeName,
    required this.source,
    this.form,
    this.uncertain = false,
    this.labelAmount,
    this.labelUnit,
    required this.amounts,
    this.ulAmounts,
    this.labelForm,
  });

  IntakeLine scaled(double f) => IntakeLine(
    nutrientId: nutrientId,
    freeName: freeName,
    source: source,
    form: form,
    uncertain: uncertain,
    labelAmount: labelAmount,
    labelUnit: labelUnit,
    amounts: {for (final e in amounts.entries) e.key: e.value * f},
    ulAmounts: ulAmounts == null ? null : {for (final e in ulAmounts!.entries) e.key: e.value * f},
    labelForm: labelForm,
  );
}

/// Gom các dòng **cùng nguồn** [source] thành một [IntakeItem].
///
/// - `nutrients`: cộng `amounts` của mọi dòng.
/// - `ulNutrients`: chỉ có với các khóa mà ít nhất một dòng ghi `ulAmounts`; với mỗi khóa đó, cộng
///   `ulAmounts[k]` của dòng có ghi, và `amounts[k]` của dòng không ghi (không bỏ sót dòng nào, nên không
///   tính thiếu so với giới hạn).
IntakeItem itemFromLines({
  required String label,
  required IntakeSource source,
  required Iterable<IntakeLine> lines,
  MealSlot? meal,
  DateTime? at,
  bool addedSugarKnown = true,
  bool energyKnown = true,
  bool macrosKnown = true,
  String? entryId,
}) {
  final list = lines.toList();
  assert(list.every((l) => l.source == source), 'itemFromLines: mọi dòng phải cùng nguồn $source');
  final amounts = <String, double>{};
  final ulKeys = <String>{};
  for (final l in list) {
    for (final e in l.amounts.entries) {
      amounts[e.key] = (amounts[e.key] ?? 0) + e.value;
    }
    final ul = l.ulAmounts;
    if (ul != null && ul.isNotEmpty) ulKeys.addAll(ul.keys);
  }
  final ulNutrients = ulKeys.isEmpty
      ? null
      : {for (final k in ulKeys) k: list.fold(0.0, (s, l) => s + (l.ulAmounts?[k] ?? l.amounts[k] ?? 0.0))};
  return IntakeItem(
    label: label,
    source: source,
    meal: meal,
    at: at,
    addedSugarKnown: addedSugarKnown,
    energyKnown: energyKnown,
    macrosKnown: macrosKnown,
    entryId: entryId,
    nutrients: amounts,
    ulNutrients: ulNutrients,
  );
}

/// Các dòng [lines] có đổi lượng tính giới hạn an toàn của chất [nutrientId] không: theo khóa giới hạn
/// của chất (`ulKey`, vd. vitamin A tính theo retinol, folate tính theo axit folic) và đúng phạm vi nguồn.
bool linesTouchUl(ReferencePack pack, String nutrientId, Iterable<IntakeLine> lines) {
  final def = pack.nutrients[nutrientId];
  if (def == null) return false;
  return lines.any((l) => lineCountsTowardUl(def, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts));
}
