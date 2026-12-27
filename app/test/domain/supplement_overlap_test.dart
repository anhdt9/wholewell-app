// Chất có trong nhiều sản phẩm đang có lịch (đặc tả overlap-and-food-preview): use case.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';
import 'package:wholewell/domain/use_cases/supplement_overlap_use_case.dart';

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
  String nutrientId,
  double amount,
  String unit, {
  String form = NutrientForm.unknown,
  bool isCompound = false,
  double? folicAcidUg,
}) => ProductIngredient(
  id: _ingId++,
  productId: productId,
  nutrientId: nutrientId,
  freeName: null,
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

Schedule _schedule(int id, int productId, {double servings = 1, int weekdays = allWeekdays, String? validTo}) =>
    Schedule(id, productId, 8 * 60, servings, '2026-12-01', validTo, weekdays: weekdays);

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
  final useCase = SupplementOverlapUseCase(testPack);

  List<NutrientOverlap> overlaps(List<Schedule> schedules, {List<ProductSummary>? products}) => useCase.byNutrient(
    profile: _profile,
    schedules: schedules,
    products: products ?? _products,
    ingredients: _ingredients,
    today: _today,
  );

  test('ba sản phẩm có lịch cùng có kẽm: một thẻ kẽm đủ ba sản phẩm, tổng khớp cờ của lịch, vượt đứng đầu', () {
    final schedules = [_schedule(1, 1), _schedule(2, 2), _schedule(3, 3)];
    final list = overlaps(schedules);
    final zinc = list.firstWhere((o) => o.nutrientId == 'zinc');
    expect([for (final p in zinc.products) p.name], ['Viên kẽm', 'Viên tổng hợp', 'B-complex']);
    expect([for (final p in zinc.products) p.perDay], [25, 15, 5]);
    expect(zinc.total, 45);
    expect(zinc.over, isTrue);
    expect(zinc.varies, isFalse);
    final flag = ScheduleSafetyUseCase(testPack)
        .ulFlags(profile: _profile, schedules: schedules, products: _products, ingredients: _ingredients)
        .firstWhere((f) => f.nutrientId == 'zinc');
    expect(zinc.total, flag.amount);
    expect(zinc.ul, flag.ul);
    expect(list.first.nutrientId, 'zinc', reason: 'chất vượt giới hạn đứng đầu');
    expect(list.map((o) => o.nutrientId), contains('vitB6'));
  });

  test('sản phẩm không có lịch, đã lưu trữ hoặc lịch đã kết thúc không tính', () {
    // Sản phẩm 5 không có lịch; sản phẩm 3 lịch kết thúc hôm qua; sản phẩm 2 đã lưu trữ.
    final list = overlaps(
      [_schedule(1, 1), _schedule(2, 2), _schedule(3, 3, validTo: _today)],
      products: [for (final p in _products) p.product.id == 2 ? _summary(2, 'Viên tổng hợp', archived: true) : p]
          .where((p) => !p.product.archived)
          .toList(),
    );
    expect(list, isEmpty);
  });

  test('magie trùng giữa hai sản phẩm: tổng chỉ gồm bổ sung, ghi phạm vi chỉ tính bổ sung', () {
    final list = overlaps([_schedule(2, 2), _schedule(4, 4, servings: 2)]);
    final mg = list.firstWhere((o) => o.nutrientId == 'magnesium');
    expect(mg.total, 500);
    expect(mg.scope, OverlapUlScope.supplement);
    expect(mg.over, isTrue);
  });

  test('lịch theo thứ: lấy ngày nhiều nhất và đánh dấu số khác nhau theo ngày', () {
    // Sản phẩm 5 chỉ thứ hai (bit 0).
    final list = overlaps([_schedule(1, 1), _schedule(5, 5, weekdays: 1)]);
    final zinc = list.single;
    expect(zinc.total, 75);
    expect(zinc.varies, isTrue);
  });

  group('phần tính vào giới hạn khác lượng của chất (kiểm toán 24/12/2026, D06)', () {
    /// Thẻ duy nhất của hai sản phẩm A (mã 1) và B (mã 2), mỗi sản phẩm một dòng, uống mỗi ngày một khẩu phần.
    NutrientOverlap card(ProductIngredient a, ProductIngredient b) {
      final list = useCase.byNutrient(
        profile: _profile,
        schedules: [_schedule(1, 1), _schedule(2, 2)],
        products: [_summary(1, 'A'), _summary(2, 'B')],
        ingredients: {
          1: [a],
          2: [b],
        },
        today: _today,
      );
      return list.single;
    }

    List<double> perDay(NutrientOverlap o) => [for (final p in o.products) p.perDay];
    List<double> counted(NutrientOverlap o) => [for (final p in o.products) p.counted];

    test('folate: lượng theo µg DFE, tổng và giới hạn theo µg axit folic', () {
      final o = card(_ing(1, 'folicAcid', 600, 'ug'), _ing(2, 'folicAcid', 600, 'ug'));
      expect(o.nutrientId, 'folate');
      expect(o.limitId, 'folicAcid');
      expect(testPack.nutrients[o.nutrientId]!.unit, 'ug_DFE');
      expect(testPack.nutrients[o.limitId]!.unit, 'ug');
      expect(perDay(o), [1020, 1020]);
      expect(counted(o), [600, 600]);
      expect(o.countedDiffers, isTrue);
      expect(o.total, 1200);
      expect(o.ul, 1000);
      expect(o.flag!.percentOver, closeTo(20, 1e-9));
      expect(o.scope, OverlapUlScope.folicAcid);
    });

    test('phần tính vào giới hạn của các sản phẩm cộng lại đúng bằng tổng', () {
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
        final o = card(a, b);
        expect([for (final p in o.products) p.name], ['A', 'B'], reason: name);
        expect(o.countedDiffers, isTrue, reason: name);
        for (final (i, v) in counted(o).indexed) {
          expect(v, closeTo(expected[i], 1e-9), reason: '$name, sản phẩm ${o.products[i].name}');
        }
        expect(counted(o).reduce((x, y) => x + y), closeTo(o.total, 1e-9), reason: name);
        final unit = testPack.nutrients[o.limitId]!.unit;
        expect(unit, anyOf('ug', 'mg'), reason: '$name: tổng không mang đơn vị quy đổi (DFE, RAE)');
      }
    });

    test('sản phẩm chỉ có phần tính vào giới hạn vẫn có dòng, để cộng lại đúng bằng tổng', () {
      // Magie ghi theo hợp chất chưa rõ dạng (dữ liệu cũ): không đổi được ra lượng magie, vẫn tính vào giới hạn.
      final o = useCase
          .byNutrient(
            profile: _profile,
            schedules: [_schedule(1, 1), _schedule(2, 2), _schedule(3, 3)],
            products: [_summary(1, 'A'), _summary(2, 'B'), _summary(3, 'C')],
            ingredients: {
              1: [_ing(1, 'magnesium', 100, 'mg')],
              2: [_ing(2, 'magnesium', 50, 'mg')],
              3: [_ing(3, 'magnesium', 400, 'mg', isCompound: true), _ing(3, 'zinc', 5, 'mg')],
            },
            today: _today,
          )
          .single;
      expect(
        [for (final p in o.products) (p.name, p.perDay, p.counted)],
        [('A', 100, 100), ('B', 50, 50), ('C', 0, 400)],
      );
      expect(o.countedDiffers, isTrue);
      expect(o.total, 550);
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D18).
    test('sản phẩm chỉ có magie ghi theo hợp chất chưa rõ dạng vẫn tính là trùng, tổng khớp cờ của lịch', () {
      for (final others in [
        [_ing(1, 'magnesium', 100, 'mg')],
        [_ing(1, 'magnesium', 100, 'mg', isCompound: true)],
      ]) {
        final o = useCase
            .byNutrient(
              profile: _profile,
              schedules: [_schedule(1, 1), _schedule(2, 2)],
              products: [_summary(1, 'A'), _summary(2, 'B')],
              ingredients: {
                1: others,
                2: [_ing(2, 'magnesium', 400, 'mg', isCompound: true)],
              },
              today: _today,
            )
            .single;
        expect(o.nutrientId, 'magnesium');
        expect({for (final p in o.products) p.name: p.counted}, {'A': 100, 'B': 400});
        expect(o.total, 500);
        expect(o.flag?.amount, 500);
      }
    });

    test('phần tính vào giới hạn bằng đúng lượng thì không cần ghi thêm', () {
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
        final o = card(a, b);
        expect(o.countedDiffers, isFalse, reason: name);
        expect(counted(o), perDay(o), reason: name);
        expect(perDay(o).reduce((x, y) => x + y), o.total, reason: name);
      }
      final b12 = card(_ing(1, 'vitB12', 500, 'ug'), _ing(2, 'vitB12', 25, 'ug'));
      expect(b12.limitId, 'vitB12');
      expect(b12.ul, isNull);
    });

    test('chi tiết sản phẩm: nhãn ghi "axit folic" vẫn thấy trùng folate, ở cả hai phía', () {
      final folicAcid = [_ing(1, 'folicAcid', 400, 'ug')];
      final folate = [_ing(2, 'folate', 500, 'ugDfe')];
      List<ProductOverlap> detail(int id, Map<int, List<ProductIngredient>> ingredients) => useCase.forProduct(
        productId: id,
        profile: _profile,
        schedules: [_schedule(1, 1), _schedule(2, 2)],
        products: [_summary(1, 'A'), _summary(2, 'B')],
        ingredients: ingredients,
        today: _today,
      );
      for (final (id, ingredients, other) in [
        (1, {1: folicAcid, 2: folicAcid}, 680),
        (1, {1: folicAcid, 2: folate}, 500),
        (2, {1: folicAcid, 2: folate}, 680),
        (1, {1: folate, 2: folate}, 500),
      ]) {
        final o = detail(id, ingredients).single;
        expect(o.nutrientId, 'folate');
        expect(o.others.single.perServing, closeTo(other, 1e-9));
      }
    });
  });

  test('chi tiết sản phẩm: chất trùng với sản phẩm khác đang có lịch, kèm lượng mỗi khẩu phần', () {
    final schedules = [_schedule(2, 2), _schedule(3, 3)];
    final forB = useCase.forProduct(
      productId: 3,
      profile: _profile,
      schedules: schedules,
      products: _products,
      ingredients: _ingredients,
      today: _today,
    );
    // Cả hai chất có giới hạn: theo tên (Kẽm trước Vitamin B6).
    expect([for (final o in forB) o.nutrientId], ['zinc', 'vitB6']);
    expect(forB.last.others.single.name, 'Viên tổng hợp');
    expect(forB.last.others.single.perServing, 2);
    // Sản phẩm không có lịch: không có mục.
    expect(
      useCase.forProduct(
        productId: 1,
        profile: _profile,
        schedules: schedules,
        products: _products,
        ingredients: _ingredients,
        today: _today,
      ),
      isEmpty,
    );
  });
}
