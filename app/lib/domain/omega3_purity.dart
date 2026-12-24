/// Độ tinh khiết dầu cá (đặc tả omega3-purity, chủ dự án duyệt 07/12/2026, phương án A): EPA + DHA chiếm bao nhiêu
/// phần trăm tổng lượng dầu trên nhãn. Chỉ là phép chia số trên nhãn, **không đánh giá** (không mốc, không "nên chọn"):
/// nguồn của cách tính là hướng dẫn cá nhân, không phải chuẩn của cơ quan nào.
///
/// Mẫu số theo cách tính đó: số **lớn hơn** giữa dòng "Fish Oil" (dầu cá) và "Total Fat" (tổng chất béo).
library;

import 'dart:math' as math;

import 'package:journal_db/models.dart';

import 'fold_text.dart';

/// Vì sao không tính được.
enum Omega3PurityIssue {
  /// Nhãn không có dòng dầu cá hay tổng chất béo.
  noOil,

  /// Có dòng cần dùng nhưng đơn vị không đổi được về mg (hoặc không có lượng).
  unknownUnit,

  /// EPA + DHA lớn hơn lượng dầu: số trên nhãn chưa khớp.
  mismatch,
}

/// Dòng làm mẫu số.
enum Omega3OilSource { fishOil, totalFat }

/// Kết quả cho một sản phẩm có dòng EPA hoặc DHA.
sealed class Omega3PurityResult {
  const Omega3PurityResult({required this.hasEpa, required this.hasDha});

  /// Nhãn có dòng EPA, dòng DHA (dòng ghi chung "EPA + DHA" tính cả hai).
  final bool hasEpa;
  final bool hasDha;
}

/// Tính được: [epaDhaMg] trong [oilMg] (mg mỗi khẩu phần).
final class Omega3Purity extends Omega3PurityResult {
  const Omega3Purity({
    required this.epaDhaMg,
    required this.oilMg,
    required this.oilSource,
    required super.hasEpa,
    required super.hasDha,
  });

  final double epaDhaMg;
  final double oilMg;
  final Omega3OilSource oilSource;

  double get ratio => epaDhaMg / oilMg;

  /// Phần trăm làm tròn số nguyên.
  int get percent => (ratio * 100).round();
}

/// Không tính được, kèm lý do.
final class Omega3PurityUnavailable extends Omega3PurityResult {
  const Omega3PurityUnavailable(this.issue, {required super.hasEpa, required super.hasDha});

  final Omega3PurityIssue issue;
}

final _epaName = RegExp(r'(^|[^a-z])epa([^a-z]|$)|eicosapentaenoic');
final _dhaName = RegExp(r'(^|[^a-z])dha([^a-z]|$)|docosahexaenoic');
final _fishOil = RegExp(r'fish oil|dau ca');
final _totalFat = RegExp(r'total fat|tong chat beo|chat beo tong|^chat beo$|^fat$');

/// Tên dòng là EPA hay DHA (kể cả dòng ghi chung "EPA + DHA"), viết tiếng Anh hay tiếng Việt.
bool isEpaOrDhaName(String name) {
  final folded = foldVietnamese(name);
  return _epaName.hasMatch(folded) || _dhaName.hasMatch(folded);
}

/// Lượng [amount] theo đơn vị khối lượng [unit] (g, mg, µg) đổi ra mg; null khi không có lượng hay đơn vị lạ.
double? massInMg(double? amount, String? unit) {
  if (amount == null || !amount.isFinite || amount < 0) return null;
  return switch (foldVietnamese(unit ?? '')) {
    'mg' => amount,
    'g' => amount * 1000,
    'ug' || 'µg' || 'mcg' => amount / 1000,
    _ => null,
  };
}

/// Lượng mg của [line] theo số trên nhãn; null khi không có lượng hay đơn vị lạ.
///
/// Dòng tên tự do (EPA, DHA, dầu cá…) chỉ lưu số **đúng như trên nhãn** (`labelAmount`, `labelUnit`), còn
/// `amountPerServing` để trống (chỉ chất có trong gói mới quy đổi). Mọi dòng cùng lấy theo khẩu phần trên nhãn nên tỷ lệ
/// không đổi; dữ liệu thiếu số nhãn thì mới dùng `amountPerServing`.
double? _mg(ProductIngredient line) {
  final fromLabel = line.labelAmount != null && line.labelUnit != null;
  return fromLabel ? massInMg(line.labelAmount, line.labelUnit) : massInMg(line.amountPerServing, line.unit);
}

/// Lượng (mg) của các dòng cùng loại.
class _MassSum {
  double sum = 0;
  double largest = 0;
  int count = 0;

