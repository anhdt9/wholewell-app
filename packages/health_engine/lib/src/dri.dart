/// Chọn nhóm DRI từ dữ liệu gói, mục tiêu RDA/AI và kiểm tra UL.
library;

import 'dart:math' as math;

import 'models.dart';
import 'reference_pack.dart';

GroupDef? _findGroup(ReferencePack pack, DriSubject p) {
  for (final g in pack.groups) {
    if (g.stage != p.stage) continue;
    if (g.sex != null && g.sex != p.sex) continue;
    if (p.ageYears < g.minAge) continue;
    if (g.maxAge != null && p.ageYears > g.maxAge!) continue;
    return g;
  }
  return null;
}

/// Nhóm DRI theo dữ liệu gói. Ném [NotComputed] khi tuổi không khớp nhóm nào.
GroupDef driGroupDefFor(ReferencePack pack, DriSubject p) {
  final g = _findGroup(pack, p);
  if (g == null) throw const NotComputed(NotComputedReason.ageUnsupported);
  return g;
}

/// Mã nhóm DRI theo dữ liệu gói.
String driGroupFor(ReferencePack pack, DriSubject p) => driGroupDefFor(pack, p).id;

class Target {
  final String nutrientId;
  final double value;
  final TargetKind kind;

  /// true khi là AI: hiển thị "mức ước tính".
  bool get isEstimate => kind == TargetKind.ai;
  const Target(this.nutrientId, this.value, this.kind);
}

/// Mục tiêu RDA/AI cho [nutrientId]; null nếu chất không có mục tiêu.
///
/// Đạm: nhóm có `proteinPerKg` trong gói tính theo cân nặng, còn lại đọc từ bảng.
Target? targetFor(ReferencePack pack, Profile p, String nutrientId) {
  final def = pack.nutrients[nutrientId];
  if (def == null || def.kind == TargetKind.none) return null;
  final g = driGroupDefFor(pack, p);
  if (nutrientId == 'protein' && g.proteinPerKg != null) {
    return Target(nutrientId, _round1(g.proteinPerKg! * p.weightKg), def.kind);
  }
  final v = def.target[g.id];
  return v == null ? null : Target(nutrientId, v, def.kind);
}

/// UL cho [nutrientId], đã xét quy tắc 12 tháng trước mốc đổi nhóm tuổi
/// (lấy mức thấp hơn giữa nhóm hiện tại và nhóm kế tiếp); null nếu nguồn chưa đặt giới hạn cho nhóm hiện tại, dù nhóm
/// kế tiếp có (vanadi ở tuổi 18).
double? ulFor(ReferencePack pack, DriSubject p, String nutrientId) {
  final def = pack.nutrients[nutrientId];
  if (def == null) return null;
  final g1 = driGroupDefFor(pack, p);
  final u1 = def.ul[g1.id];
  if (u1 != null && g1.maxAge != null && p.ageYears == g1.maxAge) {
    final g2 = _findGroup(pack, p.withAge(p.ageYears + 1));
    if (g2 != null && g2.id != g1.id) {
      final u2 = def.ul[g2.id];
      return u2 == null ? u1 : math.min(u1, u2);
    }
  }
  return u1;
}

/// Sai số tương đối khi so một lượng với giới hạn: chỉ bỏ phần dư của phép cộng số thực (0,1 + 32,2 + 2,7 mg niacin ra
/// 35,00000000000001), nhỏ hơn rất nhiều lần chữ số cuối của mọi nhãn nên không bỏ lượng vượt thật nào.
const _limitTolerance = 1e-9;

/// [amount] có vượt [limit] không, dùng cho mọi chỗ so với giới hạn (giới hạn an toàn, đường bổ sung mỗi bữa, mốc của quy
/// tắc lịch). Bằng đúng giới hạn thì chưa vượt; không làm tròn lượng trước khi so.
bool exceedsLimit(double amount, double limit) => amount - limit > limit * _limitTolerance;

/// [amount] đã đủ mức khuyến nghị [target]: tổng thật đúng bằng mức mà phép cộng số thực ra 7,999999999999999 thì vẫn đủ.
bool reachesTarget(double amount, double target) => !exceedsLimit(target, amount);

