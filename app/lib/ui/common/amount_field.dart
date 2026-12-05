/// Ô lượng theo đơn vị của sản phẩm (ghi lần uống, đặt lịch): hậu tố đơn vị, dòng dưới quy ra khẩu phần theo số đang
/// gõ (đặc tả planner, đợt 0).
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../labels.dart';

/// [servings]: số khẩu phần ứng với chữ trong ô; null khi ô trống hoặc sai (dòng dưới chỉ ghi mỗi khẩu phần).
InputDecoration amountDecoration(
  AppLocalizations l10n, {
  required String label,
  required Product product,
  required double? servings,
  String? errorText,
}) {
  final unit = l10n.countUnit(product.countUnit);
  final perServing = fmt(product.unitsPerServing);
  return InputDecoration(
    labelText: label,
    suffixText: unit,
    helperText: servings == null
        ? l10n.perServingHelper(perServing, unit)
        : l10n.amountServingHelper(fmt(servings), perServing, unit),
    helperMaxLines: 3,
    errorText: errorText,
    errorMaxLines: 3,
  );
}
