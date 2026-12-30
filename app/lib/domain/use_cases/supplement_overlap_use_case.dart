/// Chất của một sản phẩm cũng có trong sản phẩm khác đang có lịch uống (đặc tả overlap-and-food-preview, mục "Cũng có
/// trong sản phẩm khác" ở Chi tiết sản phẩm). Tổng theo lịch của từng chất ở `ScheduleTotalsUseCase`. Không giữ state.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../dose_lines.dart';
import '../fold_text.dart';
import '../timetable.dart' show activeOn;

/// Một sản phẩm khác cũng có chất: lượng mỗi khẩu phần.
typedef OverlapOther = ({int productId, String name, double perServing});

/// Một chất của sản phẩm đang xem cũng có trong sản phẩm khác đang có lịch.
typedef ProductOverlap = ({String nutrientId, List<OverlapOther> others});

class SupplementOverlapUseCase {
  const SupplementOverlapUseCase(this.pack);

  final ReferencePack pack;

  /// Số ngày xét từ hôm nay (đủ mỗi thứ một lần).
  static const _days = 7;

  /// Các chất của sản phẩm [productId] cũng có trong sản phẩm khác đang có lịch trong 7 ngày từ [today]; rỗng khi
  /// sản phẩm này không có lịch. Chất có giới hạn an toàn đứng trước, rồi theo tên.
  List<ProductOverlap> forProduct({
    required int productId,
    required Profile? profile,
    required List<Schedule> schedules,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
    required String today,
  }) {
    final scheduled = <int>{};
    var day = today;
    for (var i = 0; i < _days; i++, day = nextDay(day)) {
      for (final s in activeOn(schedules, day)) {
        scheduled.add(s.productId);
      }
    }
    if (!scheduled.contains(productId)) return const [];
    final names = {for (final s in products) s.product.id: s.product.name};
    final own = _perServing(ingredients[productId]);
    final out = <ProductOverlap>[];
    for (final id in own.keys) {
      final others = <OverlapOther>[
        for (final pid in scheduled)
          if (pid != productId && names.containsKey(pid))
            if (_perServing(ingredients[pid])[id] case final a? when a > 0)
              (productId: pid, name: names[pid]!, perServing: a),
      ]..sort((a, b) => foldVietnamese(a.name).compareTo(foldVietnamese(b.name)));
      if (others.isNotEmpty) out.add((nutrientId: id, others: others));
    }
    bool hasUl(String id) {
      final ulDef = _ulDef(pack.nutrients[id]!);
      return profile != null && ulDef != null && ulFor(pack, profile, ulDef.id) != null;
    }

    out.sort((a, b) {
      final ua = hasUl(a.nutrientId) ? 0 : 1;
      final ub = hasUl(b.nutrientId) ? 0 : 1;
      final c = ua.compareTo(ub);
      return c != 0 ? c : foldVietnamese(_name(a.nutrientId)).compareTo(foldVietnamese(_name(b.nutrientId)));
    });
    return out;
  }

  /// Lượng mỗi khẩu phần theo chất (đã đổi đơn vị), chỉ chất người dùng thấy: dòng ghi "axit folic" tính vào folate, như
  /// tổng theo lịch.
  Map<String, double> _perServing(List<ProductIngredient>? ings) {
    if (ings == null || ings.isEmpty) return const {};
    final out = <String, double>{};
    for (final l in doseLinesFromIngredients(pack, ings, 1)) {
      if (l.nutrientId == null) continue;
      for (final MapEntry(key: id, value: a) in l.amounts.entries) {
        if (a > 0 && pack.nutrients.containsKey(id) && !_isUlKeyOnly(id)) out[id] = (out[id] ?? 0) + a;
      }
    }
    return out;
  }

  /// Chất mang giới hạn của [def] (vitamin A: retinol; folate: axit folic); null khi không có.
  NutrientDef? _ulDef(NutrientDef def) {
    final k = def.ulKey;
    return k == null ? def : pack.nutrients[k];
  }

  /// [id] chỉ là khóa giới hạn của chất khác (vd. retinol), không phải chất người dùng thấy.
  bool _isUlKeyOnly(String id) => pack.nutrients.values.any((d) => d.ulKey == id && d.id != id);

  String _name(String id) => pack.nutrients[id]?.nameVi ?? id;
}
