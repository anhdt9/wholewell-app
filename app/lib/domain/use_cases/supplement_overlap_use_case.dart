/// Chất có trong nhiều sản phẩm đang có lịch uống (đặc tả overlap-and-food-preview): mỗi chất có trong từ 2 sản phẩm,
/// lượng theo lịch mỗi ngày của từng sản phẩm, tổng và giới hạn an toàn. Tính như `ScheduleSafetyUseCase` (cùng cách
/// gom dòng chất, cùng hàm giới hạn của engine) để hai chỗ ra cùng một số. Không giữ state.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../dose_lines.dart';
import '../fold_text.dart';
import '../timetable.dart' show activeOn;

/// Một sản phẩm góp vào chất trùng, ở ngày được chọn của chất: lượng theo lịch mỗi ngày (`perDay`, đơn vị của chất) và
/// phần tính vào giới hạn (`counted`, đơn vị của [NutrientOverlap.limitId]).
typedef OverlapProduct = ({int productId, String name, double perDay, double counted});

/// Một sản phẩm khác cũng có chất: lượng mỗi khẩu phần.
typedef OverlapOther = ({int productId, String name, double perServing});

/// Một chất của sản phẩm đang xem cũng có trong sản phẩm khác đang có lịch.
typedef ProductOverlap = ({String nutrientId, List<OverlapOther> others});

/// Phạm vi giới hạn hẹp của một chất (chỉ để ghi chữ ngắn cạnh giới hạn).
enum OverlapUlScope { total, supplement, synthetic, retinol, folicAcid }

/// Một chất có trong từ 2 sản phẩm đang có lịch.
class NutrientOverlap {
  const NutrientOverlap({
    required this.nutrientId,
    required this.limitId,
    required this.products,
    required this.total,
    required this.ul,
    required this.scope,
    required this.flag,
    required this.varies,
  });

  final String nutrientId;

  /// Chất mà [total], [ul] và phần tính vào giới hạn của từng sản phẩm tính theo, nên cũng là đơn vị của chúng: axit
  /// folic (µg) của folate (µg DFE), retinol của vitamin A; chất khác là chính nó (kiểm toán 24/12/2026, D06).
  final String limitId;

  /// Các sản phẩm, nhiều nhất trước (cùng lượng thì theo tên).
  final List<OverlapProduct> products;

  /// Tổng theo lịch mỗi ngày: phần tính vào giới hạn khi chất có giới hạn, còn lại là tổng lượng. Luôn bằng tổng
  /// `counted` của [products].
  final double total;

  /// Giới hạn an toàn theo hồ sơ; null khi chất không có giới hạn hoặc chưa có hồ sơ.
  final double? ul;

  final OverlapUlScope scope;

  /// Cờ vượt giới hạn theo lịch (cùng cờ với thẻ "Lịch này vượt giới hạn an toàn"); null khi không vượt.
  final UlFlag? flag;

  /// Tổng mỗi ngày khác nhau theo thứ trong tuần: số là của ngày nhiều nhất.
  final bool varies;

  bool get over => flag != null;

  /// Có sản phẩm mà phần tính vào giới hạn khác lượng của nó: axit folic trong folate, beta-caroten, vitamin E tổng hợp,
  /// canxi hay sắt chưa rõ dạng. Khi đó cộng các lượng không ra [total], nên màn ghi thêm phần tính vào giới hạn.
  bool get countedDiffers => products.any((p) => (p.counted - p.perDay).abs() > 1e-9 * p.perDay);
}

class SupplementOverlapUseCase {
  const SupplementOverlapUseCase(this.pack);

  final ReferencePack pack;

  /// Số ngày xét từ hôm nay (đủ mỗi thứ một lần).
  static const _days = 7;

