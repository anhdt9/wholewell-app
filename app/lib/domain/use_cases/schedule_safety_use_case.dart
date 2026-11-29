/// Phần ghép an toàn của lịch uống (ADR 0015, PR 5a-3c): Schedule + Supplement (thành phần) + Settings (giờ bữa,
/// câu "Bạn có biết"). Không giữ state; ViewModel hoặc `AppCoordinator` nghe các repository rồi gọi.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

/// Dòng chất của [servings] khẩu phần từ thành phần sản phẩm (đổi đơn vị theo gói dữ liệu).
List<IntakeLine> doseLinesFromIngredients(ReferencePack pack, List<ProductIngredient> ingredients, double servings) {
  final conv = UnitConverter(pack);
  final out = <IntakeLine>[];
  for (final ing in ingredients) {
    if (ing.nutrientId == null || ing.labelAmount == null || ing.labelUnit == null) {
      if (ing.freeName != null && ing.freeName!.trim().isNotEmpty) {
        out.add(
          IntakeLine(
            freeName: ing.freeName,
            source: IntakeSource.supplement,
            form: ing.form,
            labelAmount: ing.labelAmount == null ? null : ing.labelAmount! * servings,
            labelUnit: ing.labelUnit,
            amounts: const {},
          ),
        );
      }
      continue;
    }
    final lu = LabelUnit.values.where((u) => u.name == ing.labelUnit).firstOrNull;
    if (lu == null) continue;
    final converted = conv.convertIntakeLine(
      IntakeLineInput(
        nutrientId: ing.nutrientId,
        source: IntakeSource.supplement,
        form: ing.form,
        amount: ing.labelAmount! * servings,
        unit: lu,
        compoundKind: ing.isCompound
            ? (ing.form == NutrientForm.unknown ? CompoundKind.unknown : CompoundKind.compound)
            : CompoundKind.elemental,
      ),
    );
    out.add(
      IntakeLine(
        nutrientId: ing.nutrientId,
        source: IntakeSource.supplement,
        form: ing.form,
        uncertain: converted.uncertain,
        labelAmount: ing.labelAmount! * servings,
        labelUnit: ing.labelUnit,
        amounts: converted.amounts,
        ulAmounts: converted.ulAmounts,
      ),
    );
  }
  return out;
}

class ScheduleSafetyUseCase {
  const ScheduleSafetyUseCase(this.pack);

  final ReferencePack pack;

  /// Cờ vượt giới hạn an toàn theo tổng lịch hằng ngày ([schedules] có thể là bản xem trước của màn Đặt lịch).
  List<UlFlag> ulFlags({
    required Profile? profile,
    required List<Schedule> schedules,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
  }) {
    final p = profile;
    if (p == null || schedules.isEmpty) return const [];
    final prodMap = {for (final s in products) s.product.id: s.product.name};
    final items = <IntakeItem>[];
    for (final s in schedules) {
      final ings = ingredients[s.productId];
      if (ings == null || ings.isEmpty) continue;
      final lines = [
        for (final l in doseLinesFromIngredients(pack, ings, s.servings))
          if (l.nutrientId != null) l,
      ];
      // Một quy tắc gom duy nhất của engine: dòng không ghi lượng tính giới hạn vẫn được tính (PR 2).
      final item = itemFromLines(
        label: prodMap[s.productId] ?? 'Bổ sung #${s.productId}',
        source: IntakeSource.supplement,
        lines: lines,
      );
      if (item.nutrients.isNotEmpty) items.add(item);
    }
    return checkUlSchedule(pack, p, items);
  }

  /// Đánh giá các quy tắc lịch từ gói dữ liệu (thuần dữ liệu).
  List<ScheduleNotice> notices({
    required List<Schedule> schedules,
    required Map<int, List<ProductIngredient>> ingredients,
    required DayTimesSettings dayTimes,
  }) {
    if (schedules.isEmpty) return const [];
    final mealTimes = MealTimes(
      breakfast: dayTimes.hasBreakfast ? dayTimes.breakfast : null,
      lunch: dayTimes.hasLunch ? dayTimes.lunch : null,
      dinner: dayTimes.hasDinner ? dayTimes.dinner : null,
    );
    final inputs = <ScheduledDoseInput>[];
    for (final s in schedules) {
      final ings = ingredients[s.productId] ?? const [];
      final lines = doseLinesFromIngredients(pack, ings, s.servings);
      final nuts = <ScheduledNutrient>[];
      for (final l in lines) {
        if (l.nutrientId == null) continue;
        final val = l.amounts[l.nutrientId!];
        if (val != null && val > 0) {
          nuts.add(ScheduledNutrient(nutrientId: l.nutrientId!, form: l.form ?? 'unknown', amount: val));
        }
      }
      inputs.add(ScheduledDoseInput(scheduleId: s.id, productId: s.productId, timeOfDay: s.timeOfDay, nutrients: nuts));
    }
    return evaluateScheduleRules(pack, mealTimes, inputs);
  }

  /// Chữ ký của bộ câu nhắc lịch (để nhớ người dùng đã ẩn bộ nào).
  static String signature(List<ScheduleNotice> notices) {
    final keys = [for (final n in notices) '${n.ruleId}@${n.timeOfDay}@${n.productIds.join(",")}']..sort();
    return keys.join('|');
  }

  /// Câu "Bạn có biết" của [day] (1 câu/ngày): chỉ khi đang xem hôm nay, đã bật, không vượt giới hạn, chưa ẩn; bỏ
  /// quy tắc đang nhắc; chỉ quy tắc mà mọi chất đều có trong kho.
  ScheduleRule? tipRule({
    required DateTime day,
    required bool isViewingToday,
    required DayTimesSettings dayTimes,
    required bool hasUlWarnings,
    required bool tipHidden,
    required List<ScheduleNotice> notices,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
  }) {
    if (!isViewingToday || !dayTimes.showTipCard || hasUlWarnings || tipHidden) return null;
    final activeRuleIds = {
      for (final n in notices)
        if (n.severity == 'notice') n.ruleId,
    };
    final inStockNutrients = <String>{};
    for (final s in products) {
      for (final ing in ingredients[s.product.id] ?? const <ProductIngredient>[]) {
        if (ing.nutrientId != null) inStockNutrients.add(ing.nutrientId!);
      }
    }
    final eligible = [
      for (final r in pack.scheduleRules)
        if (!activeRuleIds.contains(r.id) && r.nutrients.every(inStockNutrients.contains)) r,
    ];
    if (eligible.isEmpty) return null;
    final dayIdx = day.difference(DateTime(2026, 1, 1)).inDays.abs();
    return eligible[dayIdx % eligible.length];
  }
}
