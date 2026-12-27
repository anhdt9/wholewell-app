import 'package:flutter/services.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../domain/added_sugar.dart';
import '../domain/number_format.dart';
import '../domain/portion_label.dart';
import '../l10n/app_localizations.dart';

export '../domain/expiry_month.dart';
export '../domain/number_format.dart';
export '../domain/portion_label.dart';

/// Kho của một sản phẩm: "Còn 6 viên", "Kho đã hết"; chưa thêm hộp nào thì "Chưa có hộp" (chưa phải là hết).
String stockStatusText(AppLocalizations l10n, ProductSummary s) => s.validRemaining > 0
    ? l10n.stockRemaining(fmt(s.validRemaining), l10n.countUnit(s.product.countUnit))
    : s.boxes.isEmpty
    ? l10n.stockNoBoxes
    : l10n.stockEmpty;

/// Nhãn dùng chung, chữ lấy từ ARB (`app_vi.arb`). Dùng lời thường, không hiện tên viết tắt của chuẩn.
extension SharedLabels on AppLocalizations {
  /// Tên chất của một dòng thành phần: chất trong gói dữ liệu, hoặc đường bổ sung (không thuộc gói).
  String ingredientNutrientName(ReferencePack pack, String nutrientId) =>
      isAddedSugar(nutrientId) ? addedSugarName : (pack.nutrients[nutrientId]?.nameVi ?? nutrientId);

  /// Tên dạng vitamin A, E, folate do app xếp, cho dòng mà nhãn không ghi chữ nêu dạng; null khi [form] không có tên
  /// (màn không hiện mã nội bộ). Hợp chất khoáng có tên trong gói dữ liệu (`compoundMeta`).
  String? vitaminFormName(String form) => switch (form) {
    NutrientForm.retinol => formNameRetinol,
    NutrientForm.betaCarotene || NutrientForm.betaCaroteneMass => formNameBetaCarotene,
    NutrientForm.folicAcid => formNameFolicAcid,
    NutrientForm.naturalFolate => formNameNaturalFolate,
    NutrientForm.natural2r => vitENatural,
    NutrientForm.synthetic2r => vitESynthetic,
    _ => null,
  };

  String activityLevel(ActivityLevel l) => switch (l) {
    ActivityLevel.inactive => activityInactive,
    ActivityLevel.lowActive => activityLowActive,
    ActivityLevel.active => activityActive,
    ActivityLevel.veryActive => activityVeryActive,
  };

  /// Tên bữa viết thường trong câu ("Bữa sáng có…").
  String mealInSentence(MealSlot m) => switch (m) {
    MealSlot.breakfast => mealInSentenceBreakfast,
    MealSlot.lunch => mealInSentenceLunch,
    MealSlot.dinner => mealInSentenceDinner,
    MealSlot.snack => mealInSentenceSnack,
  };

  /// Tên bữa của một món trong nhật ký, viết thường trong câu.
  String mealOfEntryInSentence(Meal m) => mealInSentence(switch (m) {
    Meal.breakfast => MealSlot.breakfast,
    Meal.lunch => MealSlot.lunch,
    Meal.dinner => MealSlot.dinner,
    Meal.snack => MealSlot.snack,
  });

  /// Dòng phụ của một món đã ghi: lượng, kèm bữa khi [withMeal] ("1 bát · bữa trưa"); dưới tiêu đề bữa chỉ ghi lượng
  /// (rà soát UX 04/12/2026, mục 24).
  String foodEntrySubtitle(FoodEntry f, {required bool withMeal}) {
    final portion = portionLabel(fmt(f.portionQty), f.portionUnit);
    if (!withMeal) return portion;
    return diaryFoodSubtitle(portion, mealOfEntryInSentence(f.meal));
  }

  /// Tên đa lượng (`protein`, `fat`, `carbohydrate`) và cồn (`alcohol`); mã khác giữ nguyên.
  String macroName(String m) => switch (m) {
    'protein' => macroProtein,
    'fat' => macroFat,
    'carbohydrate' => macroCarbohydrate,
    'alcohol' => macroAlcohol,
    _ => m,
  };

  String notComputedReason(NotComputedReason r, {bool caution = false}) => switch (r) {
    NotComputedReason.eerUnderAge19 => caution ? under19NoCalorieGoalCaution : under19NoCalorieGoal,
    NotComputedReason.missingGestationWeek => caution ? reasonMissingGestationWeekCaution : reasonMissingGestationWeek,
    NotComputedReason.missingPrePregnancyBmi =>
      caution ? reasonMissingPrePregnancyBmiCaution : reasonMissingPrePregnancyBmi,
    NotComputedReason.ageUnsupported => reasonAgeUnsupported,
    NotComputedReason.unknownActivity => reasonUnknownActivity,
    NotComputedReason.missingFoodBetaCaroteneFactor => reasonMissingFoodBetaCaroteneFactor,
    NotComputedReason.missingEsterRatio => reasonMissingEsterRatio,
    NotComputedReason.missingCompoundRatio => reasonMissingCompoundRatio,
    NotComputedReason.missingNutrientInPack => reasonMissingNutrientInPack,
    NotComputedReason.incompleteMacroData => reasonIncompleteMacroData,
    NotComputedReason.noMacroEnergy => reasonNoMacroEnergy,
    NotComputedReason.customActivityNoKcal => reasonCustomActivityNoKcal,
  };

