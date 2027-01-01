/// Tổng các chất theo lịch uống (đặc tả tong-chat-theo-lich): mỗi chất tổng bao nhiêu một ngày, từ sản phẩm nào, giới hạn
/// an toàn. Dùng cho chủ máy và người nhà. Tính như `ScheduleSafetyUseCase` (cùng cách gom dòng chất, cùng hàm giới hạn
/// của engine) để số ở đây khớp cảnh báo lịch vượt giới hạn. Không giữ state.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';

import '../added_sugar.dart' show isAddedSugar;
import '../dose_lines.dart';
import '../fold_text.dart';
import '../nutrient_groups.dart' show convertLabelAmount, defaultNutrientGroups, isSupplementFreeName;
import '../omega3_purity.dart' show EpaDhaSum, isEpaOrDhaName, massInMg;
import '../timetable.dart' show activeOn;

/// Một sản phẩm góp vào một chất ở ngày được chọn của chất: lượng mỗi ngày (`perDay`, đơn vị của chất), phần tính vào
/// giới hạn (`counted`, đơn vị của [NutrientTotal.limitId]); `unknown`: nhãn có chất này nhưng có dòng không đổi được ra
/// lượng (hợp chất chưa rõ dạng), nên lượng thật nhiều hơn `perDay`.
typedef TotalProduct = ({int productId, String name, double perDay, double counted, bool unknown});

/// Một dòng của màn Tổng các chất theo lịch.
sealed class ScheduleTotal {
  const ScheduleTotal({required this.products, required this.varies});

  /// Khóa ổn định của dòng (giữ trạng thái mở khi số đổi).
  String get key;

  /// Các sản phẩm, nhiều nhất trước (cùng lượng thì theo tên).
  final List<TotalProduct> products;

  /// Tổng khác nhau giữa các ngày: số là của ngày nhiều nhất.
  final bool varies;

  /// Tổng lượng mỗi ngày. Luôn bằng tổng `perDay` của [products].
  double get amount => products.fold(0, (s, p) => s + p.perDay);

  /// Có sản phẩm chưa rõ lượng: [amount] là mức ít nhất.
  bool get atLeast => products.any((p) => p.unknown);
}

/// Chất của gói dữ liệu.
final class NutrientTotal extends ScheduleTotal {
  const NutrientTotal({
    required this.nutrientId,
    required this.limitId,
    required this.counted,
    required this.ul,
    required this.flag,
    required super.products,
    required super.varies,
  });

  final String nutrientId;

  /// Chất mà [counted], [ul] và phần tính vào giới hạn của từng sản phẩm tính theo, nên cũng là đơn vị của chúng: axit
  /// folic (µg) của folate (µg DFE), retinol của vitamin A; chất khác là chính nó (kiểm toán 24/12/2026, D06).
  final String limitId;

  /// Phần tính vào giới hạn mỗi ngày; chất không có giới hạn thì bằng [amount].
  final double counted;

  /// Giới hạn an toàn; null khi chất không có giới hạn hoặc không so giới hạn cho người này.
  final double? ul;

  /// Cờ vượt giới hạn theo lịch; null khi không vượt.
  final UlFlag? flag;

  @override
  String get key => nutrientId;

  bool get over => flag != null;

  /// Có sản phẩm mà phần tính vào giới hạn khác lượng của nó: axit folic trong folate, beta-caroten, vitamin E tổng hợp,
  /// canxi hay sắt chưa rõ dạng. Khi đó màn ghi thêm phần tính vào giới hạn.
  bool get countedDiffers => products.any((p) => (p.counted - p.perDay).abs() > 1e-9 * p.perDay);
}

/// Tổng EPA và DHA (mg); chuẩn Mỹ chưa có mức nào.
final class EpaDhaTotal extends ScheduleTotal {
  const EpaDhaTotal({required super.products, required super.varies});

  @override
  String get key => 'epaDha';
}

