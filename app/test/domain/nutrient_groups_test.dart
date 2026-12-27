// Vi chất theo nhóm (đặc tả nutrient-groups, chủ dự án duyệt 07/12/2026): danh sách nhóm ở một nơi, gom theo nhóm,
// cây nguồn của nhóm một chất, bộ lọc, Omega-3 (EPA + DHA), natri cho thẻ Đường và muối.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show intakeItemsFor;
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/nutrient_groups.dart';

import '../helpers/pump_app.dart' show testPack;

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);
const _day = '2026-12-07';

FoodEntry _food(int id, String name, Map<String, double> amounts, {String? foodRef = 'usda:1'}) => FoodEntry(
  id: id,
  at: DateTime(2026, 12, 7, 12),
  day: _day,
  meal: Meal.lunch,
  name: name,
  foodRef: foodRef,
  portionUnit: 'phần',
  portionQty: 1,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: 'test',
  lines: [
    for (final e in amounts.entries)
      IntakeLine(nutrientId: e.key, source: IntakeSource.food, amounts: {e.key: e.value}),
  ],
);

DoseEntry _dose(int id, List<IntakeLine> lines, {int? productId, String? name}) => DoseEntry(
  id: id,
  at: DateTime(2026, 12, 7, 8),
  day: _day,
  productId: productId,
  name: name,
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: 'test',
  lines: lines,
  deductions: const [],
);

IntakeLine _supp(String id, double amount, {String form = NutrientForm.unknown, bool uncertain = false}) => IntakeLine(
  nutrientId: id,
  source: IntakeSource.supplement,
  form: form,
  uncertain: uncertain,
  amounts: {id: amount},
);

IntakeLine _free(String name, double amount, String unit) => IntakeLine(
  freeName: name,
  source: IntakeSource.supplement,
  labelAmount: amount,
  labelUnit: unit,
  amounts: const {},
);

/// Báo cáo ngày của engine rồi gom nhóm, như ViewModel làm.
NutrientGroupsView _build(
  List<FoodEntry> foods,
  List<DoseEntry> doses, {
  NutrientListFilter filter = NutrientListFilter.all,
  List<NutrientGroupDef>? groups,
  Map<int, String> products = const {},
  Set<String> noFoodData = const {},
}) {
  final report = dailyReport(testPack, _profile, intakeItemsFor(foods, doses));
  return buildNutrientGroups(
    pack: testPack,
    statuses: report.nutrients,
    overLimitIds: {
      for (final f in report.ulFlags)
        if (f.kind == UlFlagKind.daily) f.nutrientId,
    },
    noFoodData: (s) => noFoodData.contains(s.nutrientId) && s.totalAmount <= 0,
    groups: groups ?? nutrientGroups(),
    filter: filter,
    foods: foods,
    doses: doses,
    productName: (id) => products[id],
  );
}

SingleNutrientGroupView _single(NutrientGroupsView v, String id) =>
    v.groups.whereType<SingleNutrientGroupView>().singleWhere((g) => g.def.id == id);

MultiNutrientGroupView _multi(NutrientGroupsView v, String id) =>
    v.groups.whereType<MultiNutrientGroupView>().singleWhere((g) => g.def.id == id);

List<String> _ids(Iterable<NutrientEntry> entries) => [for (final e in entries) e.nutrientId];

/// Thành phần của một sản phẩm trong kho (chất của gói dữ liệu, hoặc dòng ghi theo tên trên nhãn).
ProductIngredient _ing({String? id, String? free, double? amount, String? unit, int productId = 1}) =>
    ProductIngredient(
      id: 0,
      productId: productId,
      nutrientId: id,
      freeName: free,
      form: NutrientForm.unknown,
      amountPerServing: null,
      unit: null,
      labelAmount: amount,
      labelUnit: unit,
      isCompound: false,
      origin: IngredientOrigin.manual,
      confirmed: true,
    );

