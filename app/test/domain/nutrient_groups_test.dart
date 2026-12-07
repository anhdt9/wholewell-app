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

void main() {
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
    // Chất khác: không lặp chất đã ở nhóm, không có nhóm đa lượng, không có natri (đã ở thẻ Đường và muối).
    final others = _ids(v.others);
    final grouped = {for (final g in defs) ...g.nutrientIds};
    expect(others.where(grouped.contains), isEmpty);
    expect(others, containsAll(['iron', 'potassium', 'selenium', 'copper', 'iodine']));
    expect(others, isNot(contains('sodium')));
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
    expect(all.under, all.total - 2);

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
    expect(_ids(under.others), contains('sodium'), reason: 'khi lọc thì natri theo lọc như mọi chất');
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

  test('natri: không ở danh sách khi không lọc; vượt 2.300 mg thì có ở lọc Vượt và thẻ ghi lượng vượt', () {
    final foods = [
      _food(1, 'Bún bò', {'sodium': 1800}),
    ];
    final doses = [
      _dose(1, [_supp('sodium', 600)], name: 'Điện giải'),
    ];
    expect(_ids(_build(foods, doses).others), isNot(contains('sodium')));
    final over = _build(foods, doses, filter: NutrientListFilter.overLimit);
    expect(_ids(over.others), ['sodium']);

    final report = dailyReport(testPack, _profile, intakeItemsFor(foods, doses));
    final ids = {for (final f in report.ulFlags) f.nutrientId};
    final na = sodiumSummary(
      status: report.nutrients.singleWhere((n) => n.nutrientId == 'sodium'),
      overLimitIds: ids,
      foods: foods,
    );
    expect((na.amount, na.target, na.limit, na.overLimit, na.excess), (2400, 1500, 2300, true, 100));
  });

  test('natri chưa có số khi chưa ghi món; món theo nhãn không ghi natri thì đếm, món thư viện thì không', () {
    final status = dailyReport(testPack, _profile, const []).nutrients.singleWhere((n) => n.nutrientId == 'sodium');
    final empty = sodiumSummary(status: status, overLimitIds: const {}, foods: const []);
    expect((empty.amount, empty.overLimit, empty.unknownFoods), (null, false, 0));

    final foods = [
      _food(1, 'Bánh theo nhãn', {'energyKcal': 200}, foodRef: null),
      _food(2, 'Cơm', {'energyKcal': 300}),
      _food(3, 'Phở theo nhãn', {'sodium': 900}, foodRef: null),
    ];
    final s = dailyReport(
      testPack,
      _profile,
      intakeItemsFor(foods, const []),
    ).nutrients.singleWhere((n) => n.nutrientId == 'sodium');
    final na = sodiumSummary(status: s, overLimitIds: const {}, foods: foods);
    expect((na.amount, na.unknownFoods, na.overLimit, na.excess), (900, 1, false, 0));
  });
}
