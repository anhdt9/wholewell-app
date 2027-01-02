// So số viên trên nhãn đang lưu với thư viện nhãn (docs/specs/so-vien-thuc-uong.md, mục 3): chỉ nhắc khi cùng lượng mọi
// chất mà khác số viên; kèm lượng của một lần uống (dòng kết quả dưới ô số viên).
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/dsld_repository.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/label_serving.dart';
import 'package:wholewell/domain/use_cases/schedule_totals_use_case.dart';
import 'package:wholewell/domain/use_cases/serving_check_use_case.dart';

import '../../testing/fakes/fake_dsld_repository.dart';
import '../../testing/label_serving_samples.dart';
import '../helpers/pump_app.dart';

ServingMismatch? _check(Product p, {List<ProductIngredient>? saved, List<DsldProductDetail>? labels}) =>
    servingMismatch(p, saved ?? savedFrom(calciumLabel()), labels ?? [calciumLabel()], testPack);

/// Thành phần lưu từ nhãn [label] như khi thêm sản phẩm từ thư viện.
List<ProductIngredient> savedFrom(DsldProductDetail label) => savedIngredientsOf(label, testPack);

Product _product(double units, {CountUnit unit = CountUnit.capsule, bool checked = false, bool archived = false}) =>
    Product(1, 'Canxi', unit, units, barcode: calciumBarcode, servingChecked: checked, archived: archived);

void main() {
  test('lưu 4 viên, thư viện ghi 1 viên, cùng lượng: báo tính thấp hơn; ngược lại báo cao hơn; trùng thì thôi', () {
    final m = _check(_product(4))!;
    expect((m.labelUnits, m.savedUnits, m.countsLess), (1, 4, true));
    final more = _check(_product(1), labels: [calciumLabel(serving: '2 Capsule(s)')])!;
    expect((more.labelUnits, more.savedUnits, more.countsLess), (2, 1, false));
    expect(_check(_product(1)), isNull);
  });

  test('đã chọn giữ, đã lưu trữ, không có nhãn: không nhắc', () {
    expect(_check(_product(4, checked: true)), isNull);
    expect(_check(_product(4, archived: true)), isNull);
    expect(_check(_product(4), labels: const []), isNull);
  });

  test('viên nén, viên nang, viên nang mềm là cùng đơn vị; viên và g thì không so', () {
    expect(_check(_product(4, unit: CountUnit.tablet)), isNotNull);
    expect(_check(_product(4, unit: CountUnit.g)), isNull);
  });

  test('lượng đã sửa tay, thiếu hay thừa một chất: không nhắc', () {
    final saved = savedFrom(calciumLabel());
    expect(_check(_product(4), saved: savedFrom(calciumLabel(calcium: '250'))), isNull);
    expect(_check(_product(4), saved: [saved.first]), isNull);
    expect(_check(_product(4), saved: saved, labels: [calciumLabel(vitaminD: null)]), isNull);
    expect(_check(_product(4), saved: const []), isNull);
  });

  test('một mã có nhiều phiên bản nhãn: có bản trùng số đang lưu hay các bản không thống nhất thì không nhắc', () {
    expect(
      _check(
        _product(4),
        labels: [
          calciumLabel(),
          calciumLabel(serving: '4 Capsule(s)'),
        ],
      ),
      isNull,
    );
    expect(
      _check(
        _product(4),
        labels: [
          calciumLabel(),
          calciumLabel(serving: '2 Capsule(s)'),
        ],
      ),
      isNull,
    );
    expect(
      _check(
        _product(4),
        labels: [
          calciumLabel(),
          calciumLabel(calcium: '500'),
        ],
      ),
      isNotNull,
    );
  });

  test('sản phẩm chỉ có chất không có mức tham chiếu: so theo tên và lượng', () {
    final label = creatineLabel();
    final mapped = DsldIngredientMapper.mapProduct(label, testPack);
    expect((mapped.suggestedCountUnit, mapped.suggestedUnitsPerServing), (CountUnit.capsule, 2));
    final p = _product(4);
    expect(_check(p, saved: savedFrom(label), labels: [label])?.labelUnits, 2);
    expect(
      _check(
        p,
        saved: savedFrom(creatineLabel(amount: '900')),
        labels: [label],
      ),
      isNull,
    );
  });

  test('gam trên nhãn làm tròn: lệch trong 5% là cùng số', () {
    final label = creatineLabel(serving: '5.2 Gram(s)');
    final saved = savedFrom(label);
    Product grams(double g) => Product(1, 'Creatine', CountUnit.g, g, barcode: '1');
    expect(_check(grams(5), saved: saved, labels: [label]), isNull);
    expect(_check(grams(10), saved: saved, labels: [label])?.labelUnits, 5.2);
  });

  test('ServingCheckUseCase: tra thư viện một lần cho mỗi nội dung; thư viện chưa mở thì để lần sau', () async {
    final dsld = _CountingDsld({calciumBarcode: calciumLabel()})..available = false;
    final check = ServingCheckUseCase(dsld, testPack);
    final saved = savedFrom(calciumLabel());
    expect(await check(_product(4), saved), isNull);
    expect(dsld.lookups, 0);
    dsld.available = true;
    expect(await check(_product(4), saved), isNotNull);
    expect(await check(_product(4), List.of(saved)), isNotNull);
    expect(dsld.lookups, 1);
    expect(await check(_product(1), saved), isNull);
    expect(dsld.lookups, 2);
    expect(await check(const Product(2, 'Không mã', CountUnit.capsule, 4), saved), isNull);
    expect(dsld.lookups, 2);
  });

  test('lượng một lần uống: 2 viên của nhãn 1 viên là gấp đôi; 1 viên của nhãn 2 viên là một nửa', () {
    final useCase = ScheduleTotalsUseCase(testPack);
    Map<String, double> amounts(double servings) => {
      for (final t in useCase.ofDose(savedFrom(calciumLabel()), servings))
        if (t is NutrientTotal) t.nutrientId: t.amount,
    };
    expect(amounts(2), {'calcium': 400, 'vitD': closeTo(5, 1e-9)});
    expect(amounts(0.5), {'calcium': 100, 'vitD': closeTo(1.25, 1e-9)});
  });
}

class _CountingDsld extends FakeDsldRepository {
  _CountingDsld(super.byBarcode);
  int lookups = 0;

  @override
  Future<List<DsldProductDetail>> matchesByBarcode(String barcode) {
    lookups++;
    return super.matchesByBarcode(barcode);
  }
}
