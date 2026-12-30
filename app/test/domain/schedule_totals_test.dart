// Tổng các chất theo lịch uống (đặc tả tong-chat-theo-lich): use case.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';
import 'package:wholewell/domain/use_cases/schedule_totals_use_case.dart';

import '../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

const _today = '2026-12-14'; // thứ hai

var _ingId = 1;

ProductIngredient _ing(
  int productId,
  String? nutrientId,
  double amount,
  String unit, {
  String form = NutrientForm.unknown,
  bool isCompound = false,
  double? folicAcidUg,
  String? freeName,
}) => ProductIngredient(
  id: _ingId++,
  productId: productId,
  nutrientId: nutrientId,
  freeName: freeName,
  form: form,
  amountPerServing: amount,
  unit: unit,
  labelAmount: amount,
  labelUnit: unit,
  isCompound: isCompound,
  origin: IngredientOrigin.manual,
  confirmed: true,
  folicAcidUg: folicAcidUg,
);

ProductSummary _summary(int id, String name, {bool archived = false}) => ProductSummary(
  product: Product(id, name, CountUnit.tablet, 1, archived: archived),
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

Schedule _schedule(
  int id,
  int productId, {
  double servings = 1,
  int weekdays = allWeekdays,
  int hour = 8,
  String validFrom = '2026-12-01',
  String? validTo,
}) => Schedule(id, productId, hour * 60, servings, validFrom, validTo, weekdays: weekdays);

final _products = [
  _summary(1, 'Viên kẽm'),
  _summary(2, 'Viên tổng hợp'),
  _summary(3, 'B-complex'),
  _summary(4, 'Magie glycinate'),
  _summary(5, 'Kẽm dự phòng'),
];

final _ingredients = {
  1: [_ing(1, 'zinc', 25, 'mg')],
  2: [_ing(2, 'zinc', 15, 'mg'), _ing(2, 'vitB6', 2, 'mg'), _ing(2, 'magnesium', 100, 'mg')],
  3: [_ing(3, 'zinc', 5, 'mg'), _ing(3, 'vitB6', 25, 'mg')],
  4: [_ing(4, 'magnesium', 200, 'mg')],
  5: [_ing(5, 'zinc', 50, 'mg')],
};

void main() {
  final useCase = ScheduleTotalsUseCase(testPack);

  ScheduleTotals totals(
    List<Schedule> schedules, {
    List<ProductSummary>? products,
    Map<int, List<ProductIngredient>>? ingredients,
    DriSubject? subject = _profile,
  }) => useCase(
    subject: subject,
    schedules: schedules,
    products: products ?? _products,
    ingredients: ingredients ?? _ingredients,
    today: _today,
  );

  List<ScheduleTotal> all(ScheduleTotals t) => [...t.over, ...t.nutrients, ...t.noTarget];
  NutrientTotal nutrient(ScheduleTotals t, String id) =>
      all(t).whereType<NutrientTotal>().singleWhere((n) => n.nutrientId == id);

  /// Các sản phẩm A, B, C… mỗi sản phẩm một bộ thành phần, uống mỗi ngày một khẩu phần.
  ScheduleTotals ofLabels(List<List<ProductIngredient>> labels) => totals(
    [for (final (i, _) in labels.indexed) _schedule(i + 1, i + 1)],
    products: [for (final (i, _) in labels.indexed) _summary(i + 1, String.fromCharCode(65 + i))],
    ingredients: {for (final (i, l) in labels.indexed) i + 1: l},
  );

  test('ba sản phẩm có lịch: mỗi chất đủ sản phẩm, sản phẩm nhiều nhất trước; chất vượt đứng riêng', () {
    final t = totals([_schedule(1, 1), _schedule(2, 2), _schedule(3, 3)]);
    final zinc = t.over.single;
    expect(zinc.nutrientId, 'zinc');
    expect(
      [for (final p in zinc.products) (p.name, p.perDay)],
      [('Viên kẽm', 25), ('Viên tổng hợp', 15), ('B-complex', 5)],
    );
    expect((zinc.amount, zinc.counted, zinc.ul, zinc.varies), (45, 45, 40, false));
    // Chất chỉ có trong một sản phẩm vẫn có.
    final mg = nutrient(t, 'magnesium');
    expect([for (final p in mg.products) p.name], ['Viên tổng hợp']);
    expect(mg.amount, 100);
    expect(mg.ul, 350);
    expect([for (final n in t.nutrients) n.key], ['magnesium', 'vitB6'], reason: 'thứ tự ở Hôm nay');
    expect(t.count, 3);
  });

  test('uống 2 giờ một ngày, mỗi giờ 1,5 khẩu phần: lượng bằng 3 khẩu phần, một dòng sản phẩm', () {
    final t = totals([_schedule(1, 4, servings: 1.5), _schedule(2, 4, servings: 1.5, hour: 20)]);
    final mg = nutrient(t, 'magnesium');
    expect(mg.amount, 600);
    expect(mg.products.single.perDay, 600);
  });

  test('với mọi chất, lượng và phần tính vào giới hạn của các sản phẩm cộng lại bằng tổng', () {
    final t = ofLabels([
      [_ing(1, 'folate', 680, 'ugDfe', folicAcidUg: 300), _ing(1, 'iron', 14, 'mg'), _ing(1, 'vitD', 25, 'ug')],
      [_ing(2, 'folate', 500, 'ugDfe', form: NutrientForm.naturalFolate), _ing(2, 'iron', 60, 'mg', isCompound: true)],
      [_ing(3, 'vitA', 1800, 'ugRae', form: NutrientForm.retinol), _ing(3, 'vitD', 20, 'ug')],
    ]);
    expect(t.count, greaterThanOrEqualTo(4));
    for (final n in all(t).whereType<NutrientTotal>()) {
      expect(n.products.fold<double>(0, (s, p) => s + p.perDay), closeTo(n.amount, 1e-9), reason: n.key);
      expect(n.products.fold<double>(0, (s, p) => s + p.counted), closeTo(n.counted, 1e-9), reason: n.key);
    }
    expect(nutrient(t, 'vitD').amount, 45);
  });

  test('chất vượt và số vượt khớp worstUlFlags, cho nhiều lịch, cả lịch theo thứ', () {
    final plans = <String, List<Schedule>>{
      'mỗi ngày': [_schedule(1, 1), _schedule(2, 2), _schedule(3, 3), _schedule(4, 4, servings: 2)],
      'theo thứ': [
        _schedule(1, 1, weekdays: 0x15),
        _schedule(2, 5, weekdays: 0x2A),
        _schedule(3, 4, servings: 2, weekdays: 0x40),
        _schedule(4, 2),
      ],
      'không vượt': [_schedule(2, 2)],
    };
    for (final MapEntry(key: name, value: schedules) in plans.entries) {
      final flags = ScheduleSafetyUseCase(testPack).worstUlFlags(
        profile: _profile,
        days: [
          for (var i = 14; i < 21; i++)
            [
              for (final s in schedules)
                if (s.runsOn('2026-12-$i')) s,
            ],
        ],
        products: _products,
        ingredients: _ingredients,
      );
      expect(
        [for (final t in totals(schedules).over) (t.limitId, t.counted, t.ul)],
        [for (final f in flags) (f.nutrientId, f.amount, f.ul)],
        reason: name,
      );
      expect(flags.isEmpty, name == 'không vượt');
    }
  });

  test('lịch theo thứ: số và sản phẩm là của ngày nhiều nhất', () {
    // Sản phẩm 5 chỉ thứ hai (bit 0).
    final zinc = nutrient(totals([_schedule(1, 1), _schedule(5, 5, weekdays: 1)]), 'zinc');
    expect((zinc.amount, zinc.varies), (75, true));
    expect(zinc.products, hasLength(2));
    // Hai lịch không bao giờ cùng ngày: chỉ sản phẩm của ngày nhiều hơn.
    final apart = nutrient(totals([_schedule(1, 1, weekdays: 2), _schedule(5, 5, weekdays: 1)]), 'zinc');
    expect((apart.amount, apart.varies), (50, true));
    expect(apart.products.single.name, 'Kẽm dự phòng');
  });

  test('lịch bắt đầu sau 3 ngày có tính, sau 10 ngày thì không; lịch đã kết thúc và sản phẩm lưu trữ không tính', () {
    final soon = totals([_schedule(4, 4, validFrom: '2026-12-17')]);
    expect((nutrient(soon, 'magnesium').amount, soon.varies), (200, true));
    for (final t in [
      totals([_schedule(4, 4, validFrom: '2026-12-24')]),
      totals([_schedule(4, 4, validTo: _today)]),
      totals([_schedule(4, 4)], products: [_products.first]),
      totals([]),
    ]) {
      expect((t.isEmpty, t.hasSchedules), (true, false));
    }
  });

  test('có lịch nhưng sản phẩm chưa có thành phần: không có chất, vẫn biết là có lịch', () {
    final t = totals([_schedule(1, 1)], ingredients: const {});
    expect((t.isEmpty, t.hasSchedules), (true, true));
  });

  test('người chưa so giới hạn: có tổng, không có giới hạn, không có chất vượt', () {
    final t = totals([_schedule(1, 1), _schedule(5, 5)], subject: null);
    expect(t.over, isEmpty);
    final zinc = nutrient(t, 'zinc');
    expect((zinc.amount, zinc.ul, zinc.over), (75, null, false));
  });

  group('phần tính vào giới hạn khác lượng của chất (kiểm toán 24/12/2026, D06)', () {
    test('folate: lượng theo µg DFE, giới hạn theo µg axit folic', () {
      final o = ofLabels([
        [_ing(1, 'folicAcid', 600, 'ug')],
        [_ing(2, 'folicAcid', 600, 'ug')],
      ]).over.single;
      expect((o.nutrientId, o.limitId), ('folate', 'folicAcid'));
      expect(testPack.nutrients[o.limitId]!.unit, 'ug');
      expect([for (final p in o.products) (p.perDay, p.counted)], [(1020, 600), (1020, 600)]);
      expect((o.amount, o.counted, o.ul, o.countedDiffers), (2040, 1200, 1000, true));
      expect(o.flag!.percentOver, closeTo(20, 1e-9));
    });

    test('phần tính của từng dạng', () {
      final cases = <String, (ProductIngredient, ProductIngredient, List<double>)>{
        'folate có một phần axit folic, và methylfolate': (
          _ing(1, 'folate', 680, 'ugDfe', folicAcidUg: 300),
          _ing(2, 'folate', 500, 'ugDfe', form: NutrientForm.naturalFolate),
          [300, 0],
        ),
        'retinol và beta-caroten': (
          _ing(1, 'vitA', 1800, 'ugRae', form: NutrientForm.retinol),
          _ing(2, 'vitA', 1500, 'ugRae', form: NutrientForm.betaCarotene),
          [1800, 0],
        ),
        'vitamin E tổng hợp và tự nhiên': (
          _ing(1, 'vitE', 400, 'iu', form: NutrientForm.synthetic2r),
          _ing(2, 'vitE', 15, 'mg', form: NutrientForm.natural2r),
          [400 * 1000 / 1100, 15],
        ),
        'canxi nguyên tố và canxi chưa rõ dạng': (
          _ing(1, 'calcium', 200, 'mg'),
          _ing(2, 'calcium', 500, 'mg', isCompound: true),
          [200, 500],
        ),
        'sắt nguyên tố và sắt chưa rõ dạng': (
          _ing(1, 'iron', 14, 'mg'),
          _ing(2, 'iron', 60, 'mg', isCompound: true),
          [14, 60],
        ),
      };
      for (final MapEntry(key: name, value: (a, b, expected)) in cases.entries) {
        final o =
            all(
                  ofLabels([
                    [a],
                    [b],
                  ]),
                ).single
                as NutrientTotal;
        expect(o.countedDiffers, isTrue, reason: name);
        final counted = {for (final p in o.products) p.name: p.counted};
        expect(counted['A'], closeTo(expected[0], 1e-9), reason: name);
        expect(counted['B'], closeTo(expected[1], 1e-9), reason: name);
        expect(testPack.nutrients[o.limitId]!.unit, anyOf('ug', 'mg'), reason: '$name: không mang đơn vị quy đổi');
      }
    });

    test('phần tính bằng đúng lượng thì không cần ghi thêm', () {
      final cases = <String, (ProductIngredient, ProductIngredient)>{
        'kẽm': (_ing(1, 'zinc', 25, 'mg'), _ing(2, 'zinc', 15, 'mg')),
        'niacin': (_ing(1, 'niacin', 20, 'mg'), _ing(2, 'niacin', 16, 'mg')),
        'retinol': (
          _ing(1, 'vitA', 900, 'ugRae', form: NutrientForm.retinol),
          _ing(2, 'vitA', 600, 'ugRae', form: NutrientForm.retinol),
        ),
        'không có giới hạn': (_ing(1, 'vitB12', 500, 'ug'), _ing(2, 'vitB12', 25, 'ug')),
      };
      for (final MapEntry(key: name, value: (a, b)) in cases.entries) {
        final o =
            all(
                  ofLabels([
                    [a],
                    [b],
                  ]),
                ).single
                as NutrientTotal;
        expect(o.countedDiffers, isFalse, reason: name);
        expect(o.atLeast, isFalse, reason: name);
        expect(o.counted, o.amount, reason: name);
        expect(o.ul == null, name == 'không có giới hạn');
      }
    });
  });

  // Kiểm toán dinh dưỡng 24/12/2026 (D18).
  test('hợp chất chưa rõ dạng: sản phẩm "chưa rõ lượng", tổng là mức ít nhất, vẫn tính vào giới hạn', () {
    final mg = nutrient(
      ofLabels([
        [_ing(1, 'magnesium', 100, 'mg')],
        [_ing(2, 'magnesium', 400, 'mg', isCompound: true)],
      ]),
      'magnesium',
    );
    expect(
      [for (final p in mg.products) (p.name, p.perDay, p.counted, p.unknown)],
      [('A', 100, 100, false), ('B', 0, 400, true)],
    );
    expect((mg.amount, mg.atLeast, mg.counted, mg.flag?.amount), (100, true, 500, 500));

    final only = nutrient(
      ofLabels([
        [_ing(1, 'magnesium', 100, 'mg', isCompound: true)],
      ]),
      'magnesium',
    );
    expect((only.amount, only.atLeast), (0, true));
  });

  group('chất ghi theo tên trên nhãn', () {
    test('creatine ở hai sản phẩm, g và mg: một dòng cộng lại, ở nhóm không có mức khuyến nghị', () {
      final t = ofLabels([
        [_ing(1, null, 5, 'g', freeName: 'Creatine')],
        [_ing(2, null, 5000, 'mg', freeName: 'creatine ')],
      ]);
      final c = t.noTarget.single as FreeNameTotal;
      expect((c.name, c.unit, c.amount), ('Creatine', 'g', 10));
      expect(c.products, hasLength(2));
      expect(t.count, 1);
    });

    test('cùng tên nhưng đơn vị không đổi được cho nhau: hai dòng', () {
      final t = ofLabels([
        [_ing(1, null, 100, 'mg', freeName: 'Lutein')],
        [_ing(2, null, 20, 'iu', freeName: 'Lutein')],
      ]);
      expect([for (final f in t.noTarget.cast<FreeNameTotal>()) (f.unit, f.amount)], [('mg', 100), ('iu', 20)]);
      expect({for (final f in t.noTarget) f.key}, hasLength(2));
    });

    test('EPA và DHA cộng thành một dòng, sau omega-3; dòng calo, đường, chất béo không tính', () {
      final t = ofLabels([
        [
          _ing(1, null, 360, 'mg', freeName: 'EPA'),
          _ing(1, null, 240, 'mg', freeName: 'DHA'),
          _ing(1, null, 10, 'g', freeName: 'Total Sugars'),
          _ing(1, null, 15, 'kcal', freeName: 'Calories'),
          _ing(1, 'vitD', 25, 'ug'),
          _ing(1, 'sodium', 50, 'mg'),
        ],
      ]);
      expect([for (final n in t.nutrients) n.key], ['vitD', 'epaDha', 'sodium']);
      expect(t.nutrients[1].amount, 600);
      expect(t.noTarget, isEmpty);
    });
  });
}
