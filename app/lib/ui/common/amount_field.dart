/// Ô lượng theo đơn vị của sản phẩm (ghi lần uống, đặt lịch): hậu tố đơn vị, dòng dưới ghi lượng chất của số đang gõ
/// (thiết kế so-vien-thuc-uong).
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../labels.dart';

/// [result]: lượng chất của số đang gõ (`doseResultText`); null khi ô trống, sai hay sản phẩm chưa có thành phần (không
/// có dòng dưới).
InputDecoration amountDecoration(
  AppLocalizations l10n, {
  required String label,
  required Product product,
  required String? result,
  String? errorText,
}) {
  return InputDecoration(
    labelText: label,
    suffixText: l10n.countUnit(product.countUnit),
    helperText: result == null ? null : l10n.doseResultHelper(result),
    helperMaxLines: 6,
    errorText: errorText,
    errorMaxLines: 3,
  );
}
