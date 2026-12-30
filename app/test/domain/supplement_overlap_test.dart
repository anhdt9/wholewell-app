// Mục "Cũng có trong sản phẩm khác" ở Chi tiết sản phẩm (đặc tả overlap-and-food-preview): use case.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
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
