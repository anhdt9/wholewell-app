/// Vi chất theo nhóm ở Hôm nay (đặc tả nutrient-groups, chủ dự án duyệt 07/12/2026).
///
/// Danh sách nhóm hay dùng nằm ở **một nơi** ([nutrientGroups]): thêm hay bớt nhóm chỉ sửa danh sách đó, màn không
/// đổi. Nhóm chỉ đổi cách hiện: tổng, mức khuyến nghị, giới hạn an toàn vẫn do engine tính riêng cho từng chất.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'omega3_purity.dart' show isEpaOrDhaName, massInMg;

/// Dòng tên tự do (chất chưa có trong gói dữ liệu, không có mức tham chiếu) gom vào một nhóm.
enum FreeNutrientLine {
  /// Tổng EPA và DHA trên nhãn bổ sung.
  epaDha,
}

/// Một nhóm: tên, các chất theo thứ tự hiện, các dòng tên tự do.
class NutrientGroupDef {
  const NutrientGroupDef({
    required this.id,
    required this.titleVi,
    required this.nutrientIds,
    this.freeLines = const [],
  });

  final String id;
  final String titleVi;

  /// Chất trong nhóm, theo thứ tự hiện. Chất không có dòng riêng trong báo cáo ngày (retinol, axit folic: engine so
  /// giới hạn của chúng qua vitamin A, folate) thì bỏ qua.
  final List<String> nutrientIds;
  final List<FreeNutrientLine> freeLines;

  /// Nhóm nhiều dòng: mở ra từng chất. Nhóm một chất mở ra từng nguồn (món ăn, từng sản phẩm).
  bool get isMulti => nutrientIds.length > 1 || freeLines.isNotEmpty;
}

/// Bảy nhóm mặc định, theo thứ tự chủ dự án chọn (07/12/2026).
const defaultNutrientGroups = <NutrientGroupDef>[
  NutrientGroupDef(id: 'magnesium', titleVi: 'Magie', nutrientIds: ['magnesium']),
  NutrientGroupDef(id: 'calcium', titleVi: 'Canxi', nutrientIds: ['calcium']),
  NutrientGroupDef(id: 'vitD', titleVi: 'Vitamin D3', nutrientIds: ['vitD']),
  // Mọi vitamin ngoài C và D, nhóm B trước (chủ dự án xác nhận 07/12/2026).
  NutrientGroupDef(
    id: 'multivitamin',
    titleVi: 'Vitamin tổng hợp',
    nutrientIds: [
      'thiamin',
      'riboflavin',
      'niacin',
      'pantothenic',
      'vitB6',
      'biotin',
      'folate',
      'folicAcid',
      'vitB12',
      'choline',
      'vitA',
      'retinol',
      'vitE',
      'vitK',
    ],
  ),
  NutrientGroupDef(id: 'vitC', titleVi: 'Vitamin C', nutrientIds: ['vitC']),
  NutrientGroupDef(id: 'zinc', titleVi: 'Kẽm', nutrientIds: ['zinc']),
  NutrientGroupDef(id: 'omega3', titleVi: 'Omega-3', nutrientIds: ['ala'], freeLines: [FreeNutrientLine.epaDha]),
];

/// Nhóm hiện ở Hôm nay: [defaultNutrientGroups] bỏ nhóm có id trong [hidden], thêm [extra] ở cuối. Hai tham số chừa
/// cho màn tự chỉnh nhóm sau này (lần này chưa có màn).
List<NutrientGroupDef> nutrientGroups({Set<String> hidden = const {}, List<NutrientGroupDef> extra = const []}) => [
  for (final g in defaultNutrientGroups)
    if (!hidden.contains(g.id)) g,
  ...extra,
];

/// Chất hiện ở thẻ Đường và muối thay vì trong danh sách (khi không lọc).
const sugarSaltCardNutrients = {'sodium'};

/// Bộ lọc danh sách vi chất (như trước khi có nhóm).
enum NutrientListFilter { all, withSupplement, underTarget, overLimit }

/// Một chất trong danh sách: số của engine và cách hiện.
class NutrientEntry {
  const NutrientEntry({required this.status, required this.overLimit, required this.noFoodData});