/// Chất ghi theo tên trên nhãn (creatine, inositol…), theo đơn vị trên nhãn.
final class FreeNameTotal extends ScheduleTotal {
  const FreeNameTotal({required this.name, required this.unit, required super.products, required super.varies});

  /// Tên như trên nhãn của dòng gặp đầu tiên.
  final String name;

  /// Đơn vị trên nhãn của dòng gặp đầu tiên (vd. `g`, `mg`, `ug`).
  final String unit;

  @override
  String get key => 'free:${foldVietnamese(name)}:$unit';
}

/// Các dòng của màn, đã xếp thứ tự.
class ScheduleTotals {
  const ScheduleTotals({
    required this.over,
    required this.nutrients,
    required this.noTarget,
    required this.hasSchedules,
  });

  static const empty = ScheduleTotals(over: [], nutrients: [], noTarget: [], hasSchedules: false);

  /// Chất vượt giới hạn an toàn, vượt nhiều nhất trước (như mọi cảnh báo).
  final List<NutrientTotal> over;

  /// Các chất còn lại theo thứ tự ở Hôm nay.
  final List<ScheduleTotal> nutrients;

  /// Chất không có mức khuyến nghị (bo, niken, vanadi, chất ghi theo tên trên nhãn), theo tên.
  final List<ScheduleTotal> noTarget;

  /// Có lịch chạy trong các ngày xét (phân biệt "chưa có giờ uống" với "sản phẩm chưa có thành phần").
  final bool hasSchedules;

  int get count => over.length + nutrients.length + noTarget.length;
  bool get isEmpty => count == 0;
  bool get varies => [...over, ...nutrients, ...noTarget].any((t) => t.varies);
}

/// Mỗi ngày (thứ tự trong các ngày xét): lượng theo sản phẩm.
typedef _Days = Map<int, Map<int, double>>;

void _addTo(_Days days, int day, int productId, double amount) =>
    (days[day] ??= {}).update(productId, (v) => v + amount, ifAbsent: () => amount);

/// Các dòng của một lịch (một lần uống), tính một lần cho mọi ngày.
class _DoseParts {
  _DoseParts(this.item, this.unknownIds, this.free, this.epaDhaMg);

  final IntakeItem item;

  /// Chất có trên nhãn mà có dòng không đổi được ra lượng.
  final Set<String> unknownIds;
  final List<({String name, double amount, String unit})> free;

  /// EPA + DHA của lần uống; null khi nhãn không có dòng nào.
  final double? epaDhaMg;
}

class _FreeRow {
  _FreeRow(this.name, this.unit);

  final String name;
  final String unit;
  final _Days days = {};
}

class ScheduleTotalsUseCase {
  const ScheduleTotalsUseCase(this.pack);

  final ReferencePack pack;

  /// Số ngày xét từ hôm nay (đủ mỗi thứ một lần), như cảnh báo lịch.
  static const _days = 7;

