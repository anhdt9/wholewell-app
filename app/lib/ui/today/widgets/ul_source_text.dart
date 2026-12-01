/// Chữ về nguồn của lượng vượt giới hạn an toàn, dùng chung cho thẻ vượt giới hạn và bảng chuông (đặc tả
/// alerts-improve-1, mục A).
library;

import '../../../l10n/app_localizations.dart';
import '../../labels.dart';
import '../view_models/today_view_model.dart' show UlOtherKind, UlSourceSplit;

/// Dòng nguồn: "Từ bổ sung {a} · từ món ăn {b}" khi có cả hai phần; "Tất cả từ …" khi chỉ có một; null khi không
/// tách được.
String? ulSourceLine(AppLocalizations l10n, UlSourceSplit? split, String unit) {
  final s = split;
  if (s == null) return null;
  final fortified = s.otherKind == UlOtherKind.fortified;
  if (s.hasSupplement && s.hasOther) {
    return fortified
        ? l10n.todayUlSplitFortified(fmt(s.supplement), fmt(s.other), unit)
        : l10n.todayUlSplit(fmt(s.supplement), fmt(s.other), unit);
  }
  if (s.hasSupplement) return l10n.todayUlAllSupplement;
  return fortified ? l10n.todayUlAllFortified : l10n.todayUlAllFood;
}

/// Lượng vượt không có phần nào từ bổ sung: thay câu khuyên về liều bổ sung bằng câu về món ăn.
bool ulFromFoodOnly(UlSourceSplit? split) => split != null && !split.hasSupplement;
