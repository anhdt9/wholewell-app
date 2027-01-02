/// So số viên trên nhãn đang lưu (`Product.unitsPerServing`) với thư viện nhãn NIH DSLD (đặc tả so-vien-thuc-uong, mục
/// 3): cùng mã vạch, cùng lượng của mọi chất mà khác số viên thì sản phẩm đang tính lượng chất sai. Chỉ so, không sửa.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'added_sugar.dart';
import 'dsld_ingredient_mapper.dart';
import 'fold_text.dart';
import 'nutrient_groups.dart' show convertLabelAmount, isSupplementFreeName;
import 'supplement_ingredient_helper.dart';
import 'use_cases/schedule_totals_use_case.dart';

/// Số viên trên nhãn đang lưu khác thư viện nhãn.
class ServingMismatch {
  const ServingMismatch({required this.labelUnits, required this.savedUnits});

  /// Số đơn vị mà thư viện nhãn tính lượng cho.
  final double labelUnits;

  /// Số đơn vị sản phẩm đang lưu.
  final double savedUnits;

  /// App đang tính lượng chất thấp hơn nhãn.
  bool get countsLess => savedUnits > labelUnits;
}

/// Viên nén, viên nang, viên nang mềm cùng là "viên".
bool isPillUnit(CountUnit u) => u == CountUnit.tablet || u == CountUnit.capsule || u == CountUnit.softgel;

/// Đơn vị đo (ml, g), khác đơn vị đếm.
bool isMeasuredUnit(CountUnit u) => u == CountUnit.ml || u == CountUnit.g;

/// Thành phần như đã lưu của các dòng [drafts] (để xem trước lượng trước khi lưu).
List<ProductIngredient> ingredientsOfDrafts(List<IngredientDraft> drafts) => [
  for (final d in drafts)
    ProductIngredient(
      id: 0,
      productId: 0,
      nutrientId: d.nutrientId,
      freeName: d.freeName,
      form: d.form,
      amountPerServing: d.amountPerServing,
      unit: d.unit,
      labelAmount: d.labelAmount,
      labelUnit: d.labelUnit,
      isCompound: d.isCompound,
      origin: d.origin,
      confirmed: d.confirmed,
      folicAcidUg: d.folicAcidUg,
      labelForm: d.labelForm,
    ),
];

/// Sản phẩm [product] với thành phần [ingredients] so với các nhãn [labels] cùng mã vạch. null khi không có nhãn nào
/// cùng đơn vị đếm và cùng lượng chất, khi một nhãn như vậy trùng số viên, khi các nhãn đó không thống nhất, hay khi
/// người dùng đã chọn giữ số đang lưu.
ServingMismatch? servingMismatch(
  Product product,
  List<ProductIngredient> ingredients,
  Iterable<DsldProductDetail> labels,
  ReferencePack pack,
) {
  if (product.servingChecked || product.archived) return null;
  // Không có chất nào biết lượng thì số viên không làm sai con số nào, và thẻ nhắc cũng không có lượng để nêu.
  if (!ScheduleTotalsUseCase(pack).ofDose(ingredients, 1).any((t) => !t.atLeast && t.amount > 0)) return null;
  double? labelUnits;
  for (final label in labels) {
    final mapped = DsldIngredientMapper.mapProduct(label, pack);
    final units = mapped.suggestedUnitsPerServing;
    if (units == null || units <= 0 || !_sameKind(mapped.suggestedCountUnit, product.countUnit)) continue;
    if (!_sameAmounts(ingredients, _linesOf(mapped, pack), pack)) continue;
    if (_sameUnits(units, product.unitsPerServing, product.countUnit)) return null;
    if (labelUnits != null && labelUnits != units) return null;
    labelUnits = units;
  }
  return labelUnits == null ? null : ServingMismatch(labelUnits: labelUnits, savedUnits: product.unitsPerServing);
}

/// Phiên bản nhãn của sản phẩm trong các nhãn [labels] cùng mã vạch: bản trùng lượng mọi chất và số đơn vị, rồi bản chỉ
/// trùng lượng, rồi bản đầu (đặc tả dung-nhu-nhan, mục 1); null khi không có nhãn nào.
DsldProductDetail? labelVersionOf(
  Product product,
  List<ProductIngredient> ingredients,
  List<DsldProductDetail> labels,
  ReferencePack pack,
) {
  if (labels.length < 2) return labels.firstOrNull;
  DsldProductDetail? sameAmounts;
  for (final label in labels) {
    final mapped = DsldIngredientMapper.mapProduct(label, pack);
    if (!_sameAmounts(ingredients, _linesOf(mapped, pack), pack)) continue;
    final units = mapped.suggestedUnitsPerServing;
    if (units != null &&
        _sameKind(mapped.suggestedCountUnit, product.countUnit) &&
        _sameUnits(units, product.unitsPerServing, product.countUnit)) {
      return label;
    }
    sameAmounts ??= label;
  }
  return sameAmounts ?? labels.first;
}

