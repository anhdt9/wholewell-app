/// Chữ của một dòng thành phần: tên chất, lượng kèm dạng, câu cần kiểm. Dùng chung cho Xác nhận thành phần và Sửa sản
/// phẩm.
library;

import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../../labels.dart';
import '../view_models/confirm_ingredients_view_model.dart';

String ingredientLineName(AppLocalizations l10n, ReferencePack pack, EditableIngredient l) =>
    l.nutrientId != null ? l10n.ingredientNutrientName(pack, l.nutrientId!) : (l.freeName ?? l10n.ingredientNotChosen);

/// Lượng trên nhãn (không làm tròn) kèm dạng và cách tính; rỗng khi chưa có lượng.
String ingredientLineDetail(AppLocalizations l10n, ConfirmIngredientsViewModel vm, EditableIngredient l) {
  final pack = vm.pack;
  final def = l.nutrientId == null ? null : pack.nutrients[l.nutrientId!];
  final unit = l.labelUnit;
  var subtitle = '';
  final amount = l.labelAmount;
  if (amount != null) {
    if (unit == null) {
      subtitle = l10n.ingredientUnitUnknown(editableNumber(amount));
    } else {
      subtitle = '${editableNumber(amount)} ${unitLabel(unit.name)}';
      // Dạng trên nhãn (chữ in trên nhãn) thế chỗ tên hợp chất tiếng Việt, không ghi hai lần (thiết kế
      // label-reading-accuracy).
      // Beta-caroten ghi khối lượng: dòng "tính là" cần tên dạng để hiểu, nhãn không ghi thì dùng tên của app.
      final counted = vm.countedVitaminA(l);
      final labelForm = l.labelForm ?? (counted == null ? null : l10n.vitaminFormName(l.form));
      if (l.isCompound && l.nutrientId != null) {
        final meta = pack.compoundMeta[l.nutrientId!]?[l.form];
        if (meta != null && def != null) {
          final elemental = vm.elementalOf(l);
          final name = labelForm ?? meta.nameVi;
          subtitle = elemental != null
              ? l10n.ingredientCompoundLine(name, subtitle, fmt(elemental), unitLabel(def.unit))
              : l10n.ingredientWithForm(name, subtitle);
        } else if (labelForm != null) {
          subtitle = l10n.ingredientCautious(l10n.ingredientAmountWithLabelForm(subtitle, labelForm));
        } else {
          subtitle = l10n.ingredientWithForm(l10n.ingredientUnknownForm, subtitle);
        }
      } else if (labelForm != null) {
        subtitle = l10n.ingredientAmountWithLabelForm(subtitle, labelForm);
        // Vitamin A, E, folate chưa rõ cách tính: tính giới hạn theo cách thận trọng nhất. Folate có lượng axit folic
        // trên nhãn thì đã rõ phần tính giới hạn.
        final cautious = switch (l.nutrientId) {
          'vitA' || 'vitE' => l.form == NutrientForm.unknown,
          'folate' => l.form == NutrientForm.unknown && vm.folicAcidOf(l) == null,
          _ => false,
        };
        if (cautious) {
          subtitle = l10n.ingredientCautious(subtitle);
        }
      }
      final folic = vm.folicAcidOf(l);
      if (folic != null) subtitle = l10n.ingredientFolicAcidPart(subtitle, fmt(folic));
      if (counted != null && def != null) {
        subtitle = l10n.ingredientCountedAs(subtitle, fmt(counted), unitLabel(def.unit));
      }
    }
  }
  return subtitle;
}

/// Câu cần kiểm của dòng, hay câu số khá lớn; null khi không có.
IngredientLineNote? ingredientLineNote(AppLocalizations l10n, ConfirmIngredientsViewModel vm, EditableIngredient l) {
  final (amount, unit) = (l.labelAmount, l.labelUnit);
  final title = ingredientLineName(l10n, vm.pack, l);
  return switch (vm.reviewReason(l)) {
    IngredientReviewReason.noAmount => IngredientLineNote(l10n.reviewNoAmount),
    IngredientReviewReason.noUnit => IngredientLineNote(l10n.reviewNoUnit),
    IngredientReviewReason.unitIncompatible => IngredientLineNote(
      l10n.reviewUnitIncompatible(unitLabel(unit!.name)),
      error: true,
    ),
    IngredientReviewReason.ambiguousNumber => IngredientLineNote(l10n.reviewAmbiguousNumber),
    IngredientReviewReason.lostDecimal => IngredientLineNote(l10n.reviewLostDecimal),
    IngredientReviewReason.rowUnclear => IngredientLineNote(l10n.reviewRowUnclear),
    IngredientReviewReason.readByPercent => IngredientLineNote(
      l10n.reviewReadByPercent(fmt(l.readByPercent!), fmt(amount!), unitLabel(unit!.name)),
    ),
    IngredientReviewReason.percentMismatch => IngredientLineNote(
      l10n.reviewPercentMismatch(
        fmt(vm.percentMismatch(l)!.percent),
        fmt(vm.percentMismatch(l)!.implied),
        unitLabel(unit!.name),
      ),
    ),
    IngredientReviewReason.groupsDiffer => IngredientLineNote(l10n.reviewGroupsDiffer),
    IngredientReviewReason.compoundName => IngredientLineNote(l10n.reviewCompoundName(title.toLowerCase())),
    IngredientReviewReason.duplicateNutrient => IngredientLineNote(l10n.reviewDuplicateNutrient),
    null => vm.largeAmountWarning(l) ? IngredientLineNote(l10n.largeAmountWarning) : null,
  };
}

/// Câu cần kiểm của một dòng: biểu tượng cảnh báo và chữ; đơn vị không hợp chất thì màu lỗi.
class IngredientLineNote extends StatelessWidget {
  const IngredientLineNote(this.message, {super.key, this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? Theme.of(context).colorScheme.error : context.wwColors.warning;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(error ? AppIcons.error : AppIcons.warning, size: 16, color: color)),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}