  /// Tổng theo [schedules] (lịch chưa kết thúc của một người) trong 7 ngày từ [today]. [subject]: tuổi, giới để lấy giới
  /// hạn; null thì không so giới hạn. Sản phẩm không có trong [products] (đã lưu trữ) không tính.
  ScheduleTotals call({
    required DriSubject? subject,
    required List<Schedule> schedules,
    required List<ProductSummary> products,
    required Map<int, List<ProductIngredient>> ingredients,
    required String today,
  }) {
    final names = {for (final s in products) s.product.id: s.product.name};
    final doses = <int, _DoseParts>{};
    final active = <List<Schedule>>[];
    var day = today;
    for (var i = 0; i < _days; i++, day = nextDay(day)) {
      active.add([
        for (final s in activeOn(schedules, day))
          if (names.containsKey(s.productId)) s,
      ]);
      for (final s in active.last) {
        doses[s.id] ??= _dose(s, names[s.productId]!, ingredients[s.productId] ?? const []);
      }
    }
    if (active.every((d) => d.isEmpty)) return ScheduleTotals.empty;

    final ids = <String>{
      for (final d in doses.values) ...[
        for (final e in [...d.item.nutrients.entries, ...?d.item.ulNutrients?.entries])
          if (e.value > 0 && pack.nutrients.containsKey(e.key)) _shownId(e.key),
        ...d.unknownIds,
      ],
    };
    final all = [for (final id in ids) _nutrient(id, subject, active, doses, names)];
    final flagOrder = [for (final t in all) ?t.flag];
    sortUlFlags(flagOrder);
    final over = [
      for (final t in all)
        if (t.over) t,
    ]..sort((a, b) => flagOrder.indexOf(a.flag!).compareTo(flagOrder.indexOf(b.flag!)));
    final order = _order();
    final rest = [
      for (final t in all)
        if (!t.over && _hasTarget(t.nutrientId)) t,
    ]..sort((a, b) => order[a.nutrientId]!.compareTo(order[b.nutrientId]!));
    final epaDha = _epaDha(active, doses, names);
    final omega3 = rest.indexWhere((t) => order[t.nutrientId]! > order['ala']!);
    final noTarget = <(String, ScheduleTotal)>[
      for (final t in all)
        if (!t.over && !_hasTarget(t.nutrientId)) (pack.nutrients[t.nutrientId]!.nameVi, t),
      for (final t in _freeNames(active, doses, names)) (t.name, t),
    ]..sort((a, b) => foldVietnamese(a.$1).compareTo(foldVietnamese(b.$1)));
    return ScheduleTotals(
      over: over,
      nutrients: [...rest.take(omega3 < 0 ? rest.length : omega3), ?epaDha, if (omega3 >= 0) ...rest.skip(omega3)],
      noTarget: [for (final (_, t) in noTarget) t],
      hasSchedules: true,
    );
  }

  /// Các chất của một lần uống [servings] khẩu phần, cùng phép tính và thứ tự với [call] (đặc tả so-vien-thuc-uong).
  List<ScheduleTotal> ofDose(List<ProductIngredient> ingredients, double servings) {
    const product = Product(1, '', CountUnit.tablet, 1);
    const day = '2026-01-05';
    final t = call(
      subject: null,
      schedules: [Schedule(1, product.id, 0, servings, day, null)],
      products: const [
        ProductSummary(
          product: product,
          validRemaining: 0,
          expiredRemaining: 0,
          nearestExpiryMonth: null,
          estimatedDaysLeft: null,
          isLowStock: false,
        ),
      ],
      ingredients: {product.id: ingredients},
      today: day,
    );
    return [...t.nutrients, ...t.noTarget];
  }

  _DoseParts _dose(Schedule s, String name, List<ProductIngredient> ingredients) {
    final lines = doseLinesFromIngredients(pack, ingredients, s.servings);
    // Cùng cách gom của `ScheduleSafetyUseCase`.
    final item = itemFromLines(
      label: name,
      source: IntakeSource.supplement,
      lines: [
        for (final l in lines)
          if (l.nutrientId != null) l,
      ],
    );
    final epaDha = EpaDhaSum();
    var hasEpaDha = false;
    final free = <({String name, double amount, String unit})>[];
    for (final l in lines) {
      final label = l.freeName?.trim() ?? '';
      if (l.nutrientId != null || label.isEmpty) continue;
      final (amount, unit) = (l.labelAmount, l.labelUnit?.trim() ?? '');
      if (isEpaOrDhaName(label)) {
        hasEpaDha |= epaDha.add(label, massInMg(amount, unit));
      } else if (amount != null && amount.isFinite && amount > 0 && unit.isNotEmpty && isSupplementFreeName(label)) {
        free.add((name: label, amount: amount, unit: unit));
      }
    }
    final mg = hasEpaDha ? epaDha.knownMg : 0.0;
    return _DoseParts(item, _unknownIds(ingredients, lines), free, mg > 0 ? mg : null);
  }

