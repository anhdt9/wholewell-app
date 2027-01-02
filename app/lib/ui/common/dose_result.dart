/// Lượng chất của một lần uống bằng chữ (thiết kế so-vien-thuc-uong): "400 mg canxi, 5 µg vitamin D và 2 chất khác".
/// Tính bằng đúng phép tính của màn Tổng các chất theo lịch, nên số luôn khớp.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../domain/use_cases/schedule_totals_use_case.dart';
import '../../l10n/app_localizations.dart';
import '../core/nutrient_units.dart';
import '../labels.dart';

/// Số chất nêu tên trong một dòng; còn lại gộp thành "và {n} chất khác".
const doseResultMaxNames = 3;

/// Lượng chất của [servings] khẩu phần theo thứ tự ở Hôm nay; chất chưa rõ lượng không có. null khi [servings] trống hay
/// không có chất nào. [rest]: có nêu số chất còn lại khi nhiều hơn [maxNames].
String? doseResultText(
  AppLocalizations l10n,
  NutrientUnits units,
  ReferencePack pack,
  List<ProductIngredient> ingredients,
  double? servings, {
  int maxNames = doseResultMaxNames,
  bool rest = true,
}) {
  if (servings == null || !servings.isFinite || servings <= 0) return null;
  final parts = [
    for (final t in ScheduleTotalsUseCase(pack).ofDose(ingredients, servings))
      if (!t.atLeast && t.amount > 0) _part(l10n, units, pack, t),
  ];
  if (parts.isEmpty) return null;
  final shown = parts.take(maxNames).join(', ');
  final more = parts.length - maxNames;
  return rest && more > 0 ? l10n.doseResultMore(shown, more) : shown;
}

String _part(AppLocalizations l10n, NutrientUnits units, ReferencePack pack, ScheduleTotal t) => switch (t) {
  NutrientTotal(:final nutrientId) =>
    '${units.withUnit(pack, nutrientId, t.amount)} ${_inSentence(pack.nutrients[nutrientId]?.nameVi ?? nutrientId)}',
  EpaDhaTotal() => '${fmt(t.amount)}\u00a0mg ${l10n.todayEpaDhaName}',
  FreeNameTotal(:final name, :final unit) => '${fmt(t.amount)}\u00a0${unitLabel(unit)} $name',
};

/// Tên chất giữa câu: chữ đầu viết thường ("Canxi" thành "canxi"), trừ tên viết tắt.
String _inSentence(String name) =>
    name.length > 1 && name[1] == name[1].toLowerCase() ? name[0].toLowerCase() + name.substring(1) : name;
