/// Đổi các lần ghi thành `IntakeItem` cho engine (đặc tả encrypted-db & engine-v2).
library;

import 'package:health_engine/health_engine.dart';

import 'models.dart';

/// Engine đã đọc được lượng tính giới hạn riêng (việc 2).
const engineSupportsUlAmounts = true;

/// Lỗi khi gặp `ulAmounts` mà engine chưa hỗ trợ (giữ lại cho tương thích kiểu).
class UlAmountsNotSupported extends UnsupportedError {
  UlAmountsNotSupported() : super('Lượng tính giới hạn riêng chưa dùng được: cần sửa engine (việc 2) trước');
}

bool _hasUl(IntakeLine l) => l.ulAmounts != null && l.ulAmounts!.isNotEmpty;

/// Ném [UlAmountsNotSupported] nếu có dòng mang `ulAmounts` khi [engineSupportsUlAmounts] là false.
void checkLinesWritable(Iterable<IntakeLine> lines) {
  if (!engineSupportsUlAmounts && lines.any(_hasUl)) throw UlAmountsNotSupported();
}

MealSlot mealSlotOf(FoodEntry f) => switch (f.meal) {
  Meal.breakfast => MealSlot.breakfast,
  Meal.lunch => MealSlot.lunch,
  Meal.dinner => MealSlot.dinner,
  Meal.snack => MealSlot.snack,
};

/// Gom [lines] theo nguồn; cờ "đã biết" thuộc cả lần ghi nên mọi nhóm nguồn mang cùng giá trị.
List<IntakeItem> _group(
  List<IntakeLine> lines, {
  required String label,
  required DateTime at,
  required String entryId,
  MealSlot? meal,
  bool addedSugarKnown = true,
  bool energyKnown = true,
  bool macrosKnown = true,
}) {
  checkLinesWritable(lines);
  final bySource = <IntakeSource, List<IntakeLine>>{};
  for (final l in lines) {
    (bySource[l.source] ??= []).add(l);
  }
  return [
    for (final entry in bySource.entries)
      itemFromLines(
        label: label,
        source: entry.key,
        lines: entry.value,
        meal: meal,
        at: at,
        addedSugarKnown: addedSugarKnown,
        energyKnown: energyKnown,
        macrosKnown: macrosKnown,
        entryId: entryId,
      ),
  ];
}

List<IntakeItem> intakeItemsOfFood(FoodEntry f) {
  // Món không có dòng chất nào vẫn phải được đếm là thiếu.
  if (f.lines.isEmpty && (!f.addedSugarKnown || !f.macrosKnown)) {
    return [
      IntakeItem(
        label: f.name,
        source: IntakeSource.food,
        meal: mealSlotOf(f),
        at: f.at,
        addedSugarKnown: f.addedSugarKnown,
        energyKnown: f.energyKnown,
        macrosKnown: f.macrosKnown,
        entryId: 'food:${f.id}',
        nutrients: const {},
      ),
    ];
  }
  return _group(
    f.lines,
    label: f.name,
    meal: mealSlotOf(f),
    at: f.at,
    addedSugarKnown: f.addedSugarKnown,
    energyKnown: f.energyKnown,
    macrosKnown: f.macrosKnown,
    entryId: 'food:${f.id}',
  );
}

List<IntakeItem> intakeItemsOfDose(DoseEntry d) =>
    _group(d.lines, label: d.name ?? 'Bổ sung', at: d.at, entryId: 'dose:${d.id}');

/// Mọi `IntakeItem` của một ngày.
List<IntakeItem> intakeItemsFor(Iterable<FoodEntry> foods, Iterable<DoseEntry> doses) => [
  for (final f in foods) ...intakeItemsOfFood(f),
  for (final d in doses) ...intakeItemsOfDose(d),
];