  /// Chất có trên nhãn mà có dòng không ra được lượng: hợp chất chưa rõ dạng (chỉ có phần tính giới hạn), dòng thiếu
  /// lượng hay đơn vị lạ. Dòng ghi 0 không tính.
  Set<String> _unknownIds(List<ProductIngredient> ingredients, List<IntakeLine> lines) => {
    for (final i in ingredients)
      if (i.nutrientId case final id?
          when !isAddedSugar(id) &&
              pack.nutrients.containsKey(id) &&
              (i.labelAmount == null || !LabelUnit.values.any((u) => u.name == i.labelUnit)))
        _shownId(id),
    for (final l in lines)
      if (l.nutrientId case final id?
          when pack.nutrients.containsKey(id) &&
              (l.labelAmount ?? 0) > 0 &&
              !((l.amounts[_shownId(id)] ?? 0) > 0) &&
              !((l.amounts[id] ?? 0) > 0))
        _shownId(id),
  };

  NutrientTotal _nutrient(
    String id,
    DriSubject? subject,
    List<List<Schedule>> active,
    Map<int, _DoseParts> doses,
    Map<int, String> names,
  ) {
    final ulDef = _ulDef(pack.nutrients[id]!);
    final hasLimit = ulDef != null && ulDef.ul.isNotEmpty;
    double countedOf(Iterable<IntakeItem> items) => hasLimit ? amountForUl(ulDef, items) : _sum(items, id);
    List<IntakeItem> itemsOf(List<Schedule> day) => [for (final s in day) doses[s.id]!.item];
    // Ngày nhiều nhất: theo phần tính vào giới hạn (để khớp cảnh báo), bằng nhau thì theo lượng của chất.
    final totals = [for (final d in active) (counted: countedOf(itemsOf(d)), amount: _sum(itemsOf(d), id))];
    var pick = 0;
    for (var i = 1; i < totals.length; i++) {
      final (a, b) = (totals[i], totals[pick]);
      if (a.counted > b.counted || (a.counted == b.counted && a.amount > b.amount)) pick = i;
    }
    // Mọi ngày bằng 0 mà nhãn có chất này: lấy ngày đầu tiên có sản phẩm đó.
    bool has(Schedule s) =>
        _sum([doses[s.id]!.item], id) > 0 || countedOf([doses[s.id]!.item]) > 0 || doses[s.id]!.unknownIds.contains(id);
    if (!active[pick].any(has)) pick = active.indexWhere((d) => d.any(has));
    final byProduct = <int, List<Schedule>>{};
    for (final s in active[pick]) {
      if (has(s)) (byProduct[s.productId] ??= []).add(s);
    }
    final flags = subject == null || !hasLimit
        ? const <UlFlag>[]
        : checkUlSchedule(pack, subject, itemsOf(active[pick]));
    return NutrientTotal(
      nutrientId: id,
      limitId: hasLimit ? ulDef.id : id,
      counted: totals[pick].counted,
      ul: subject == null || !hasLimit ? null : ulFor(pack, subject, ulDef.id),
      flag: hasLimit ? flags.where((f) => f.nutrientId == ulDef.id).firstOrNull : null,
      varies: totals.toSet().length > 1,
      products: _sorted([
        for (final MapEntry(key: pid, value: list) in byProduct.entries)
          (
            productId: pid,
            name: names[pid]!,
            perDay: _sum(itemsOf(list), id),
            counted: countedOf(itemsOf(list)),
            unknown: list.any((s) => doses[s.id]!.unknownIds.contains(id)),
          ),
      ]),
    );
  }

  EpaDhaTotal? _epaDha(List<List<Schedule>> active, Map<int, _DoseParts> doses, Map<int, String> names) {
    final _Days days = {};
    for (final (i, day) in active.indexed) {
      for (final s in day) {
        final mg = doses[s.id]!.epaDhaMg;
        if (mg != null) _addTo(days, i, s.productId, mg);
      }
    }
    if (days.isEmpty) return null;
    final (products, varies) = _maxDay(days, names);
    return EpaDhaTotal(products: products, varies: varies);
  }

