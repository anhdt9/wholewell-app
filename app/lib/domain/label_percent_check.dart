/// Kiểm số đọc được trên nhãn với số % in cạnh nó (đặc tả label-reading-accuracy, mục 4).
///
/// Số % trên nhãn là lượng chia cho Daily Value của FDA (21 CFR 101.9(c)(8)(iv), (c)(9)). OCR hay đọc mất dấu thập
/// phân hay một chữ số ("19 mg 158%" thay cho 1,9 mg): lượng mà % ngụ ý lệch hẳn lượng đọc được. Daily Value chỉ dùng
/// ở đây, không hiện cho người dùng, không so với mức khuyến nghị. App không tạo số mới: chỉ chọn giữa các cách đọc của
/// cùng chữ số trên nhãn (`LabelPercentCheck.pickReading`), dòng vẫn cần kiểm.
library;

import 'dart:math' as math;

import 'package:health_engine/health_engine.dart';

abstract final class LabelPercentCheck {
  /// Số % để hiện và lượng (theo [unit] của dòng) mà nó ngụ ý, khi [amount] lệch so với mọi cách đọc trong
  /// [percents] (xem `ParsedIngredientLine.labelPercents`). Null khi khớp với một cách đọc, hay không kiểm được.
  static ({double percent, double implied})? check(
    ReferencePack pack, {
    required String? nutrientId,
    String form = NutrientForm.unknown,
    required double? amount,
    required LabelUnit? unit,
    required List<double> percents,
  }) {
    if (percents.isEmpty) return null;
    double? first;
    for (final p in percents) {
      final implied = impliedIfMismatch(
        pack,
        nutrientId: nutrientId,
        form: form,
        amount: amount,
        unit: unit,
        percent: p,
      );
      if (implied == null) return null;
      first ??= implied;
    }
    return (percent: percents.first, implied: first!);
  }

  /// Khi [amount] lệch số % ([check]) mà đúng một cách đọc trong [alternatives] (cùng chữ số trên nhãn, xem
  /// `ParsedIngredientLine.altAmounts`) khớp chặt với một số % ([agrees]): cách đọc đó và số % nó khớp. Không cách nào
  /// khớp, hay nhiều cách khớp, thì null.
  static ({double amount, double percent})? pickReading(
    ReferencePack pack, {
    required String? nutrientId,
    String form = NutrientForm.unknown,
    required double? amount,
    required LabelUnit? unit,
    required List<double> percents,
    required List<double> alternatives,
  }) {
    if (alternatives.isEmpty) return null;
    if (check(pack, nutrientId: nutrientId, form: form, amount: amount, unit: unit, percents: percents) == null) {
      return null;
    }
    final hits = <double, double>{};
    for (final a in alternatives) {
      for (final p in percents) {
        if (_agrees(pack, nutrientId: nutrientId, form: form, amount: a, unit: unit, percents: [p])) {
          hits[a] = p;
          break;
        }
      }
    }
    if (hits.length != 1) return null;
    return (amount: hits.keys.single, percent: hits.values.single);
  }

  /// Lượng đọc được khớp chặt với một cách đọc số % trên nhãn theo một bảng Daily Value cùng loại đơn vị: chỉ lệch
  /// trong khoảng do làm tròn số % (nửa đơn vị %) cộng 10%. Bằng chứng lượng thuộc đúng chất này và đọc đúng số (bỏ dấu
  /// "số mơ hồ", "hàng không chắc"). Chặt hơn [check] vì hai chất khác nhau có Daily Value gần nhau (sắt 18 mg, kẽm 11
  /// mg): khớp trong 3 lần không đủ để biết lượng là của chất này.
  ///
  /// Một cách đọc khác của cùng chữ số trong [alternatives] cũng khớp ("Iron 14 mg 70": 14 mg khớp 70%, 1,4 mg khớp 7%
  /// khi OCR đọc dấu % thành 0) thì không biết cách nào đúng: không khớp ([readingsCompete]).
  static bool agrees(
    ReferencePack pack, {
    required String? nutrientId,
    String form = NutrientForm.unknown,
    required double? amount,
    required LabelUnit? unit,
    required List<double> percents,
    List<double> alternatives = const [],
  }) =>
      _agrees(pack, nutrientId: nutrientId, form: form, amount: amount, unit: unit, percents: percents) &&
      !readingsCompete(
        pack,
        nutrientId: nutrientId,
        form: form,
        amount: amount,
        unit: unit,
        percents: percents,
        alternatives: alternatives,
      );