/// Thành phần app đọc từ nhãn [mapped], như khi người dùng xác nhận mọi dòng.
List<ProductIngredient> _linesOf(DsldMappedProduct mapped, ReferencePack pack) => ingredientsOfDrafts([
  for (final l in mapped.ingredients)
    if (l.labelUnit case final unit?)
      SupplementIngredientHelper.toDraft(
        pack,
        nutrientId: l.nutrientId,
        freeName: l.freeName,
        form: l.form,
        labelAmount: l.labelAmount,
        labelUnit: unit,
        isCompound: l.isCompound,
        origin: l.origin,
        confirmed: true,
        folicAcidUg: l.folicAcidUg,
        labelForm: l.labelForm,
      ),
]);

bool _sameKind(CountUnit a, CountUnit b) => a == b || (isPillUnit(a) && isPillUnit(b));

/// Gam, ml trên nhãn thường được làm tròn (30,4 g thành 30 g): lệch trong 5% là cùng số.
bool _sameUnits(double a, double b, CountUnit unit) => (a - b).abs() <= (isMeasuredUnit(unit) ? 0.05 * a : 1e-6 * a);

/// Vi chất của hai bên trùng nhau về chất và lượng; sản phẩm không có vi chất nào (creatine…) thì so chất ghi theo tên.
bool _sameAmounts(List<ProductIngredient> saved, List<ProductIngredient> label, ReferencePack pack) {
  final a = _nutrients(saved, pack);
  final b = _nutrients(label, pack);
  if (a.isEmpty && b.isEmpty) {
    final x = _freeNames(saved);
    final y = _freeNames(label);
    return x.isNotEmpty &&
        x.length == y.length &&
        x.entries.every((e) {
          final other = y[e.key];
          final converted = other == null ? null : convertLabelAmount(other.$1, other.$2, e.value.$2);
          return converted != null && _close(e.value.$1, converted);
        });
  }
  return a.length == b.length &&
      a.entries.every((e) {
        final other = b[e.key];
        return other != null && (_sameLines(e.value, other) || _sameConverted(e.value, other));
      });
}

bool _close(double a, double b) => (a - b).abs() <= 0.01 * (a > b ? a : b);

Map<String, List<ProductIngredient>> _nutrients(List<ProductIngredient> lines, ReferencePack pack) {
  final out = <String, List<ProductIngredient>>{};
  for (final l in lines) {
    final id = l.nutrientId;
    if (id == null || isAddedSugar(id) || (l.labelAmount ?? 0) <= 0) continue;
    final def = pack.nutrients[id];
    if (def == null || def.group == 'macro') continue;
    (out[id] ??= []).add(l);
  }
  return out;
}

bool _sameLines(List<ProductIngredient> a, List<ProductIngredient> b) {
  if (a.length != b.length) return false;
  List<(double, String?)> sorted(List<ProductIngredient> l) =>
      [for (final i in l) (i.labelAmount!, i.labelUnit)]..sort((x, y) => x.$1.compareTo(y.$1));
  final (x, y) = (sorted(a), sorted(b));
  for (var i = 0; i < x.length; i++) {
    if (!_close(x[i].$1, y[i].$1) || x[i].$2 != y[i].$2) return false;
  }
  return true;
}

/// Cùng lượng sau khi đổi đơn vị (nhãn ghi cả 10 mcg và 400 IU).
bool _sameConverted(List<ProductIngredient> a, List<ProductIngredient> b) {
  double? sum(List<ProductIngredient> l) {
    var s = 0.0;
    for (final i in l) {
      final v = i.amountPerServing;
      if (v == null || i.isCompound) return null;
      s += v;
    }
    return s;
  }

  final (x, y) = (sum(a), sum(b));
  return x != null && y != null && x > 0 && _close(x, y);
}

Map<String, (double, String)> _freeNames(List<ProductIngredient> lines) => {
  for (final l in lines)
    if (l.freeName?.trim() case final name? when name.isNotEmpty && isSupplementFreeName(name))
      if ((l.labelAmount, l.labelUnit) case (final amount?, final unit?) when amount > 0)
        foldVietnamese(name): (amount, unit),
};