  /// Có dòng không đổi được về mg.
  bool unknown = false;

  bool get known => count > 0 && !unknown;

  void add(double? mg) {
    count++;
    if (mg == null) {
      unknown = true;
      return;
    }
    sum += mg;
    if (mg > largest) largest = mg;
  }
}

/// Lượng EPA + DHA (mg) của các dòng trên **một** nhãn. Dòng chỉ ghi EPA, chỉ ghi DHA và dòng có cả hai tên ("Total EPA +
/// DHA") giữ riêng để không cộng dòng tổng với phần nằm trong nó.
class EpaDhaSum {
  final _epa = _MassSum();
  final _dha = _MassSum();
  final _both = _MassSum();

  bool hasEpa = false;
  bool hasDha = false;

  /// Thêm dòng tên [name] có lượng [mg] (null khi không có lượng hay đơn vị lạ); false khi không phải dòng EPA hay DHA.
  bool add(String name, double? mg) {
    final folded = foldVietnamese(name);
    final isEpa = _epaName.hasMatch(folded);
    final isDha = _dhaName.hasMatch(folded);
    if (!isEpa && !isDha) return false;
    hasEpa |= isEpa;
    hasDha |= isDha;
    (isEpa && isDha ? _both : (isEpa ? _epa : _dha)).add(mg);
    return true;
  }

  /// Đủ dòng EPA và dòng DHA riêng thì cộng hai dòng đó; thiếu một trong hai thì dùng dòng có cả hai tên, không có dòng
  /// đó thì tính phần có (đặc tả omega3-purity, sửa 17/12/2026). Dòng có cả hai tên không bao giờ nhỏ hơn dòng riêng:
  /// nhỏ hơn thì nó không phải dòng tổng (vd. "omega-3 khác, không gồm EPA, DHA"). Null khi phần cần dùng không đổi được
  /// ra mg.
  double? get mg {
    if (_epa.known && _dha.known) return _epa.sum + _dha.sum;
    if (_both.known) return _largestKnown;
    return _epa.unknown || _dha.unknown || _both.unknown ? null : _epa.sum + _dha.sum;
  }

  /// Như [mg], nhưng dòng không đổi được ra mg thì bỏ qua thay vì không tính được.
  double get knownMg => mg ?? _largestKnown;

  double get _largestKnown => math.max(_both.largest, _epa.sum + _dha.sum);
}

/// Độ tinh khiết của sản phẩm có các dòng thành phần [lines]; null khi không có dòng EPA hay DHA nào (không hiện thẻ).
Omega3PurityResult? omega3Purity(List<ProductIngredient> lines) {
  final sum = EpaDhaSum();
  double? fishOil;
  double? totalFat;
  for (final line in lines) {
    final name = line.freeName;
    if (name == null || line.nutrientId != null) continue;
    if (sum.add(name, _mg(line))) continue;
    final folded = foldVietnamese(name);
    final isFishOil = _fishOil.hasMatch(folded);
    final isTotalFat = !isFishOil && _totalFat.hasMatch(folded);
    if (!isFishOil && !isTotalFat) continue;
    final mg = _mg(line);
    if (mg == null) continue;
    if (isFishOil) {
      fishOil = fishOil == null || mg > fishOil ? mg : fishOil;
    } else {
      totalFat = totalFat == null || mg > totalFat ? mg : totalFat;
    }
  }
  final hasEpa = sum.hasEpa;
  final hasDha = sum.hasDha;
  if (!hasEpa && !hasDha) return null;
  final epaDha = sum.mg;
  if (epaDha == null) return Omega3PurityUnavailable(Omega3PurityIssue.unknownUnit, hasEpa: hasEpa, hasDha: hasDha);
  // Mẫu số: số lớn hơn giữa dầu cá và tổng chất béo (bằng nhau thì ghi là dầu cá).
  final (oil, source) = switch ((fishOil, totalFat)) {
    (final double f, final double t) when t > f => (t, Omega3OilSource.totalFat),
    (final double f, _) => (f, Omega3OilSource.fishOil),
    (null, final double t) => (t, Omega3OilSource.totalFat),
    (null, null) => (0.0, Omega3OilSource.fishOil),
  };
  if (oil <= 0) return Omega3PurityUnavailable(Omega3PurityIssue.noOil, hasEpa: hasEpa, hasDha: hasDha);
  if (epaDha > oil) return Omega3PurityUnavailable(Omega3PurityIssue.mismatch, hasEpa: hasEpa, hasDha: hasDha);
  return Omega3Purity(epaDhaMg: epaDha, oilMg: oil, oilSource: source, hasEpa: hasEpa, hasDha: hasDha);
}