  /// Các chất có trong từ 2 sản phẩm đang có lịch trong 7 ngày từ [today] ([schedules]: lịch chưa kết thúc, như
  /// `ScheduleRepository.watchFrom`). Sản phẩm không có trong [products] (đã lưu trữ) không tính. Thứ tự: chất đang
  /// vượt giới hạn, rồi chất có giới hạn, rồi chất không có giới hạn; trong mỗi nhóm theo tên tiếng Việt.
  List<NutrientOverlap> byNutrient({
    required Profile? profile,
    required List<Schedule> schedules,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
    required String today,
  }) {
    final names = {for (final s in products) s.product.id: s.product.name};
    // Mỗi ngày: các mục theo sản phẩm.
    final days = <Map<int, List<IntakeItem>>>[];
    var day = today;
    for (var i = 0; i < _days; i++, day = nextDay(day)) {
      final byProduct = <int, List<IntakeItem>>{};
      for (final s in activeOn(schedules, day)) {
        if (!names.containsKey(s.productId)) continue;
        final item = _item(s, names, ingredients);
        if (item != null) (byProduct[s.productId] ??= []).add(item);
      }
      days.add(byProduct);
    }
    final ids = <String>{
      for (final d in days)
        for (final items in d.values)
          for (final it in items)
            for (final e in [...it.nutrients.entries, ...?it.ulNutrients?.entries])
              if (e.value > 0 && pack.nutrients.containsKey(e.key) && !_isUlKeyOnly(e.key)) e.key,
    };
    final out = <NutrientOverlap>[];
    for (final id in ids) {
      final def = pack.nutrients[id]!;
      final ulDef = _ulDef(def);
      final totals = [
        for (final d in days) _counted(id, [for (final items in d.values) ...items]),
      ];
      // Ngày được chọn: tổng lớn nhất trong các ngày chất có trong từ 2 sản phẩm.
      int? pick;
      for (var i = 0; i < days.length; i++) {
        final count = days[i].values.where((items) => _sum(items, id) > 0 || _counted(id, items) > 0).length;
        if (count < 2) continue;
        if (pick == null || totals[i] > totals[pick]) pick = i;
      }
      if (pick == null) continue;
      final chosen = days[pick];
      final perProduct =
          <OverlapProduct>[
            for (final MapEntry(key: pid, value: items) in chosen.entries)
              // Dòng chỉ có phần tính vào giới hạn (hợp chất không đổi được ra lượng chất) vẫn hiện, vì tổng có tính nó.
              if ((_sum(items, id), _counted(id, items)) case (final a, final c) when a > 0 || c > 0)
                (productId: pid, name: names[pid]!, perDay: a, counted: c),
          ]..sort((a, b) {
            final c = b.perDay.compareTo(a.perDay);
            return c != 0 ? c : foldVietnamese(a.name).compareTo(foldVietnamese(b.name));
          });
      final flags = profile == null
          ? const <UlFlag>[]
          : checkUlSchedule(pack, profile, [for (final items in chosen.values) ...items]);
      out.add(
        NutrientOverlap(
          nutrientId: id,
          limitId: _hasLimit(ulDef) ? ulDef!.id : id,
          products: perProduct,
          total: totals[pick],
          ul: profile == null || ulDef == null ? null : ulFor(pack, profile, ulDef.id),
          scope: _scope(def, ulDef),
          flag: flags.where((f) => f.nutrientId == (ulDef?.id ?? id)).firstOrNull,
          varies: totals.toSet().length > 1,
        ),
      );
    }
    int group(NutrientOverlap o) => o.over ? 0 : (o.ul != null ? 1 : 2);
    out.sort((a, b) {
      final c = group(a).compareTo(group(b));
      return c != 0 ? c : foldVietnamese(_name(a.nutrientId)).compareTo(foldVietnamese(_name(b.nutrientId)));
    });
    return out;
  }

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
  /// [byNutrient].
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

  /// Mục của một lịch trong một ngày (cùng cách gom của `ScheduleSafetyUseCase`).
  IntakeItem? _item(Schedule s, Map<int, String> names, Map<int, List<ProductIngredient>> ingredients) {
    final ings = ingredients[s.productId];
    if (ings == null || ings.isEmpty) return null;
    final lines = [
      for (final l in doseLinesFromIngredients(pack, ings, s.servings))
        if (l.nutrientId != null) l,
    ];
    final item = itemFromLines(label: names[s.productId]!, source: IntakeSource.supplement, lines: lines);
    return item.hasAmounts ? item : null;
  }

  /// Lượng chất [id] của [items] để so với giới hạn (đơn vị của chất mang giới hạn); chất không có giới hạn thì là cả
  /// lượng.
  double _counted(String id, List<IntakeItem> items) {
    final ulDef = _ulDef(pack.nutrients[id]!);
    return _hasLimit(ulDef) ? amountForUl(ulDef!, items) : _sum(items, id);
  }

  static bool _hasLimit(NutrientDef? ulDef) => ulDef != null && ulDef.ul.isNotEmpty;

  static double _sum(List<IntakeItem> items, String id) {
    var s = 0.0;
    for (final it in items) {
      s += it.amount(id);
    }
    return s;
  }

  /// Chất mang giới hạn của [def] (vitamin A: retinol; folate: axit folic); null khi không có.
  NutrientDef? _ulDef(NutrientDef def) {
    final k = def.ulKey;
    return k == null ? def : pack.nutrients[k];
  }

  /// [id] chỉ là khóa giới hạn của chất khác (vd. retinol), không phải chất người dùng thấy.
  bool _isUlKeyOnly(String id) => pack.nutrients.values.any((d) => d.ulKey == id && d.id != id);

  OverlapUlScope _scope(NutrientDef def, NutrientDef? ulDef) {
    if (def.ulKey == 'retinol') return OverlapUlScope.retinol;
    if (def.id == 'folate') return OverlapUlScope.folicAcid;
    return switch ((ulDef ?? def).ulScope) {
      UlScope.total => OverlapUlScope.total,
      UlScope.supplement => OverlapUlScope.supplement,
      UlScope.synthetic => OverlapUlScope.synthetic,
    };
  }

  String _name(String id) => pack.nutrients[id]?.nameVi ?? id;
}