  final NutrientStatus status;

  /// Vượt giới hạn an toàn trong ngày (theo chất mang giới hạn, vd. retinol của vitamin A).
  final bool overLimit;

  /// Thư viện món hầu như không có số liệu chất này và tổng bằng 0: hiện "Chưa có số liệu từ món ăn".
  final bool noFoodData;

  String get nutrientId => status.nutrientId;
  double? get _target => status.target?.value;

  /// Đủ mức khuyến nghị, không vượt giới hạn.
  bool get adequate => !overLimit && _target != null && status.totalAmount >= _target!;

  /// Dưới mức khuyến nghị (đã có số), không vượt giới hạn.
  bool get under => !overLimit && _target != null && status.totalAmount < _target! && !noFoodData;

  bool matches(NutrientListFilter filter) => switch (filter) {
    NutrientListFilter.all => true,
    NutrientListFilter.withSupplement => status.supplementAmount > 0,
    NutrientListFilter.underTarget => _target != null && status.totalAmount < _target! && !noFoodData,
    NutrientListFilter.overLimit => overLimit,
  };
}

/// Một nguồn của chất trong ngày (tầng con của nhóm một chất).
sealed class NutrientSource {
  const NutrientSource(this.amount);

  /// Lượng theo đơn vị của gói dữ liệu.
  final double amount;
}

/// Mọi món ăn trong ngày (gồm thực phẩm tăng cường) cộng lại.
final class FoodNutrientSource extends NutrientSource {
  const FoodNutrientSource(super.amount);
}

/// Một sản phẩm bổ sung (lần uống không theo sản phẩm thì gộp theo tên), cộng mọi lần uống trong ngày.
final class SupplementNutrientSource extends NutrientSource {
  const SupplementNutrientSource({
    required this.name,
    required this.formNames,
    required this.formUncertain,
    required double amount,
  }) : super(amount);

  /// null: lần uống không có tên.
  final String? name;

  /// Dạng ghi trên nhãn có tên trong gói dữ liệu (vd. canxi carbonat), không trùng; rỗng khi không ghi dạng.
  final List<String> formNames;

  /// Có dòng chưa rõ dạng (giới hạn tính theo cách thận trọng nhất).
  final bool formUncertain;
}

