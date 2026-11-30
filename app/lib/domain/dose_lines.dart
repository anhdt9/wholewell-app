/// Dòng chất của một lần uống từ thành phần sản phẩm (tách khỏi `ScheduleSafetyUseCase` ở PR 6.9a để repository ghi
/// lần uống dùng chung).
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