  String countUnit(CountUnit u) => switch (u) {
    CountUnit.tablet => countUnitTablet,
    CountUnit.capsule => countUnitCapsule,
    CountUnit.softgel => countUnitSoftgel,
    CountUnit.sachet => countUnitSachet,
    CountUnit.drop => countUnitDrop,
    CountUnit.ml => 'ml',
    CountUnit.g => 'g',
  };

  /// Lượng của một lần uống bổ sung theo đơn vị của sản phẩm ("1 viên"); sản phẩm không còn thì theo khẩu phần;
  /// lần ghi một lần (không theo sản phẩm) không có lượng.
  String? doseAmount(double servings, {required int? productId, required Product? product}) {
    if (productId == null) return null;
    if (product == null) return doseServings(fmt(servings));
    return '${fmt(doseUnits(servings, product.unitsPerServing))} ${countUnit(product.countUnit)}';
  }
}

/// Bộ nhãn đổi đồng bộ giữa chế độ thường và chế độ thận trọng (`docs/design/eligibility-caution-water.md`).
class CautionLabels {
  final AppLocalizations l10n;
  final bool caution;
  const CautionLabels(this.l10n, {required this.caution});

  String get calorieGoalLabel => caution ? l10n.calorieGoalLabelCaution : l10n.calorieGoalLabel;

  String get calorieGoalExplainer => caution ? l10n.calorieGoalExplainerCaution : l10n.calorieGoalExplainer;

  String get underTargetFilter => caution ? l10n.underTargetFilterCaution : l10n.underTargetFilter;
}

String unitLabel(String u) => switch (u) {
  'ug' => 'µg',
  'iu' => 'IU',
  'ug_RAE' || 'ugRae' => 'µg RAE',
  'ug_DFE' || 'ugDfe' => 'µg DFE',
  'mg_NE' || 'mgNe' => 'mg NE',
  _ => u,
};

String fmtExpiryMonth(String yyyyMm) {
  final parts = yyyyMm.split('-');
  if (parts.length != 2) return yyyyMm;
  return '${parts[1]}/${parts[0]}';
}

/// Ô hạn dùng `MM/YYYY`: chỉ nhận số, gõ đủ 2 số tháng thì tự thêm `/`.
/// Số đầu từ 2 đến 9 chỉ có thể là tháng một chữ số nên thêm `0` phía trước (`8` thành `08/`).
/// Xóa lùi qua dấu `/` thì không thêm lại.
class ExpiryMonthInputFormatter extends TextInputFormatter {
  const ExpiryMonthInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isNotEmpty && digits.codeUnitAt(0) > 0x31) digits = '0$digits';
    if (digits.length > 6) digits = digits.substring(0, 6);
    final deleting = newValue.text.length < oldValue.text.length;
    final String text;
    if (digits.length < 2) {
      text = digits;
    } else if (digits.length == 2) {
      text = deleting && !newValue.text.endsWith('/') ? digits : '$digits/';
    } else {
      text = '${digits.substring(0, 2)}/${digits.substring(2)}';
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Nhãn ngắn của thứ [index] (0 là thứ hai, 6 là chủ nhật): T2 … CN.
String weekdayShortLabel(AppLocalizations l10n, int index) => switch (index) {
  0 => l10n.weekdayShort1,
  1 => l10n.weekdayShort2,
  2 => l10n.weekdayShort3,
  3 => l10n.weekdayShort4,
  4 => l10n.weekdayShort5,
  5 => l10n.weekdayShort6,
  _ => l10n.weekdayShort7,
};

/// Tóm tắt các thứ của mặt nạ [mask]: "Mỗi ngày", "Thứ 2, 4, 6", "Thứ 7, Chủ nhật", "Chủ nhật".
String weekdaysSummary(AppLocalizations l10n, int mask) {
  if (mask == allWeekdays) return l10n.scheduleRepeatDaily;
  final numbers = [
    for (var i = 0; i < 6; i++)
      if ((mask >> i) & 1 == 1) '${i + 2}',
  ];
  final sunday = (mask >> 6) & 1 == 1;
  if (numbers.isEmpty) return l10n.weekdaysSundayOnly;
  final list = numbers.join(', ');
  return sunday ? l10n.weekdaysNumbersSunday(list) : l10n.weekdaysNumbers(list);
}