/// Các nguồn của chất [nutrientId] trong ngày: một hàng món ăn trước, rồi từng sản phẩm, nhiều trước. Cộng lại bằng
/// tổng của engine vì cùng lấy lượng của từng dòng. [productName] tra tên sản phẩm khi lần uống không lưu tên.
List<NutrientSource> nutrientSources(
  ReferencePack pack,
  String nutrientId, {
  required List<FoodEntry> foods,
  required List<DoseEntry> doses,
  required String? Function(int productId) productName,
}) {
  var food = 0.0;
  for (final f in foods) {
    for (final l in f.lines) {
      food += l.amounts[nutrientId] ?? 0;
    }
  }
  final byKey = <Object, _SupplementTotal>{};
  for (final d in doses) {
    final name = _nonEmpty(d.name);
    for (final l in d.lines) {
      final amount = l.amounts[nutrientId] ?? 0;
      if (amount <= 0) continue;
      final productId = d.productId;
      final total = byKey.putIfAbsent(
        productId == null ? ('dose', name) : ('product', productId),
        () => _SupplementTotal(name ?? (productId == null ? null : _nonEmpty(productName(productId)))),
      );
      total.amount += amount;
      final form = l.form;
      final formName = form == null || form == NutrientForm.unknown
          ? null
          : pack.compoundMeta[nutrientId]?[form]?.nameVi;
      if (formName != null) {
        total.forms.add(formName);
      } else if (l.uncertain) {
        total.uncertain = true;
      }
    }
  }
  final supplements = [
    for (final t in byKey.values)
      SupplementNutrientSource(
        name: t.name,
        formNames: List.unmodifiable(t.forms),
        formUncertain: t.uncertain,
        amount: t.amount,
      ),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
  return List.unmodifiable(<NutrientSource>[if (food > 0) FoodNutrientSource(food), ...supplements]);
}

class _SupplementTotal {
  _SupplementTotal(this.name);
  final String? name;
  final forms = <String>{};
  bool uncertain = false;
  double amount = 0;
}

String? _nonEmpty(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

/// Tổng EPA + DHA (mg) trong ngày từ các dòng tên tự do của lần uống bổ sung; dòng có đơn vị lạ thì bỏ qua.
double epaDhaMgOf(List<DoseEntry> doses) {
  var sum = 0.0;
  for (final d in doses) {
    for (final l in d.lines) {
      final name = l.freeName;
      if (name == null || l.nutrientId != null || !isEpaOrDhaName(name)) continue;
      sum += massInMg(l.labelAmount, l.labelUnit) ?? 0;
    }
  }
  return sum;
}

/// Một nhóm đã gom số của ngày.
sealed class NutrientGroupView {
  const NutrientGroupView(this.def);

  final NutrientGroupDef def;

  /// Có chất vượt giới hạn an toàn.
  bool get overLimit;
}

/// Nhóm một chất: dòng chất như trước, mở ra các nguồn khi có từ hai nguồn trở lên.
final class SingleNutrientGroupView extends NutrientGroupView {
  const SingleNutrientGroupView(super.def, {required this.entry, required this.sources});

  final NutrientEntry entry;
  final List<NutrientSource> sources;

  /// Chỉ một nguồn thì không có tầng con: chạm dòng mở Chi tiết chất như trước.
  bool get expandable => sources.length >= 2;

  @override
  bool get overLimit => entry.overLimit;
}

/// Nhóm nhiều dòng: mở ra từng chất và các dòng tên tự do.
final class MultiNutrientGroupView extends NutrientGroupView {
  const MultiNutrientGroupView(super.def, {required this.members, required this.shown, required this.epaDhaMg});

  /// Mọi chất của nhóm có trong danh sách (để tóm tắt), theo thứ tự của nhóm.
  final List<NutrientEntry> members;

  /// Chất hiện khi mở nhóm (đã lọc).
  final List<NutrientEntry> shown;

  /// Tổng EPA + DHA (mg) trong ngày khi dòng này hiện; null khi nhóm không có dòng này hoặc bộ lọc ẩn nó.
  final double? epaDhaMg;

  int get total => members.length;
  int get adequate => members.where((m) => m.adequate).length;
  int get under => members.where((m) => m.under).length;
  int get over => members.where((m) => m.overLimit).length;

  @override
  bool get overLimit => over > 0;
}

/// Danh sách vi chất của ngày: các nhóm theo thứ tự, rồi các chất còn lại.
class NutrientGroupsView {
  const NutrientGroupsView({required this.groups, required this.others});

  static const empty = NutrientGroupsView(groups: [], others: []);

  final List<NutrientGroupView> groups;
  final List<NutrientEntry> others;

  bool get isEmpty => groups.isEmpty && others.isEmpty;
}

/// Gom [statuses] (báo cáo ngày của engine) theo [groups] với bộ lọc [filter].
///
/// - Chất có trong danh sách như trước: có mức khuyến nghị, hoặc đang vượt giới hạn ([overLimitIds]: id chất của cờ
///   vượt giới hạn trong ngày; vitamin A, folate vượt theo retinol, axit folic).
/// - Nhóm một chất hiện khi chất khớp bộ lọc. Nhóm nhiều dòng hiện khi có ít nhất một dòng khớp;
///   [MultiNutrientGroupView.shown] chỉ gồm chất khớp. Dòng EPA + DHA không có mức tham chiếu: chỉ khớp "Tất cả", và
///   "Có bổ sung" khi có lượng.
/// - Chất còn lại: vitamin và khoáng chất (không gồm nhóm đa lượng, không lặp chất đã ở nhóm); khi không lọc thì bỏ
///   chất đã ở thẻ Đường và muối ([sugarSaltCardNutrients]).
NutrientGroupsView buildNutrientGroups({
  required ReferencePack pack,
  required List<NutrientStatus> statuses,
  required Set<String> overLimitIds,
  required bool Function(NutrientStatus status) noFoodData,
  required List<NutrientGroupDef> groups,
  required NutrientListFilter filter,
  required List<FoodEntry> foods,
  required List<DoseEntry> doses,
  required String? Function(int productId) productName,
}) {
  NutrientEntry entryOf(NutrientStatus s) => NutrientEntry(
    status: s,
    overLimit: overLimitIds.contains(s.nutrientId) || (s.ulNutrientId != null && overLimitIds.contains(s.ulNutrientId)),
    noFoodData: noFoodData(s),
  );
  final entries = <String, NutrientEntry>{
    for (final s in statuses)
      if (entryOf(s) case final e when s.target != null || e.overLimit) s.nutrientId: e,
  };

  final grouped = <String>{};
  final views = <NutrientGroupView>[];
  double? epaDha;
  for (final g in groups) {
    grouped.addAll(g.nutrientIds);
    final members = [for (final id in g.nutrientIds) ?entries[id]];
    if (!g.isMulti) {
      final e = members.firstOrNull;
      if (e == null || !e.matches(filter)) continue;
      views.add(
        SingleNutrientGroupView(
          g,
          entry: e,
          sources: nutrientSources(pack, e.nutrientId, foods: foods, doses: doses, productName: productName),
        ),
      );
      continue;
    }
    double? free;
    if (g.freeLines.contains(FreeNutrientLine.epaDha)) {
      final mg = epaDha ??= epaDhaMgOf(doses);
      final show = switch (filter) {
        NutrientListFilter.all => true,
        NutrientListFilter.withSupplement => mg > 0,
        NutrientListFilter.underTarget || NutrientListFilter.overLimit => false,
      };
      if (show) free = mg;
    }
    final shown = [
      for (final m in members)
        if (m.matches(filter)) m,
    ];
    if (shown.isEmpty && free == null) continue;
    views.add(
      MultiNutrientGroupView(g, members: List.unmodifiable(members), shown: List.unmodifiable(shown), epaDhaMg: free),
    );
  }

  final others = [
    for (final s in statuses)
      if (!grouped.contains(s.nutrientId) &&
          pack.nutrients[s.nutrientId]?.group != 'macro' &&
          (filter != NutrientListFilter.all || !sugarSaltCardNutrients.contains(s.nutrientId)))
        if (entries[s.nutrientId] case final e? when e.matches(filter)) e,
  ];
  return NutrientGroupsView(groups: List.unmodifiable(views), others: List.unmodifiable(others));
}

/// Số natri của ngày cho thẻ Đường và muối.
class SodiumSummary {
  const SodiumSummary({
    required this.amount,
    required this.target,
    required this.limit,
    required this.overLimit,
    required this.unknownFoods,
  });

  /// Tổng natri (mg) từ món ăn và bổ sung; null khi chưa có số (chưa ghi món nào, bổ sung không có natri).
  final double? amount;

  /// Mức khuyến nghị (ước tính); null khi nhóm của hồ sơ không có số.
  final double? target;

  /// Giới hạn; null khi gói dữ liệu chưa có số cho nhóm của hồ sơ.
  final double? limit;
  final bool overLimit;

  /// Món nhập theo nhãn hoặc món đã lưu mà không có số natri (món thư viện coi là đủ số).
  final int unknownFoods;

  /// Lượng vượt giới hạn (mg); 0 khi không vượt.
  double get excess => overLimit && amount != null && limit != null ? amount! - limit! : 0;
}

/// Natri của ngày: [status] của engine (null khi gói không có), cờ vượt, món chưa rõ natri.
SodiumSummary sodiumSummary({
  required NutrientStatus? status,
  required Set<String> overLimitIds,
  required List<FoodEntry> foods,
}) {
  final supplement = status?.supplementAmount ?? 0;
  return SodiumSummary(
    amount: status == null || (foods.isEmpty && supplement <= 0) ? null : status.totalAmount,
    target: status?.target?.value,
    limit: status?.ul,
    overLimit: overLimitIds.contains('sodium'),
    unknownFoods: foods.where((f) => f.fromLabel && !f.lines.any((l) => l.amounts.containsKey('sodium'))).length,
  );
}
