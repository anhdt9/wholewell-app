/// Vi chất theo nhóm ở Hôm nay (đặc tả nutrient-groups, chủ dự án duyệt 07/12/2026).
///
/// Danh sách nhóm hay dùng nằm ở **một nơi** ([nutrientGroups]): thêm hay bớt nhóm chỉ sửa danh sách đó, màn không
/// đổi. Nhóm chỉ đổi cách hiện: tổng, mức khuyến nghị, giới hạn an toàn vẫn do engine tính riêng cho từng chất.
///
/// Chất của sản phẩm đang có trong kho (đặc tả nutrient-groups-from-products, chủ dự án duyệt 10–11/12/2026): chất có
/// mức khuyến nghị thành nhóm một chất ([productNutrientGroups]); chất không có mức khuyến nghị gom vào dòng
/// "Không có mức khuyến nghị" ([NutrientGroupsView.noTarget]).
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'fold_text.dart';
import 'form_highlight.dart';
import 'omega3_purity.dart' show EpaDhaSum, isEpaOrDhaName, massInMg;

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

/// Nhóm thêm cho chất của kho (đặc tả nutrient-groups-from-products): mỗi chất trong [productNutrientIds] (thành phần
/// các sản phẩm chưa lưu trữ) có mức khuyến nghị ([withTarget]), chưa thuộc nhóm nào của [base], thành một nhóm một
/// chất. Thứ tự theo gói dữ liệu, như "Các chất khác". Không gồm nhóm đa lượng và natri (ở thẻ Đường và muối).
List<NutrientGroupDef> productNutrientGroups(
  ReferencePack pack, {
  required Set<String> productNutrientIds,
  required Set<String> withTarget,
  List<NutrientGroupDef> base = defaultNutrientGroups,
}) {
  final grouped = {for (final g in base) ...g.nutrientIds};
  return [
    for (final MapEntry(key: id, value: def) in pack.nutrients.entries)
      if (productNutrientIds.contains(id) &&
          withTarget.contains(id) &&
          !grouped.contains(id) &&
          def.group != 'macro' &&
          id != 'sodium')
        NutrientGroupDef(id: id, titleVi: def.nameVi, nutrientIds: [id]),
  ];
}