  /// [amount] không lệch số % ([check]) và một cách đọc khác của cùng chữ số ([alternatives], xem
  /// `ParsedIngredientLine.altAmounts`) khớp chặt một cách đọc số % ([agrees]): số có thể thiếu dấu thập phân, dòng cần
  /// kiểm. Lượng lệch số % thì [pickReading] chọn cách đọc.
  static bool readingsCompete(
    ReferencePack pack, {
    required String? nutrientId,
    String form = NutrientForm.unknown,
    required double? amount,
    required LabelUnit? unit,
    required List<double> percents,
    required List<double> alternatives,
  }) {
    if (alternatives.isEmpty || amount == null || percents.isEmpty) return false;
    if (check(pack, nutrientId: nutrientId, form: form, amount: amount, unit: unit, percents: percents) != null) {
      return false;
    }
    return alternatives.any(
      (a) =>
          (a - amount).abs() > 1e-9 * amount &&
          _agrees(pack, nutrientId: nutrientId, form: form, amount: a, unit: unit, percents: percents),
    );
  }

  static bool _agrees(
    ReferencePack pack, {
    required String? nutrientId,
    String form = NutrientForm.unknown,
    required double? amount,
    required LabelUnit? unit,
    required List<double> percents,
  }) {
    if (nutrientId == null || amount == null || unit == null || amount <= 0) return false;
    final dvs = pack.labelDailyValues[nutrientId == 'folicAcid' ? 'folate' : nutrientId] ?? const [];
    final base = amount * _toBase(unit) * _dvShare(pack, form);
    for (final p in percents) {
      if (p <= 0) continue;
      final tolerance = 0.5 / p + 0.1;
      for (final dv in dvs) {
        if (_family(dv.unit) != _family(unit)) continue;
        final implied = p / 100 * dv.amount * _toBase(dv.unit);
        if ((base - implied).abs() <= tolerance * implied) return true;
      }
    }
    return false;
  }

  /// Lượng (theo [unit] của dòng) mà [percent] ngụ ý, khi [amount] lệch từ hệ số của gói trở lên so với lượng ngụ ý
  /// theo mọi bảng Daily Value cùng loại đơn vị. Null khi khớp với một bảng, hay không kiểm được (chất không có Daily
  /// Value, đơn vị khác loại, thiếu số).
  static double? impliedIfMismatch(
    ReferencePack pack, {
    required String? nutrientId,
    String form = NutrientForm.unknown,
    required double? amount,
    required LabelUnit? unit,
    required double? percent,
  }) {
    if (nutrientId == null || amount == null || unit == null || percent == null) return null;
    if (amount <= 0 || percent <= 0 || !amount.isFinite || !percent.isFinite) return null;
    final dvs = pack.labelDailyValues[nutrientId == 'folicAcid' ? 'folate' : nutrientId];
    if (dvs == null) return null;
    final family = _family(unit);
    final comparable = [
      for (final dv in dvs)
        if (_family(dv.unit) == family) dv,
    ];
    if (comparable.isEmpty) return null;
    final base = amount * _toBase(unit) * _dvShare(pack, form);
    double impliedBase(LabelDailyValue dv) => percent / 100 * dv.amount * _toBase(dv.unit);
    final factor = pack.labelDvMismatchFactor;
    final matchesOne = comparable.any((dv) {
      final i = impliedBase(dv);
      return math.max(base / i, i / base) < factor;
    });
    if (matchesOne) return null;
    // Số gợi ý theo bảng hiện hành nếu cùng loại đơn vị, không thì theo bảng đầu tiên.
    final shown = comparable.firstWhere((dv) => dv.edition == '2016', orElse: () => comparable.first);
    return impliedBase(shown) / _toBase(unit) / _dvShare(pack, form);
  }

  /// Phần của khối lượng trên nhãn để so với Daily Value: beta-caroten ghi theo khối lượng đổi sang µg vitamin A trước.
  static double _dvShare(ReferencePack pack, String form) =>
      form == NutrientForm.betaCaroteneMass ? UnitConverter(pack).vitABetaCaroteneSupplementUgToUgRae(1) : 1;

  /// IU không đổi được sang khối lượng nếu không biết dạng: chỉ so với Daily Value ghi bằng IU.
  static String _family(LabelUnit u) => u == LabelUnit.iu ? 'iu' : 'mass';

  static double _toBase(LabelUnit u) => switch (u) {
    LabelUnit.g => 1e6,
    LabelUnit.mg || LabelUnit.mgNe => 1e3,
    LabelUnit.ug || LabelUnit.ugRae || LabelUnit.ugDfe || LabelUnit.iu => 1,
  };
}
