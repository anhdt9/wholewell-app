// Độ tinh khiết dầu cá (docs/specs/omega3-purity.md, phương án A): EPA + DHA chia cho số lớn hơn giữa dầu cá và tổng
// chất béo trên nhãn; chỉ tính, không đánh giá.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/omega3_purity.dart';

var _id = 0;

ProductIngredient _line(String name, double? amount, String? unit, {String? nutrientId}) => ProductIngredient(
  id: ++_id,
  productId: 1,
  nutrientId: nutrientId,
  freeName: nutrientId == null ? name : null,
  form: 'unknown',
  amountPerServing: amount,
  unit: unit,
  labelAmount: amount,
  labelUnit: unit,
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

Omega3Purity _ok(List<ProductIngredient> lines) => omega3Purity(lines)! as Omega3Purity;

void main() {
  test('mẫu số là số lớn hơn giữa Fish Oil và Total Fat: 600 trong 1.200 là 50%', () {
    final p = _ok([
      _line('EPA', 360, 'mg'),
      _line('DHA', 240, 'mg'),
      _line('Fish Oil', 1000, 'mg'),
      _line('Total Fat', 1.2, 'g'),
    ]);
    expect((p.epaDhaMg, p.oilMg, p.oilSource, p.percent), (600.0, 1200.0, Omega3OilSource.totalFat, 50));
    expect((p.hasEpa, p.hasDha), (true, true));
  });

  test('đơn vị g, mg, µg lẫn lộn vẫn đổi đúng về mg', () {
    final p = _ok([
      _line('EPA (Eicosapentaenoic Acid)', 0.36, 'g'),
      _line('DHA (Docosahexaenoic Acid)', 240000, 'µg'),
      _line('Fish Oil Concentrate', 1000, 'mg'),
    ]);
    expect((p.epaDhaMg, p.oilMg, p.oilSource, p.percent), (600.0, 1000.0, Omega3OilSource.fishOil, 60));
  });

  test('tên tiếng Việt, có hay không dấu, và dấu rời đều nhận', () {
    final p = _ok([_line('EPA', 300, 'mg'), _line('Dầu cá', 1000, 'mg')]);
    expect((p.percent, p.oilSource), (30, Omega3OilSource.fishOil));
    final noAccent = _ok([_line('DHA', 500, 'mg'), _line('Tong chat beo', 1000, 'mg')]);
    expect((noAccent.percent, noAccent.oilSource), (50, Omega3OilSource.totalFat));
    // "dầu cá" viết bằng dấu rời (NFD).
    final nfd = _ok([_line('EPA', 250, 'mg'), _line('dầu cá', 1000, 'mg')]);
    expect(nfd.percent, 25);
  });

  test('chỉ có EPA hay chỉ có DHA: tính phần có, ghi nhận có dòng nào', () {
    final p = _ok([_line('DHA', 500, 'mg'), _line('Fish Oil', 1000, 'mg')]);
    expect((p.hasEpa, p.hasDha, p.percent), (false, true, 50));
  });

  test('dòng ghi chung "EPA + DHA" tính một lần, cả hai', () {
    final p = _ok([_line('Total EPA + DHA', 700, 'mg'), _line('Fish Oil', 1000, 'mg')]);
    expect((p.hasEpa, p.hasDha, p.epaDhaMg, p.percent), (true, true, 700.0, 70));
  });

  test('chỉ có Fish Oil hay chỉ có Total Fat thì dùng cái có', () {
    expect(_ok([_line('EPA', 400, 'mg'), _line('Total Fat', 1, 'g')]).oilSource, Omega3OilSource.totalFat);
    expect(_ok([_line('EPA', 400, 'mg'), _line('Fish oil', 1, 'g')]).oilSource, Omega3OilSource.fishOil);
  });

  test('không tính được: thiếu dầu, đơn vị lạ, số không khớp', () {
    Omega3PurityIssue issue(List<ProductIngredient> lines) => (omega3Purity(lines)! as Omega3PurityUnavailable).issue;
    expect(issue([_line('EPA', 360, 'mg'), _line('DHA', 240, 'mg')]), Omega3PurityIssue.noOil);
    expect(issue([_line('EPA', 360, 'mg'), _line('Fish Oil', 0, 'mg')]), Omega3PurityIssue.noOil);
    expect(issue([_line('EPA', 360, 'IU'), _line('Fish Oil', 1000, 'mg')]), Omega3PurityIssue.unknownUnit);
    expect(issue([_line('EPA', null, null), _line('Fish Oil', 1000, 'mg')]), Omega3PurityIssue.unknownUnit);
    expect(
      issue([_line('EPA', 900, 'mg'), _line('DHA', 600, 'mg'), _line('Fish Oil', 1000, 'mg')]),
      Omega3PurityIssue.mismatch,
    );
  });

  test('sản phẩm không có dòng EPA hay DHA: không có thẻ; dòng có mã chất bỏ qua; tên có chữ "epa" lẫn không tính', () {
    expect(omega3Purity([_line('Fish Oil', 1000, 'mg'), _line('Vitamin E', 10, 'mg')]), isNull);
    expect(omega3Purity([_line('ALA', 500, 'mg', nutrientId: 'ala')]), isNull);
    expect(omega3Purity([_line('Sepal extract', 100, 'mg'), _line('Fish Oil', 1000, 'mg')]), isNull);
  });
}
