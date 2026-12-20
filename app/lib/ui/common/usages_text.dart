/// Dòng ai dùng một sản phẩm dùng chung (thiết kế kho-dung-chung, stock-overview-expiry): thẻ sản phẩm ở tab Bổ sung.
library;

import 'package:journal_db/models.dart';

import '../../domain/household.dart';
import '../../l10n/app_localizations.dart';
import '../labels.dart';

/// "Mẹ 2 viên/ngày · Bạn 1 viên/ngày".
String usagesText(AppLocalizations l10n, List<ProductUsage> usages, Product product) {
  final unit = l10n.countUnit(product.countUnit);
  return [
    for (final u in usages)
      u.weekly
          ? l10n.householdPerWeek(u.name ?? l10n.householdYou, fmt(u.units), unit)
          : l10n.householdPerDay(u.name ?? l10n.householdYou, fmt(u.units), unit),
  ].join(' · ');
}