/// Kiểm tra nguồn nạp có nằm trong phạm vi UL của chất hay không.
bool isSourceInUlScope(UlScope scope, IntakeSource source) => switch (scope) {
  UlScope.total => true,
  UlScope.supplement => source == IntakeSource.supplement,
  UlScope.synthetic => source == IntakeSource.supplement || source == IntakeSource.fortified,
};

/// Kiểm tra một dòng nạp có đóng góp (> 0) vào giới hạn an toàn của [def] hay không,
/// dùng chung một quy tắc duy nhất với [amountForUl].
bool lineCountsTowardUl(
  NutrientDef def, {
  required IntakeSource source,
  required Map<String, double> amounts,
  Map<String, double>? ulAmounts,
}) {
  if (!isSourceInUlScope(def.ulScope, source)) return false;
  final key = def.ulKey ?? def.id;
  final ulAmt = ulAmounts?[key] ?? amounts[key] ?? 0;
  return ulAmt > 0;
}

/// Lượng chất dùng để so với UL, đúng phạm vi UL của từng chất (ưu tiên [IntakeItem.ulNutrients]).
double amountForUl(NutrientDef def, Iterable<IntakeItem> items) {
  final key = def.ulKey ?? def.id;
  var sum = 0.0;
  for (final it in items) {
    if (isSourceInUlScope(def.ulScope, it.source)) {
      sum += it.amountForUlKey(key);
    }
  }
  return sum;
}

enum UlFlagKind { daily, sevenDayAverage, schedule }

class UlFlag {
  final String nutrientId;
  final UlFlagKind kind;
  final double amount;
  final double ul;
  final UlScope scope;
  final int? dayCount;

  const UlFlag(this.nutrientId, this.kind, this.amount, this.ul, this.scope, [this.dayCount]);

  double get excess => amount - ul;
  double get percentOver => excess / ul * 100;
  double get percentOfUl => amount / ul * 100;
  bool get isSevenDayAverage => kind == UlFlagKind.sevenDayAverage;
}

/// Kiểm tra UL cho một ngày.
List<UlFlag> checkUlDay(ReferencePack pack, DriSubject p, List<IntakeItem> day) =>
    _checkUl(pack, p, [day], UlFlagKind.daily);

/// Kiểm tra UL theo trung bình các ngày có ghi (tự lọc bỏ ngày rỗng).
List<UlFlag> checkUlAverage(ReferencePack pack, DriSubject p, List<List<IntakeItem>> loggedDays) => _checkUl(pack, p, [
  for (final d in loggedDays)
    if (d.isNotEmpty) d,
], UlFlagKind.sevenDayAverage);

/// Kiểm tra UL cho một ngày điển hình theo lịch uống.
List<UlFlag> checkUlSchedule(ReferencePack pack, DriSubject p, List<IntakeItem> scheduledDailyItems) =>
    _checkUl(pack, p, [scheduledDailyItems], UlFlagKind.schedule);

List<UlFlag> _checkUl(ReferencePack pack, DriSubject p, List<List<IntakeItem>> days, UlFlagKind kind) {
  if (days.isEmpty) return const [];
  driGroupDefFor(pack, p);
  final flags = <UlFlag>[];
  for (final def in pack.nutrients.values) {
    if (def.ulKey != null) continue;
    final ul = ulFor(pack, p, def.id);
    if (ul == null) continue;
    var total = 0.0;
    for (final d in days) {
      total += amountForUl(def, d);
    }
    final amount = total / days.length;
    if (exceedsLimit(amount, ul)) {
      flags.add(UlFlag(def.id, kind, amount, ul, def.ulScope, kind == UlFlagKind.sevenDayAverage ? days.length : null));
    }
  }
  sortUlFlags(flags);
  return flags;
}

/// Sắp xếp cờ UL theo % vượt giảm dần; cùng tỷ lệ thì daily trước sevenDayAverage.
void sortUlFlags(List<UlFlag> flags) {
  flags.sort((a, b) {
    final cmp = b.percentOver.compareTo(a.percentOver);
    if (cmp != 0) return cmp;
    final kCmp = a.kind.index.compareTo(b.kind.index);
    return kCmp != 0 ? kCmp : a.nutrientId.compareTo(b.nutrientId);
  });
}

double _round1(double v) => (v * 10).roundToDouble() / 10;
