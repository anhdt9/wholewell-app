import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../l10n/app_localizations.dart';
import '../../labels.dart' show unitLabel;
import '../view_models/report_export_view_model.dart';

/// Chữ trong tệp báo cáo, lấy từ ARB. Tên cột mỗi phần là một chuỗi ngăn bằng dấu phẩy.
ReportLabels reportLabels(AppLocalizations l10n) {
  List<String> cols(String s) => s.split(',');
  return ReportLabels(
    title: l10n.reportCsvTitle,
    range: l10n.reportRangeHeader,
    exportedOn: l10n.reportCsvExportedOn,
    packVersion: l10n.reportCsvPackVersion,
    referenceGroup: l10n.reportCsvReferenceGroup,
    cautionMode: l10n.reportCsvCautionMode,
    sources: l10n.reportCsvSources,
    sourcesValue: l10n.reportCsvSourcesValue,
    note: l10n.reportCsvNote,
    noteValue: l10n.reportCsvNoteValue,
    cautionNote: l10n.cautionBanner,
    yes: l10n.reportCsvYes,
    no: l10n.reportCsvNo,
    unknown: l10n.reportCsvUnknown,
    noLoggedDays: l10n.reportNoLoggedDays,
    group: (sex, minAge, maxAge) {
      final who = switch (sex) {
        Sex.male => l10n.sexMale,
        Sex.female => l10n.sexFemale,
        null => l10n.reportCsvAdult,
      };
      final age = maxAge == null ? l10n.reportCsvAgeFrom(minAge) : l10n.reportCsvAgeRange(minAge, maxAge);
      return '$who $age';
    },
    unit: unitLabel,
    dailyTitle: l10n.reportCsvDailyTitle,
    dailyHeader: cols(l10n.reportCsvDailyHeader),
    dailyHeaderCaution: cols(l10n.reportCsvDailyHeaderCaution),
    averageTitle: l10n.reportContentsAverage,
    averageHeader: cols(l10n.reportCsvAverageHeader),
    energyTitle: l10n.reportCsvEnergyTitle,
    energyHeader: cols(l10n.reportCsvEnergyHeader),
    dosesTitle: l10n.reportCsvDosesTitle,
    dosesHeader: cols(l10n.reportCsvDosesHeader),
    doseKind: (kind) => switch (kind) {
      DoseKind.scheduled => l10n.reportCsvDoseScheduled,
      DoseKind.extra => l10n.reportCsvDoseExtra,
      DoseKind.oneOff => l10n.reportCsvDoseOneOff,
    },
    foodsTitle: l10n.reportCsvFoodsTitle,
    foodsHeader: cols(l10n.reportCsvFoodsHeader),
    meal: (meal) => switch (meal) {
      Meal.breakfast => l10n.mealBreakfast,
      Meal.lunch => l10n.mealLunch,
      Meal.dinner => l10n.mealDinner,
      Meal.snack => l10n.mealSnack,
    },
    waterTitle: l10n.reportCsvWaterTitle,
    waterHeader: cols(l10n.reportCsvWaterHeader),
    workoutsTitle: l10n.reportCsvWorkoutsTitle,
    workoutsHeader: cols(l10n.reportCsvWorkoutsHeader),
    intensity: (i) => switch (i) {
      WorkoutIntensity.light => l10n.customActivityLight,
      WorkoutIntensity.moderate => l10n.customActivityModerate,
      WorkoutIntensity.vigorous => l10n.customActivityVigorous,
    },
  );
}
