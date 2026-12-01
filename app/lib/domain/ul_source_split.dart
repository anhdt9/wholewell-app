/// Nguồn của lượng vượt giới hạn an toàn (đặc tả alerts-improve-1, mục A): phần từ bổ sung và phần từ nguồn khác
/// trong phạm vi giới hạn của chất.
library;

import 'package:health_engine/health_engine.dart';

/// Nguồn khác bổ sung trong phạm vi giới hạn: món ăn (phạm vi mọi nguồn) hoặc chỉ thực phẩm tăng cường (phạm vi
/// tổng hợp).
enum UlOtherKind { food, fortified }

class UlSourceSplit {
  const UlSourceSplit({required this.supplement, required this.other, required this.otherKind});

  /// Lượng tính giới hạn đến từ bổ sung.
  final double supplement;

  /// Lượng tính giới hạn đến từ nguồn khác trong phạm vi giới hạn.
  final double other;
  final UlOtherKind otherKind;

  bool get hasSupplement => supplement > 0;
  bool get hasOther => other > 0;
}

/// Tách lượng tính giới hạn của [flag] theo nguồn, dùng cùng quy tắc của engine (`amountForUl`) trên các mục của
/// ngày [dayItems], nên hai phần cộng lại bằng lượng của cờ. null khi phạm vi chỉ tính bổ sung (không cần tách),
/// chất không có trong gói, hoặc không có lượng nào.
UlSourceSplit? ulSourceSplitOf(ReferencePack pack, List<IntakeItem> dayItems, UlFlag flag) {
  final def = pack.nutrients[flag.nutrientId];
  if (def == null || def.ulScope == UlScope.supplement) return null;
  final supplement = amountForUl(def, [
    for (final it in dayItems)
      if (it.source == IntakeSource.supplement) it,
  ]);
  final other = amountForUl(def, [
    for (final it in dayItems)
      if (it.source != IntakeSource.supplement) it,
  ]);
  if (supplement <= 0 && other <= 0) return null;
  return UlSourceSplit(
    supplement: supplement,
    other: other,
    otherKind: def.ulScope == UlScope.synthetic ? UlOtherKind.fortified : UlOtherKind.food,
  );
}