/// Như ViewModel: nhóm thêm theo chất của kho [kho], rồi gom.
NutrientGroupsView _buildWithProducts(
  List<ProductIngredient> kho, {
  List<FoodEntry> foods = const [],
  List<DoseEntry> doses = const [],
  NutrientListFilter filter = NutrientListFilter.all,
  bool sevenDays = false,
}) {
  final report = dailyReport(testPack, _profile, intakeItemsFor(foods, doses));
  return buildNutrientGroups(
    pack: testPack,
    statuses: report.nutrients,
    overLimitIds: {
      for (final f in report.ulFlags)
        if (f.kind == UlFlagKind.daily) f.nutrientId,
    },
    noFoodData: (s) => false,
    groups: _defsFor(kho, report),
    filter: filter,
    foods: foods,
    doses: doses,
    productName: (id) => null,
    productIngredients: kho,
    sevenDays: sevenDays,
  );
}

List<NutrientGroupDef> _defsFor(List<ProductIngredient> kho, DailyReport report) => nutrientGroups(
  extra: productNutrientGroups(
    testPack,
    productNutrientIds: {for (final i in kho) ?i.nutrientId},
    withTarget: {
      for (final s in report.nutrients)
        if (s.target != null) s.nutrientId,
    },
  ),
);

List<String> _extraIds(NutrientGroupsView v) => [for (final g in v.groups.skip(defaultNutrientGroups.length)) g.def.id];

List<(String, double, String)> _freeLines(NutrientGroupsView v) => [
  for (final l in v.noTarget.whereType<FreeNameLine>()) (l.name, l.amount, l.unit),
];

List<String> _limitOnly(NutrientGroupsView v) => [
  for (final l in v.noTarget.whereType<LimitOnlyLine>()) l.entry.nutrientId,
];