/// Chất không bao giờ tính là "dưới mức": natri dưới mức ước tính hầu như luôn do món chưa ghi đủ (gia vị nêm, nước chấm),
/// không phải ăn thiếu (chủ dự án chọn 08/12/2026). Iốt, biotin, molypden: dưới 5% số món của thư viện có số liệu, nên
/// tổng có một phần cũng không cho biết là thiếu (chủ dự án chọn 27/12/2026). Đủ mức thì vẫn tính là đủ.
const noUnderTargetNutrients = {'sodium', 'iodine', 'biotin', 'molybdenum'};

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
  bool get adequate => !overLimit && _target != null && reachesTarget(status.totalAmount, _target!);

  /// Dưới mức khuyến nghị (đã có số), không vượt giới hạn.
  bool get under => !overLimit && _isUnder;

  bool get _isUnder =>
      _target != null &&
      !reachesTarget(status.totalAmount, _target!) &&
      !noFoodData &&
      !noUnderTargetNutrients.contains(status.nutrientId);

  bool matches(NutrientListFilter filter) => switch (filter) {
    NutrientListFilter.all => true,
    NutrientListFilter.withSupplement => status.supplementAmount > 0,
    NutrientListFilter.underTarget => _isUnder,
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
/// Mỗi lần uống chọn dòng như Chi tiết sản phẩm ([EpaDhaSum]): không cộng dòng "Total EPA + DHA" với dòng EPA, DHA riêng
/// của cùng nhãn. Rồi mới cộng các lần uống.
double epaDhaMgOf(List<DoseEntry> doses) {
  var sum = 0.0;
  for (final d in doses) {
    final dose = EpaDhaSum();
    for (final l in d.lines) {
      final name = l.freeName;
      if (name != null && l.nutrientId == null) dose.add(name, massInMg(l.labelAmount, l.labelUnit));
    }
    sum += dose.knownMg;
  }
  return sum;
}

/// Mã của dòng gập "Không có mức khuyến nghị" trong tập nhóm đang mở của màn.
const noTargetGroupId = 'noTarget';

/// Một dòng của "Không có mức khuyến nghị (n)" (đặc tả nutrient-groups-from-products, chủ dự án duyệt 11/12/2026).
sealed class NoTargetLine {
  const NoTargetLine();
}

/// Chất ghi theo tên trên nhãn (creatine, inositol…): tổng các lần uống bổ sung trong ngày, theo đơn vị trên nhãn. Chuẩn
/// Mỹ không có mức nào cho các chất này: chỉ hiện lượng.
final class FreeNameLine extends NoTargetLine {
  const FreeNameLine({required this.name, required this.amount, required this.unit});

  /// Tên như trên nhãn của dòng gặp đầu tiên.
  final String name;
  final double amount;

  /// Đơn vị trên nhãn của dòng gặp đầu tiên (vd. `g`, `mg`, `ug`).
  final String unit;
}

/// Chất của gói dữ liệu chỉ có giới hạn an toàn, không có mức khuyến nghị (bo, niken, vanadi): số của engine.
final class LimitOnlyLine extends NoTargetLine {
  const LimitOnlyLine(this.entry);

  final NutrientEntry entry;
}

/// Dòng ghi theo tên của kho [productIngredients] và của các lần uống [doses] trong ngày (đặc tả
/// nutrient-groups-from-products). Cùng tên (không phân biệt hoa thường, dấu) thì gộp; lượng là tổng các lần uống, đổi
/// về đơn vị của dòng gặp đầu tiên (đổi được giữa µg, mg, g; đơn vị khác chỉ cộng khi trùng). Bỏ EPA, DHA (đã ở
/// Omega-3), dòng calo, chất béo, đường, cholesterol và dòng không ghi lượng. Xếp theo tên.
List<FreeNameLine> freeNameLines(List<ProductIngredient> productIngredients, List<DoseEntry> doses) {
  final byKey = <String, _FreeTotal>{};
  void add(String? name, double? amount, String? unit, {required bool taken}) {
    final trimmed = name?.trim() ?? '';
    final u = unit?.trim() ?? '';
    if (trimmed.isEmpty || u.isEmpty || amount == null || !amount.isFinite || amount < 0) return;
    final key = foldVietnamese(trimmed);
    if (isEpaOrDhaName(trimmed) || !isSupplementFreeName(trimmed)) return;
    final total = byKey.putIfAbsent(key, () => _FreeTotal(trimmed, u));
    if (taken) total.amount += convertLabelAmount(amount, u, total.unit) ?? 0;
  }

  for (final i in productIngredients) {
    if (i.nutrientId == null) add(i.freeName, i.labelAmount, i.labelUnit, taken: false);
  }
  for (final d in doses) {
    for (final l in d.lines) {
      if (l.nutrientId == null) add(l.freeName, l.labelAmount, l.labelUnit, taken: true);
    }
  }
  final keys = byKey.keys.toList()..sort();
  return List.unmodifiable([
    for (final k in keys) FreeNameLine(name: byKey[k]!.name, amount: byKey[k]!.amount, unit: byKey[k]!.unit),
  ]);
}

class _FreeTotal {
  _FreeTotal(this.name, this.unit);
  final String name;
  final String unit;
  double amount = 0;
}

/// [name] (dòng tên tự do) là chất người dùng uống, không phải dòng calo, chất béo, đường, cholesterol trên nhãn.
bool isSupplementFreeName(String name) => !_notSupplementLine.hasMatch(foldVietnamese(name));

/// Dòng năng lượng và chất béo, đường, cholesterol trên nhãn (tên đã bỏ dấu, chữ thường): không phải chất người dùng uống.
final _notSupplementLine = RegExp(
  r'calor|kcal|nang luong|(^|[^a-z])fats?([^a-z]|$)|chat beo|sugar|(^|[^a-z])duong([^a-z]|$)|cholesterol',
);

/// [amount] theo đơn vị [from] đổi sang [to]; null khi không đổi được.
double? convertLabelAmount(double amount, String from, String to) {
  if (foldVietnamese(from) == foldVietnamese(to)) return amount;
  final mg = massInMg(amount, from);
  final perUnit = massInMg(1, to);
  return mg == null || perUnit == null ? null : mg / perUnit;
}

/// Một nhóm đã gom số của ngày.
sealed class NutrientGroupView {
  const NutrientGroupView(this.def);

  final NutrientGroupDef def;
}

/// Nhóm một chất: dòng chất như trước, mở ra các nguồn khi có từ hai nguồn trở lên.
final class SingleNutrientGroupView extends NutrientGroupView {
  const SingleNutrientGroupView(super.def, {required this.entry, required this.sources, this.formLines = const []});

  final NutrientEntry entry;
  final List<NutrientSource> sources;

  /// Dòng dạng dưới dòng chất (đặc tả dang-chat-moi-nhom); không đổi khi nhóm mở hay đóng.
  final List<FormLine> formLines;

  /// Chỉ một nguồn thì không có tầng con: chạm dòng mở Chi tiết chất như trước.
  bool get expandable => sources.length >= 2;
}

/// Nhóm nhiều dòng: mở ra từng chất và các dòng tên tự do.
final class MultiNutrientGroupView extends NutrientGroupView {
  const MultiNutrientGroupView(
    super.def, {
    required this.members,
    required this.shown,
    required this.epaDhaMg,
    this.formLines = const {},
  });

  /// Mọi chất của nhóm có trong danh sách (để tóm tắt), theo thứ tự của nhóm.
  final List<NutrientEntry> members;

  /// Chất hiện khi mở nhóm (đã lọc).
  final List<NutrientEntry> shown;

  /// Tổng EPA + DHA (mg) trong ngày khi dòng này hiện; null khi nhóm không có dòng này hoặc bộ lọc ẩn nó.
  final double? epaDhaMg;

  /// Dòng dạng dưới từng chất (đặc tả dang-chat-hap-thu, dang-chat-moi-nhom), theo id chất; chất không có dòng dạng nào
  /// thì không có khóa. Dòng EPA + DHA không có dòng dạng.
  final Map<String, List<FormLine>> formLines;

  int get total => members.length;
  int get adequate => members.where((m) => m.adequate).length;
  int get under => members.where((m) => m.under).length;
  int get over => members.where((m) => m.overLimit).length;

  /// Có chất vượt giới hạn an toàn.
  bool get overLimit => over > 0;

  /// Chưa chất nào của nhóm có lượng nạp (ngày chưa ghi món hay lần uống có các chất này): tóm tắt không nói "dưới mức"
  /// trước khi người dùng ghi gì (rà soát code và luồng 18/12/2026, góp ý lần mở đầu).
  bool get nothingYet => (epaDhaMg ?? 0) <= 0 && members.every((m) => m.status.totalAmount <= 0);
}

/// Danh sách vi chất của ngày: các nhóm theo thứ tự, dòng "Không có mức khuyến nghị", rồi các chất còn lại.
class NutrientGroupsView {
  const NutrientGroupsView({
    required this.groups,
    required this.others,
    this.noTarget = const [],
    this.otherFormLines = const {},
  });

  static const empty = NutrientGroupsView(groups: [], others: []);

  final List<NutrientGroupView> groups;

  /// Dòng của "Không có mức khuyến nghị (n)" (đã lọc): chất ghi theo tên, rồi chất chỉ có giới hạn.
  final List<NoTargetLine> noTarget;
  final List<NutrientEntry> others;

  /// Dòng dạng của các chất còn lại, theo id chất (đặc tả dang-chat-moi-nhom); chất không có dòng dạng thì không có khóa.
  final Map<String, List<FormLine>> otherFormLines;

  bool get isEmpty => groups.isEmpty && noTarget.isEmpty && others.isEmpty;

  /// Có chất vượt giới hạn trong dòng "Không có mức khuyến nghị".
  bool get noTargetOverLimit => noTarget.any((l) => l is LimitOnlyLine && l.entry.overLimit);
}

/// Gom [statuses] (báo cáo ngày của engine) theo [groups] với bộ lọc [filter].
///
/// - Chất có trong danh sách như trước: có mức khuyến nghị, hoặc đang vượt giới hạn ([overLimitIds]: id chất của cờ
///   vượt giới hạn trong ngày; vitamin A, folate vượt theo retinol, axit folic).
/// - Nhóm một chất hiện khi chất khớp bộ lọc. Nhóm nhiều dòng hiện khi có ít nhất một dòng khớp;
///   [MultiNutrientGroupView.shown] chỉ gồm chất khớp. Dòng EPA + DHA không có mức tham chiếu: chỉ khớp "Tất cả", và
///   "Có bổ sung" khi có lượng.
/// - Dòng "Không có mức khuyến nghị" (đặc tả nutrient-groups-from-products): chất ghi theo tên của kho
///   [productIngredients] và của lần uống trong ngày ([freeNameLines]; khớp "Tất cả", và "Có bổ sung" khi có lượng), rồi
///   chất chỉ có giới hạn (bo, niken, vanadi) khi có trong kho, có lượng hoặc vượt giới hạn, lọc như mọi chất.
/// - Chất còn lại: vitamin và khoáng chất (không gồm nhóm đa lượng, không lặp chất đã ở nhóm hay ở dòng trên).
/// - [sevenDays] ([statuses] là trung bình 7 ngày; đặc tả nutrients-7-day-view): không có dòng nguồn theo món, lần uống,
///   dòng EPA + DHA và chất ghi theo tên, vì các dòng này tính từ món và lần uống của một ngày; nhóm một chất chạm là mở
///   Chi tiết chất.
/// - Mọi dòng chất (nhóm một chất, chất của nhóm nhiều dòng, chất còn lại) có dòng dạng ([formLinesFor]) từ lần uống
///   trong ngày; [sevenDays] thì từ [doses7] (mọi lần uống 7 ngày), chia cho [loggedDays] (đặc tả dang-chat-hap-thu,
///   dang-chat-moi-nhom).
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
  List<ProductIngredient> productIngredients = const [],
  bool sevenDays = false,
  List<DoseEntry> doses7 = const [],
  int loggedDays = 1,
}) {
  NutrientEntry entryOf(NutrientStatus s) => NutrientEntry(
    status: s,
    overLimit: overLimitIds.contains(s.nutrientId) || (s.ulNutrientId != null && overLimitIds.contains(s.ulNutrientId)),
    noFoodData: noFoodData(s),
  );
  List<FormLine> formLinesOf(String id) =>
      sevenDays ? formLinesFor(pack, id, doses7, divisor: loggedDays) : formLinesFor(pack, id, doses);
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
          sources: sevenDays
              ? const []
              : nutrientSources(pack, e.nutrientId, foods: foods, doses: doses, productName: productName),
          formLines: formLinesOf(e.nutrientId),
        ),
      );
      continue;
    }
    double? free;
    if (!sevenDays && g.freeLines.contains(FreeNutrientLine.epaDha)) {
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
    final formLines = <String, List<FormLine>>{
      for (final m in shown)
        if (formLinesOf(m.nutrientId) case final lines when lines.isNotEmpty) m.nutrientId: lines,
    };
    views.add(
      MultiNutrientGroupView(
        g,
        members: List.unmodifiable(members),
        shown: List.unmodifiable(shown),
        epaDhaMg: free,
        formLines: Map.unmodifiable(formLines),
      ),
    );
  }

  // Chất chỉ có giới hạn: có trong kho, có lượng hoặc vượt giới hạn.
  final inProducts = {for (final i in productIngredients) ?i.nutrientId};
  final limitOnly = [
    for (final s in statuses)
      if (s.target == null &&
          s.ul != null &&
          !grouped.contains(s.nutrientId) &&
          pack.nutrients[s.nutrientId]?.group != 'macro')
        if (entryOf(s) case final e when inProducts.contains(s.nutrientId) || s.totalAmount > 0 || e.overLimit) e,
  ];
  final limitOnlyIds = {for (final e in limitOnly) e.nutrientId};
  final noTarget = <NoTargetLine>[
    if (!sevenDays)
      for (final l in freeNameLines(productIngredients, doses))
        if (switch (filter) {
          NutrientListFilter.all => true,
          NutrientListFilter.withSupplement => l.amount > 0,
          NutrientListFilter.underTarget || NutrientListFilter.overLimit => false,
        })
          l,
    for (final e in limitOnly)
      if (e.matches(filter)) LimitOnlyLine(e),
  ];

  final others = [
    for (final s in statuses)
      if (!grouped.contains(s.nutrientId) &&
          !limitOnlyIds.contains(s.nutrientId) &&
          pack.nutrients[s.nutrientId]?.group != 'macro')
        if (entries[s.nutrientId] case final e? when e.matches(filter)) e,
  ];
  return NutrientGroupsView(
    groups: List.unmodifiable(views),
    noTarget: List.unmodifiable(noTarget),
    others: List.unmodifiable(others),
    otherFormLines: Map.unmodifiable({
      for (final e in others)
        if (formLinesOf(e.nutrientId) case final lines when lines.isNotEmpty) e.nutrientId: lines,
    }),
  );
}