  /// Chất ghi theo tên: cùng tên (không phân biệt hoa thường, dấu) và đơn vị đổi được cho nhau thì cộng; không đổi được
  /// thì để riêng.
  List<FreeNameTotal> _freeNames(List<List<Schedule>> active, Map<int, _DoseParts> doses, Map<int, String> names) {
    final rows = <String, List<_FreeRow>>{};
    for (final (i, day) in active.indexed) {
      for (final s in day) {
        for (final f in doses[s.id]!.free) {
          final same = rows[foldVietnamese(f.name)] ??= [];
          var row = same.where((r) => convertLabelAmount(1, f.unit, r.unit) != null).firstOrNull;
          if (row == null) same.add(row = _FreeRow(f.name, f.unit));
          _addTo(row.days, i, s.productId, convertLabelAmount(f.amount, f.unit, row.unit)!);
        }
      }
    }
    return [
      for (final r in rows.values.expand((l) => l))
        if (_maxDay(r.days, names) case (final products, final varies))
          FreeNameTotal(name: r.name, unit: r.unit, products: products, varies: varies),
    ];
  }

  /// Ngày nhiều nhất của [days] (ngày không có mục nào là 0).
  (List<TotalProduct>, bool varies) _maxDay(_Days days, Map<int, String> names) {
    double total(Map<int, double>? d) => d == null ? 0 : d.values.fold(0, (s, v) => s + v);
    final totals = [for (var i = 0; i < _days; i++) total(days[i])];
    var pick = 0;
    for (var i = 1; i < _days; i++) {
      if (totals[i] > totals[pick]) pick = i;
    }
    return (
      _sorted([
        for (final MapEntry(key: pid, value: v) in (days[pick] ?? const <int, double>{}).entries)
          (productId: pid, name: names[pid]!, perDay: v, counted: v, unknown: false),
      ]),
      totals.toSet().length > 1,
    );
  }

  static List<TotalProduct> _sorted(List<TotalProduct> list) => list
    ..sort((a, b) {
      final c = b.perDay.compareTo(a.perDay);
      return c != 0 ? c : foldVietnamese(a.name).compareTo(foldVietnamese(b.name));
    });

  static double _sum(Iterable<IntakeItem> items, String id) {
    var s = 0.0;
    for (final it in items) {
      s += it.amount(id);
    }
    return s;
  }

  /// Chất người dùng thấy của khóa [id]: retinol là vitamin A, axit folic là folate.
  String _shownId(String id) {
    for (final d in pack.nutrients.values) {
      if (d.ulKey == id && d.id != id) return d.id;
    }
    return id;
  }

  /// Chất mang giới hạn của [def] (vitamin A: retinol; folate: axit folic); null khi không có.
  NutrientDef? _ulDef(NutrientDef def) {
    final k = def.ulKey;
    return k == null ? def : pack.nutrients[k];
  }

  bool _hasTarget(String id) => pack.nutrients[id]!.target.isNotEmpty;

  /// Thứ tự như danh sách vi chất ở Hôm nay: các nhóm hay dùng, chất còn lại theo gói; đạm, chất xơ, natri… ở cuối.
  Map<String, int> _order() {
    final grouped = [for (final g in defaultNutrientGroups) ...g.nutrientIds];
    final rest = [
      for (final d in pack.nutrients.values)
        if (!grouped.contains(d.id)) d,
    ];
    bool last(NutrientDef d) => d.group == 'macro' || d.id == 'sodium';
    final ids = [
      ...grouped,
      for (final d in rest)
        if (!last(d)) d.id,
      for (final d in rest)
        if (last(d)) d.id,
    ];
    return {for (final (i, id) in ids.indexed) id: i};
  }
}