void main() {
  // Kiểm toán dinh dưỡng 24/12/2026 (D16, mục phụ): mức vitamin B6 ở hồ sơ này là 1,3 mg.
  test('đúng bằng mức khuyến nghị là đủ, kể cả khi phép cộng số thực ra hụt một chút', () {
    const parts = [0.6, 0.3, 0.4];
    final sum = parts.fold(0.0, (a, b) => a + b);
    expect(sum, lessThan(1.3), reason: 'số thực của Dart có phần dư ở phép cộng này');
    NutrientEntry b6(double extra) => _build(
      [
        for (final (i, a) in [...parts, extra].indexed) _food(i + 1, 'Món $i', {'vitB6': a}),
      ],
      const [],
    ).groups.whereType<MultiNutrientGroupView>().expand((g) => g.members).firstWhere((e) => e.nutrientId == 'vitB6');
    expect((b6(0).adequate, b6(0).under), (true, false));
    expect((b6(-0.001).adequate, b6(-0.001).under), (false, true));
  });

  test('bảy nhóm mặc định đúng thứ tự; Vitamin tổng hợp nhóm B trước, không có C, D', () {
    final defs = nutrientGroups();
    expect([for (final g in defs) g.id], ['magnesium', 'calcium', 'vitD', 'multivitamin', 'vitC', 'zinc', 'omega3']);
    final multi = defs.singleWhere((g) => g.id == 'multivitamin').nutrientIds;
    expect(multi, isNot(contains('vitC')));
    expect(multi, isNot(contains('vitD')));
    const bGroup = ['thiamin', 'riboflavin', 'niacin', 'pantothenic', 'vitB6', 'biotin', 'folate', 'vitB12', 'choline'];
    final lastB = bGroup.map(multi.indexOf).reduce((a, b) => a > b ? a : b);
    for (final other in ['vitA', 'retinol', 'vitE', 'vitK']) {
      expect(multi.indexOf(other), greaterThan(lastB), reason: '$other sau nhóm B');
    }

    final v = _build(const [], const []);
    expect([for (final g in v.groups) g.def.id], [for (final g in defs) g.id]);
    // Retinol, axit folic không có dòng riêng (engine so giới hạn qua vitamin A, folate).
    expect(_ids(_multi(v, 'multivitamin').members), [
      'thiamin',
      'riboflavin',
      'niacin',
      'pantothenic',
      'vitB6',
      'biotin',
      'folate',
      'vitB12',
      'choline',
      'vitA',
      'vitE',
      'vitK',
    ]);
    // Chất khác: không lặp chất đã ở nhóm, không có nhóm đa lượng; có natri (thẻ Đường và muối chỉ hiện khi vượt).
    final others = _ids(v.others);
    final grouped = {for (final g in defs) ...g.nutrientIds};
    expect(others.where(grouped.contains), isEmpty);
    expect(others, containsAll(['iron', 'potassium', 'selenium', 'copper', 'iodine']));
    expect(others, contains('sodium'));
    for (final macro in ['fiber', 'protein', 'water', 'carbohydrate', 'linoleic', 'ala']) {
      expect(others, isNot(contains(macro)));
    }
  });

  test('thêm bớt nhóm chỉ sửa danh sách: nhóm thêm hiện, nhóm xóa mất, chất của nó rơi về chất khác', () {
    final defs = nutrientGroups(
      hidden: {'zinc'},
      extra: const [
        NutrientGroupDef(id: 'iron', titleVi: 'Sắt', nutrientIds: ['iron']),
      ],
    );
    final v = _build(const [], const [], groups: defs);
    final ids = [for (final g in v.groups) g.def.id];
    expect(ids, isNot(contains('zinc')));
    expect(ids.last, 'iron');
    expect(_ids(v.others), contains('zinc'));
    expect(_ids(v.others), isNot(contains('iron')));
  });

  test('Magie hai sản phẩm và món ăn: ba nguồn đúng lượng, tên sản phẩm; giới hạn chỉ tính bổ sung', () {
    final foods = [
      _food(1, 'Cơm gạo lứt', {'magnesium': 80}),
    ];
    final doses = [
      _dose(1, [_supp('magnesium', 200)], productId: 1),
      _dose(2, [_supp('magnesium', 150)], productId: 2),
      _dose(3, [_supp('magnesium', 100)], productId: 1),
    ];
    final v = _build(
      foods,
      doses,
      products: {1: 'Bluebonnet Chelated Magnesium', 2: "Doctor's Best Magnesium Citrate"},
    );
    final mg = _single(v, 'magnesium');
    expect(mg.expandable, isTrue);
    final sources = mg.sources;
    expect(sources, hasLength(3));
    expect((sources[0] as FoodNutrientSource).amount, 80, reason: 'món ăn trước');
    final first = sources[1] as SupplementNutrientSource;
    expect((first.name, first.amount), ('Bluebonnet Chelated Magnesium', 300), reason: 'gộp hai lần cùng sản phẩm');
    final second = sources[2] as SupplementNutrientSource;
    expect((second.name, second.amount), ("Doctor's Best Magnesium Citrate", 150));
    expect(sources.fold<double>(0, (s, x) => s + x.amount), mg.entry.status.totalAmount);
    // Giới hạn magie chỉ tính bổ sung: 450 mg > 350 mg, phần món ăn không tính.
    expect(mg.entry.status.ulAmount, 450);
    expect(mg.entry.overLimit, isTrue);
  });

  test('một nguồn thì không mở được; dạng có tên trong gói ghi ra, dạng chưa rõ thì đánh dấu', () {
    final one = _single(
      _build(const [], [
        _dose(1, [_supp('calcium', 500, form: 'calcium_carbonate')], name: 'Thorne Calcium'),
      ]),
      'calcium',
    );
    expect(one.expandable, isFalse);
    final s = one.sources.single as SupplementNutrientSource;
    expect((s.name, s.formUncertain), ('Thorne Calcium', false));
    expect(s.formNames, ['Canxi carbonat (40%)']);

    final two = _single(
      _build(
        [
          _food(1, 'Sữa', {'calcium': 300}),
        ],
        [
          _dose(1, [_supp('calcium', 400, uncertain: true)], name: 'Canxi không rõ dạng'),
        ],
      ),
      'calcium',
    );
    expect(two.expandable, isTrue);
    final unknown = two.sources.last as SupplementNutrientSource;
    expect(unknown.formNames, isEmpty);
    expect(unknown.formUncertain, isTrue);
  });

  test('vitamin A vượt theo retinol: nhóm Vitamin tổng hợp đếm vượt; lọc Vượt chỉ hiện vitamin A', () {
    final doses = [
      _dose(1, [
        const IntakeLine(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: NutrientForm.retinol,
          amounts: {'vitA': 3500, 'retinol': 3500},
        ),
        _supp('thiamin', 2),
      ], name: 'Multi'),
    ];
    final all = _multi(_build(const [], doses), 'multivitamin');
    expect(all.over, 1);
    expect(all.members.singleWhere((m) => m.nutrientId == 'vitA').overLimit, isTrue);
    expect(all.adequate, 1, reason: 'thiamin đủ; vitamin A vượt không tính là đủ');
    // Trừ thiamin (đủ), vitamin A (vượt) và biotin: thư viện món hầu như không có số nên không nói là thiếu.
    expect(all.under, all.total - 3);

    final over = _build(const [], doses, filter: NutrientListFilter.overLimit);
    expect([for (final g in over.groups) g.def.id], ['multivitamin']);
    expect(_ids(_multi(over, 'multivitamin').shown), ['vitA']);
    expect(over.others, isEmpty);
  });

  test('bộ lọc áp cho nhóm và chất khác: Có bổ sung, Dưới mức khuyến nghị (bỏ chất chưa có số liệu món ăn)', () {
    final foods = [
      _food(1, 'Cam', {'vitC': 200, 'iron': 2}),
    ];
    final doses = [
      _dose(1, [_supp('zinc', 15), _supp('selenium', 50), _supp('riboflavin', 2)], name: 'Kẽm'),
    ];
    final supp = _build(foods, doses, filter: NutrientListFilter.withSupplement);
    expect([for (final g in supp.groups) g.def.id], ['multivitamin', 'zinc']);
    expect(_ids(_multi(supp, 'multivitamin').shown), ['riboflavin']);
    expect(_ids(supp.others), ['selenium']);

    final under = _build(foods, doses, filter: NutrientListFilter.underTarget, noFoodData: {'fluoride'});
    final groupIds = [for (final g in under.groups) g.def.id];
    expect(groupIds, isNot(contains('vitC')), reason: 'vitamin C đã đủ');
    expect(groupIds, isNot(contains('zinc')), reason: 'kẽm đã đủ');
    expect(groupIds, containsAll(['magnesium', 'calcium', 'vitD', 'multivitamin', 'omega3']));
    expect(_ids(under.others), contains('iron'));
    expect(_ids(under.others), isNot(contains('fluoride')), reason: 'chưa có số liệu từ món ăn');
    expect(_ids(under.others), isNot(contains('sodium')), reason: 'natri dưới mức ước tính không tính là thiếu');
  });

  test('iốt, biotin, molypden: có số liệu một phần thì không vào "dưới mức" (kiểm toán dinh dưỡng D14); đủ mức vẫn là '
      'đủ, vượt vẫn là vượt', () {
    const ids = ['iodine', 'biotin', 'molybdenum'];
    Iterable<String> shown(NutrientGroupsView v) => [
      for (final g in v.groups)
        if (g is MultiNutrientGroupView) ..._ids(g.shown) else g.def.nutrientIds.first,
      ..._ids(v.others),
    ];
    final partial = [
      _food(1, 'Trứng', {'iodine': 25, 'biotin': 10, 'molybdenum': 5, 'iron': 1}),
    ];
    final all = shown(_build(partial, const []));
    expect(all, containsAll(ids), reason: 'vẫn hiện ở danh sách đầy đủ');
    final under = shown(_build(partial, const [], filter: NutrientListFilter.underTarget));
    expect(under, contains('iron'));
    for (final id in ids) {
      expect(under, isNot(contains(id)));
    }

    final multi = _multi(
      _build(const [], [
        _dose(1, [_supp('biotin', 30)]),
      ]),
      'multivitamin',
    );
    expect(multi.adequate, 1, reason: 'biotin 30 µg đủ mức');
    final over = shown(
      _build(const [], [
        _dose(1, [_supp('iodine', 1200)]),
      ], filter: NutrientListFilter.overLimit),
    );
    expect(over, ['iodine']);
  });

  test('Omega-3: ALA là một chất của nhóm; EPA + DHA cộng từ dòng tên tự do (đổi g ra mg), không có mức', () {
    final doses = [
      _dose(1, [
        _free('Eicosapentaenoic Acid', 643, 'mg'),
        _free('Docosahexaenoic Acid', 257, 'mg'),
        _free('Fish Oil Concentrate', 1286, 'mg'),
      ], name: 'Dầu cá'),
      _dose(2, [_free('EPA', 0.4, 'g'), _free('Total Fat', 2, 'g')], name: 'Dầu cá khác'),
    ];
    final all = _multi(_build(const [], doses), 'omega3');
    expect(_ids(all.members), ['ala']);
    expect(all.epaDhaMg, closeTo(1300, 1e-9));

    final supp = _build(const [], doses, filter: NutrientListFilter.withSupplement);
    final o = _multi(supp, 'omega3');
    expect(o.shown, isEmpty, reason: 'ALA không có bổ sung');
    expect(o.epaDhaMg, closeTo(1300, 1e-9), reason: 'EPA + DHA có');

    final over = _build(const [], doses, filter: NutrientListFilter.overLimit);
    expect(over.groups.whereType<MultiNutrientGroupView>().where((g) => g.def.id == 'omega3'), isEmpty);

    final none = _multi(_build(const [], const []), 'omega3');
    expect(none.epaDhaMg, 0, reason: 'không lọc thì vẫn có dòng EPA + DHA');
  });

  test('EPA + DHA: dòng tổng và hai dòng riêng của cùng nhãn chỉ tính một lần (kiểm toán 24/12/2026, D07)', () {
    double mg(List<List<IntakeLine>> doses) =>
        _multi(_build(const [], [for (final (i, l) in doses.indexed) _dose(i + 1, l)]), 'omega3').epaDhaMg!;
    final total = _free('Total EPA + DHA', 600, 'mg');
    final epa = _free('EPA', 360, 'mg');
    final dha = _free('DHA', 240, 'mg');
    final oil = _free('Fish Oil', 1000, 'mg');
    expect(
      mg([
        [oil, total, epa, dha],
      ]),
      600,
    );
    expect(
      mg([
        [total, epa],
      ]),
      600,
      reason: 'thiếu dòng DHA riêng thì dùng dòng tổng',
    );
    expect(
      mg([
        [oil, total, epa, dha],
        [oil, total, epa, dha],
      ]),
      1200,
      reason: 'hai lần uống',
    );
    expect(
      mg([
        [total],
        [epa, dha],
      ]),
      1200,
      reason: 'hai nhãn khác nhau: không bỏ dòng nào',
    );
    expect(
      mg([
        [total, _free('EPA', 360, 'IU'), dha],
      ]),
      600,
      reason: 'dòng riêng sai đơn vị thì dùng dòng tổng',
    );
    expect(
      mg([
        [_free('EPA', 360, 'IU'), dha],
      ]),
      240,
      reason: 'không có dòng tổng: bỏ qua dòng sai đơn vị',
    );
  });

  test('chế độ 7 ngày: nhóm một chất không có nguồn (chạm mở Chi tiết chất), không có dòng EPA + DHA; số và dấu '
      'vượt theo trung bình', () {
    final foods = [
      _food(1, 'Cơm gạo lứt', {'magnesium': 80}),
    ];
    final doses = [
      _dose(1, [_supp('magnesium', 200), _free('EPA', 500, 'mg')], productId: 1),
    ];
    // Hai ngày có ghi: hôm nay (trên) và một ngày chỉ có 120 mg magie từ món ăn.
    final period = averageReport(testPack, _profile, [
      intakeItemsFor(foods, doses),
      intakeItemsFor([
        _food(2, 'Đậu đen', {'magnesium': 120}),
      ], const []),
    ]);
    final v = buildNutrientGroups(
      pack: testPack,
      statuses: period.nutrients,
      overLimitIds: {for (final f in period.ulFlags) f.nutrientId},
      noFoodData: (_) => false,
      groups: nutrientGroups(),
      filter: NutrientListFilter.all,
      foods: foods,
      doses: doses,
      productName: (_) => 'Magie',
      sevenDays: true,
    );
    final mg = _single(v, 'magnesium');
    expect(mg.sources, isEmpty);
    expect(mg.expandable, isFalse);
    expect(mg.entry.status.totalAmount, 200, reason: '(80 + 200 + 120) / 2 ngày có ghi');
    expect(_multi(v, 'omega3').epaDhaMg, isNull);
  });

  test('natri: có ở chất khác; vượt 2.300 mg thì có ở lọc Vượt', () {
    final foods = [
      _food(1, 'Bún bò', {'sodium': 1800}),
    ];
    final doses = [
      _dose(1, [_supp('sodium', 600)], name: 'Điện giải'),
    ];
    expect(_ids(_build(foods, doses).others), contains('sodium'));
    final over = _build(foods, doses, filter: NutrientListFilter.overLimit);
    expect(_ids(over.others), ['sodium']);
  });

  group('chất của sản phẩm trong kho (đặc tả nutrient-groups-from-products)', () {
    test('kho chỉ có canxi, vitamin D: bảy nhóm như trước, không nhóm thêm, không dòng Không có mức khuyến nghị', () {
      final kho = [_ing(id: 'calcium'), _ing(id: 'vitD')];
      final v = _buildWithProducts(kho);
      expect([for (final g in v.groups) g.def.id], [for (final g in defaultNutrientGroups) g.id]);
      expect(v.noTarget, isEmpty);
      expect(_ids(v.others), _ids(_build(const [], const []).others));
    });

    test(
      'sắt, selen thành nhóm riêng sau bảy nhóm, theo thứ tự của Các chất khác; Các chất khác bớt đúng hai chất',
      () {
        final before = _ids(_build(const [], const []).others);
        // Thứ tự nhập ngược với thứ tự của gói: nhóm thêm vẫn theo gói (như Các chất khác).
        final kho = [_ing(id: 'selenium'), _ing(id: 'iron', productId: 2)];
        final v = _buildWithProducts(kho);
        expect(_extraIds(v), ['iron', 'selenium']);
        expect(before.indexOf('iron'), lessThan(before.indexOf('selenium')));
        expect(_ids(v.others), [
          for (final id in before)
            if (id != 'iron' && id != 'selenium') id,
        ]);
        // Chưa uống: nhóm vẫn hiện, số 0.
        expect(_single(v, 'iron').entry.status.totalAmount, 0);
      },
    );

    test('chất đã thuộc bảy nhóm (kẽm, B12, axit folic), natri và chất đa lượng không thành nhóm thêm', () {
      final kho = [
        _ing(id: 'zinc'),
        _ing(id: 'vitB12'),
        _ing(id: 'folicAcid'),
        _ing(id: 'sodium'),
        _ing(id: 'protein'),
        _ing(id: 'fiber'),
      ];
      final v = _buildWithProducts(kho);
      expect(_extraIds(v), isEmpty);
      expect(_ids(v.others), contains('sodium'), reason: 'natri giữ chỗ cũ');
    });

    test('tổng và cờ vượt giới hạn không đổi: nhóm thêm cùng số với dòng ở Các chất khác trước đây', () {
      final doses = [
        _dose(1, [_supp('iron', 60)], productId: 2, name: 'Sắt'),
      ];
      final foods = [
        _food(1, 'Thịt bò', {'iron': 3}),
      ];
      final before = _build(foods, doses).others.singleWhere((e) => e.nutrientId == 'iron');
      final after = _single(
        _buildWithProducts(
          [_ing(id: 'iron', productId: 2)],
          foods: foods,
          doses: doses,
        ),
        'iron',
      );
      expect(after.entry.status.totalAmount, before.status.totalAmount);
      expect(after.entry.overLimit, before.overLimit);
      expect(after.entry.overLimit, isTrue);
      // Hai nguồn: mở ra từng nguồn như Magie.
      expect(after.expandable, isTrue);
    });

    test(
      'creatine: dòng Không có mức khuyến nghị ghi 0 g khi chưa uống, 5 g sau khi uống; cùng tên thì cộng, đổi đơn vị',
      () {
        final kho = [_ing(free: 'Creatine', amount: 5, unit: 'g')];
        expect(_freeLines(_buildWithProducts(kho)), [('Creatine', 0.0, 'g')]);

        final taken = _buildWithProducts(
          kho,
          doses: [
            _dose(1, [_free('Creatine', 5, 'g')], productId: 1),
          ],
        );
        expect(_freeLines(taken), [('Creatine', 5.0, 'g')]);
        expect(taken.groups.whereType<SingleNutrientGroupView>().where((g) => g.def.id == 'creatine'), isEmpty);

        final twoProducts = _buildWithProducts(
          [...kho, _ing(free: 'creatine ', amount: 3000, unit: 'mg', productId: 2)],
          doses: [
            _dose(1, [_free('Creatine', 5, 'g')], productId: 1),
            _dose(2, [_free('creatine', 3000, 'mg')], productId: 2),
          ],
        );
        expect(_freeLines(twoProducts), [('Creatine', 8.0, 'g')]);
      },
    );

    test('lần uống có chất ghi theo tên mà kho không còn: vẫn hiện lượng trong ngày; xếp theo tên', () {
      final v = _buildWithProducts(
        [_ing(free: 'Inositol', amount: 50, unit: 'mg')],
        doses: [
          _dose(1, [_free('Coenzyme Q10', 100, 'mg')], name: 'CoQ10'),
        ],
      );
      expect(_freeLines(v), [('Coenzyme Q10', 100.0, 'mg'), ('Inositol', 0.0, 'mg')]);
    });

    test('không gồm EPA, DHA, dòng calo, chất béo, đường, cholesterol và dòng không ghi lượng', () {
      final kho = [
        _ing(free: 'EPA', amount: 400, unit: 'mg'),
        _ing(free: 'Docosahexaenoic Acid', amount: 200, unit: 'mg'),
        _ing(free: 'Calories', amount: 10, unit: 'kcal'),
        _ing(free: 'Total Fat', amount: 1, unit: 'g'),
        _ing(free: 'Saturated Fat', amount: 0.5, unit: 'g'),
        _ing(free: 'Chất béo', amount: 1, unit: 'g'),
        _ing(free: 'Total Sugars', amount: 2, unit: 'g'),
        _ing(free: 'Đường', amount: 2, unit: 'g'),
        _ing(free: 'Cholesterol', amount: 5, unit: 'mg'),
        _ing(free: 'Năng lượng', amount: 10, unit: 'kcal'),
        _ing(free: 'Proprietary Blend'),
        _ing(free: 'Fish Oil', amount: 1000, unit: 'mg'),
      ];
      expect(_freeLines(_buildWithProducts(kho)), [('Fish Oil', 0.0, 'mg')]);
    });

    test('bo trong kho: nằm trong dòng Không có mức khuyến nghị kèm giới hạn; vượt thì có trong lọc Vượt, '
        'không còn ở Các chất khác', () {
      final kho = [_ing(id: 'boron')];
      final notTaken = _buildWithProducts(kho);
      expect(_limitOnly(notTaken), ['boron']);
      final line = notTaken.noTarget.whereType<LimitOnlyLine>().single;
      expect(line.entry.status.ul, isNotNull);
      expect(line.entry.overLimit, isFalse);
      expect(notTaken.noTargetOverLimit, isFalse);
      expect(_extraIds(notTaken), isEmpty, reason: 'bo không có mức khuyến nghị');

      final doses = [
        _dose(1, [_supp('boron', 25)], productId: 1, name: 'Bo'),
      ];
      final over = _buildWithProducts(kho, doses: doses);
      expect(over.noTargetOverLimit, isTrue);
      expect(_ids(over.others), isNot(contains('boron')));
      final overFilter = _buildWithProducts(kho, doses: doses, filter: NutrientListFilter.overLimit);
      expect(_limitOnly(overFilter), ['boron']);
      expect(_freeLines(overFilter), isEmpty);

      // Không có trong kho nhưng vượt giới hạn (vd. lần uống lẻ): vẫn hiện, chỉ ở dòng này.
      final notInKho = _buildWithProducts(const [], doses: doses);
      expect(_limitOnly(notInKho), ['boron']);
      expect(_ids(notInKho.others), isNot(contains('boron')));
      // Không có trong kho, không có lượng: không hiện.
      expect(_limitOnly(_buildWithProducts(const [])), isEmpty);
    });

    test('bộ lọc: Có bổ sung chỉ chất có lượng hôm nay; Dưới mức không hiện dòng này', () {
      final kho = [
        _ing(free: 'Creatine', amount: 5, unit: 'g'),
        _ing(free: 'Inositol', amount: 50, unit: 'mg'),
        _ing(id: 'boron'),
        _ing(id: 'nickel'),
      ];
      final doses = [
        _dose(1, [_free('Creatine', 5, 'g'), _supp('boron', 1)], productId: 1),
      ];
      final supp = _buildWithProducts(kho, doses: doses, filter: NutrientListFilter.withSupplement);
      expect(_freeLines(supp), [('Creatine', 5.0, 'g')]);
      expect(_limitOnly(supp), ['boron']);
      final under = _buildWithProducts(kho, doses: doses, filter: NutrientListFilter.underTarget);
      expect(under.noTarget, isEmpty);
      final all = _buildWithProducts(kho, doses: doses);
      expect(_freeLines(all).map((l) => l.$1), ['Creatine', 'Inositol']);
      expect(_limitOnly(all), ['boron', 'nickel']);
    });

    test('7 ngày: chất ghi theo tên không hiện; bo, niken, vanadi vẫn hiện', () {
      final kho = [_ing(free: 'Creatine', amount: 5, unit: 'g'), _ing(id: 'vanadium')];
      final v = _buildWithProducts(
        kho,
        doses: [
          _dose(1, [_free('Creatine', 5, 'g')], productId: 1),
        ],
        sevenDays: true,
      );
      expect(_freeLines(v), isEmpty);
      expect(_limitOnly(v), ['vanadium']);
    });

    test('lưu trữ sản phẩm (kho không còn chất đó): sắt về lại Các chất khác', () {
      final withIron = _buildWithProducts([_ing(id: 'iron')]);
      expect(_extraIds(withIron), ['iron']);
      final archived = _buildWithProducts(const []);
      expect(_extraIds(archived), isEmpty);
      expect(_ids(archived.others), contains('iron'));
    });
  });
}
