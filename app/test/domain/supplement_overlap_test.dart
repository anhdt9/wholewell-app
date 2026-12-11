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

ProductIngredient _ing(int productId, String nutrientId, double amount, String unit) => ProductIngredient(
  id: _ingId++,
  productId: productId,
  nutrientId: nutrientId,
  freeName: null,
  form: 'unknown',
  amountPerServing: amount,
  unit: unit,
  labelAmount: amount,
  labelUnit: unit,
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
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
