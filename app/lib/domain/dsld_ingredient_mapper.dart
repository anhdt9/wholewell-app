/// Chuyển đổi bản ghi [DsldProductDetail] từ NIH DSLD sang danh sách dòng xác nhận và gợi ý sản phẩm.
library;

import 'package:dsld_library/dsld_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'models/editable_ingredient.dart';
import 'models/uncounted_ingredient.dart';
import 'label_unit_text.dart';
import 'added_sugar.dart';
import 'dsld_label_table.dart';
import 'supplement_ingredient_helper.dart';
import 'supplement_label_parser.dart';

class DsldMappedProduct {
  final String displayName;
  final String barcode;
  final CountUnit suggestedCountUnit;

  /// Null khi nhãn ghi khẩu phần theo thìa hoặc muỗng mà không ghi số gam: người dùng tự nhập.
  final double? suggestedUnitsPerServing;

  /// Số còn lại gợi ý cho hộp đầu: số lượng tịnh trên nhãn khi đơn vị của nó là viên như đơn vị đếm gợi ý (đặc tả
  /// ux-thao-tac-2026-12-18, mục 6); null khi không khớp (mL, g, oz…) hay nhãn không ghi.
  final double? suggestedBoxRemaining;
  final List<EditableIngredient> ingredients;

  /// Chất có trên nhãn mà nhãn không ghi lượng, theo thứ tự trên nhãn: báo cho người dùng, không tính (đặc tả
  /// dong-nhan-khong-ghi-luong).
  final List<UncountedIngredient> uncounted;

  /// Hàng của nhãn mà mỗi dòng trong [ingredients] lấy lượng.
  final Map<EditableIngredient, DsldFact> sources;

  /// Khẩu phần theo thìa hoặc muỗng, không ghi số gam.
  bool get servingNeedsInput => suggestedUnitsPerServing == null;

  const DsldMappedProduct({
    required this.displayName,
    required this.barcode,
    required this.suggestedCountUnit,
    required this.suggestedUnitsPerServing,
    required this.ingredients,
    this.suggestedBoxRemaining,
    this.uncounted = const [],
    this.sources = const {},
  });
}

/// Hàng của DSLD nêu vi chất bằng cách nào, xếp từ rõ tới kém. Hàng kém rõ hơn bên cạnh hàng của chính chất thường là phần
/// hay nguồn của cùng lượng đó (xem [DsldIngredientMapper.mapProduct]).
enum _NamedBy {
  /// Tên của chất, hay tên một dạng mà số vẫn là lượng của chất: "Vitamin C", "Niacinamide", "Beta-Carotene".
  nutrient,

  /// Tên thương mại, trường dạng ghi tên của chất: "PureWay-C" dạng "Vitamin C".
  brand,

  /// Tên một dạng: "Nicotinic Acid", "Folinic Acid".
  formName,

  /// Tên của cả hợp chất: "Ferrous Sulfate", "Choline Bitartrate", tên thương mại mà trường dạng chỉ ghi hợp chất
  /// ("Magtein" dạng "Magnesium L-Threonate"), muối của một dạng ("Calcium Folinate").
  compound,

  /// Hợp chất hay hỗn hợp có chữ của chất mà DSLD không xếp vào vitamin, khoáng: "Calcium HMB".
  other,
}

typedef _MappedRow = ({DsldFact fact, EditableIngredient line, _NamedBy namedBy});

class DsldIngredientMapper {
  DsldIngredientMapper._();

  /// Số, kể cả số thập phân thiếu số 0 đầu như `.46` (cách ghi của DSLD).
  static const _num = r'(?:\d+(?:[.,]\d+)?|[.,]\d+)';
  static final _milligramRe = RegExp(r'^(?:mg|milligrams?)$');
  static final _notServingAmountRe = RegExp(r'\bmakes\b|(?:ml|\bg|grams?)\s*(?:/|per\b)');
  static final _servingNumRe = RegExp('^($_num)');
  static final _spoonRe = RegExp(r'teaspoon|tablespoon|\btsp\b|\btbsp\b|scoop');
  static final _gramsRe = RegExp('(?<![\\d.,])($_num)\\s*(?:g|grams?)(?![a-z])');
  static final _mlRe = RegExp('(?<![\\d.,])($_num)\\s*(?:ml|milliliters?)(?![a-z])');
  static final _gramRangeRe = RegExp('$_num\\s*(?:g|grams?)?\\s*[-–]\\s*$_num\\s*(?:g|grams?)(?![a-z])');
  static final _mlRangeRe = RegExp('$_num\\s*(?:ml)?\\s*[-–]\\s*$_num\\s*(?:ml|milliliters?)(?![a-z])');

  /// Số và chữ đứng đầu một khẩu phần, vd. `2 Vegetarian Capsule(s) [...]` → (2, `vegetarian capsule`).
  static final _leadRe = RegExp('^\\s*($_num)\\s*([^\\[;(]*)');

  /// Chữ đứng đầu chỉ thìa, muỗng, đơn vị thể tích hay khối lượng của Mỹ: khối lượng một khẩu phần chỉ lấy từ phần mô
  /// tả (đúng một số gam hoặc mL, không phải khoảng).
  static const _measureWords = [
    'tsp', 'tbsp', 'teaspoon', 'tablespoon', 'scoop', 'oz', 'ounce', 'cup', 'can', 'bottle', 'dropper', //
  ];

  static const _pillUnits = {CountUnit.tablet, CountUnit.capsule, CountUnit.softgel};

  static DsldMappedProduct mapProduct(DsldProductDetail detail, ReferencePack pack) {
    final brand = detail.brandName.trim();
    final name = detail.productName.trim();
    final displayName = brand.isNotEmpty && !name.toLowerCase().contains(brand.toLowerCase()) ? '$brand $name' : name;

    final table = DsldLabelTable.of(detail);
    final servingInfo = _parseServing(table.serving, detail.supplementForm);
    final lines = <EditableIngredient>[];

    final mapped = {for (final row in table.rows) row: ?_mapFact(row.fact, pack)};
    _mergeNested(mapped, pack);
    // Các hàng ghi lượng của chính chất.
    final amounts = <String, List<_MappedRow>>{};
    for (final m in mapped.values) {
      if (_countedAs(m.line.nutrientId) case final id?
          when _nutrientCategories.contains(_category(m.fact)) && !m.line.compoundNameOnly && _hasAmount(m.line)) {
        (amounts[id] ??= []).add(m);
      }
    }
    var seenFiber = false;
    for (final MapEntry(key: labelRow, value: row) in mapped.entries) {
      final (:fact, :line, namedBy: _) = row;
      // Hàng của chính chất ghi lượng có trong cả khẩu phần (21 CFR 101.36(b)(2)(ii)(B)), kể cả phần nằm trong hỗn hợp
      // (101.36(c)(1)), nên hàng khác mang tên chất đó không cộng thêm: hàng không ghi lượng và tổng của hỗn hợp
      // ("Velositol Amylopectin Chromium Complex 2 g" bên cạnh "Chromium 1000 mcg") thì bỏ như các tiêu đề hỗn hợp khác,
      // hợp chất ("Calcium HMB 1.5 g" bên cạnh "Calcium 330 mg", "Phosphatidylcholine 25 mg" bên cạnh "Choline 41 mg")
      // là chất khác.
      if (amounts[_countedAs(line.nutrientId)] case final own?) {
        if ((_category(fact) == 'blend' || line.labelAmount == null) && own.any(_isStated)) continue;
        if (_totalWith(own, row) case final total?) {
          if (!_hasAmount(line)) continue;
          // Hàng vitamin, khoáng là một dạng hay nguồn của chất: tên đưa vào chỗ dạng. Hàng nhóm khác là chất khác.
          if (_nutrientCategories.contains(_category(fact))) {
            _addForms(total, [row], pack);
            continue;
          }
          _toOtherSubstance(row);
        }
      }
      // Dòng tổng ("Dietary Fiber") và dòng con ("Soluble Fiber"): chỉ giữ dòng chất xơ đầu tiên như bộ đọc nhãn
      // (dòng tổng đứng trước theo 21 CFR 101.9), để không cộng hai lần (rà soát chất lượng 08/12/2026, mục 5).
      if (line.nutrientId == 'fiber') {
        if (seenFiber) continue;
        seenFiber = true;
      }
      if (labelRow.amountsDiffer) line.groupsDiffer = true;
      lines.add(line);
    }
    final uncounted = _takeUncounted(table, mapped, lines, pack);
    _foldFolicAcidIntoFolate(lines);
    _betaCaroteneOfTotal(lines);
    // Mọi nhóm giá trị hằng ngày, không chỉ nhóm người lớn: có nhãn ghi axit folic ở nhóm khác (DSLD 214418).
    _methylFolateFromLabelForm(
      lines,
      folicAcidOnLabel: detail.facts.any((f) => _folicAcidRe.hasMatch('${f.ingredient} ${f.form}'.toLowerCase())),
    );

    return DsldMappedProduct(
      displayName: displayName,
      barcode: detail.barcode,
      suggestedCountUnit: servingInfo.$1,
      suggestedUnitsPerServing: servingInfo.$2,
      suggestedBoxRemaining: boxCountFromNetContents(detail.netQuantity, detail.netUnit, servingInfo.$1),
      ingredients: lines,
      uncounted: uncounted,
      sources: {
        for (final m in mapped.values)
          if (lines.contains(m.line)) m.line: m.fact,
      },
    );
  }

  static final _printedRe = RegExp('^([<>~]?) *($_num)\$');

  /// Chất mà nhãn chỉ ghi % hay "<1 g" (đặc tả dong-nhan-khong-ghi-luong): bỏ các dòng đó khỏi [lines], vì không có lượng
  /// để người dùng nhập theo nhãn. Chất đã có dòng khác thì không báo; mỗi chất báo một lần.
  static List<UncountedIngredient> _takeUncounted(
    DsldLabelTable table,
    Map<DsldLabelRow, _MappedRow> mapped,
    List<EditableIngredient> lines,
    ReferencePack pack,
  ) {
    final found = <String, UncountedIngredient>{};
    for (final row in table.rows) {
      final f = row.fact;
      final isPercent = f.percent.isNotEmpty || f.unit.trim() == '%';
      final less = f.amount.trim().startsWith('<');
      final blank = f.amount.trim().isEmpty && f.unit.trim().isEmpty;
      if (!isPercent && !less && !blank) continue;
      final unit = isPercent ? null : LabelUnitText.parse(f.unit);
      final printed = _printedRe.firstMatch(f.percent.isNotEmpty ? f.percent : f.amount.trim());
      final value = printed == null ? null : _toNumber(printed[2]!);
      // "<2" mà không đọc ra số hay đơn vị: vẫn là dòng cần kiểm.
      if (less && !isPercent && (value == null || unit == null)) continue;
      final own = mapped[row]?.line;
      if (own?.labelAmount != null) continue;
      if (own != null) lines.remove(own);
      if (value == null) continue; // Trống, hay "%" mà không có số: nhãn không cho biết gì.
      final line =
          own ??
          _mapFact(
            DsldFact(
              ingredient: f.ingredient,
              category: f.category,
              amount: printed![2]!,
              unit: '%',
              dvGroup: f.dvGroup,
              form: f.form,
            ),
            pack,
          )?.line;
      final id = line?.nutrientId;
      if (line == null || id == null) continue;
      found[_countedAs(id)!] ??= UncountedIngredient(
        nutrientId: id,
        sign: printed![1]!,
        value: value,
        unit: unit,
        form: line.form,
        labelForm: line.labelForm,
      );
    }
    for (final l in lines) {
      found.remove(_countedAs(l.nutrientId));
    }
    return found.values.toList();
  }

  /// Bảng nhãn ghi lượng này là lượng của chất trong cả khẩu phần. Hàng con nằm trong hỗn hợp thì DSLD không ghi nhóm giá
  /// trị hằng ngày, và có thể chưa đủ: "Vitamin K2 Blend 180 mcg" gồm "Menaquinone-4 90 mcg" và "MenaQ7 90 mcg".
  static bool _isStated(_MappedRow row) => row.fact.dvGroup.trim().isNotEmpty;

  /// Hàng trong [amounts] mà lượng đã gồm hàng [row] cùng chất, nên không cộng thêm; null khi [row] là lượng riêng:
  /// - tên hợp chất: số là khối lượng của cả hợp chất ("Iron 65 mg" rồi "Ferrous Sulfate 325 mg");
  /// - tên dạng, tên thương mại mà hàng của chất ghi là nguồn của nó: "Vitamin C 1000 mg" dạng "PureWay-C", rồi
  ///   "PureWay-C 1111 mg" (322780). Không ghi thì là lượng riêng: "MecobalActive 1000 mcg" và "Vitamin B12 1000 mcg"
  ///   dạng khác (320976);
  /// - hàng con của một hỗn hợp, không có nhóm giá trị hằng ngày: "Vitamin D 25 mcg", rồi "Vitamin D3 1000 IU" trong hỗn
  ///   hợp (301064);
  /// - tên một dạng không có nhóm giá trị hằng ngày riêng: "Niacin 100 mg" rồi "Nicotinic Acid 15 mg";
  /// - chất khác mang tên của chất: "Calcium 330 mg" rồi "Calcium HMB 1.5 g".
  static _MappedRow? _totalWith(List<_MappedRow> amounts, _MappedRow row) {
    final name = _nameKey(row.fact);
    for (final total in amounts) {
      if (identical(total.line, row.line)) continue;
      final clearer = total.namedBy.index < row.namedBy.index;
      if (clearer && row.namedBy == _NamedBy.compound) return total;
      if (!_isStated(total)) continue;
      if (_hasOwnName(total.fact)) {
        if (!_hasOwnName(row.fact) && total.fact.form.toLowerCase().contains(name)) return total;
        if (!_isStated(row) && row.fact.level > 0) return total;
      }
      if (clearer && (row.namedBy == _NamedBy.other || (row.namedBy == _NamedBy.formName && !_isStated(row)))) {
        return total;
      }
    }
    return null;
  }

  static bool _hasAmount(EditableIngredient line) => (line.labelAmount ?? 0) > 0 && line.labelUnit != null;

  /// Hàng [row] có tên vi chất mà không phải lượng của chất đó: ghi như chất khác của nhãn.
  static void _toOtherSubstance(_MappedRow row) => row.line
    ..nutrientId = null
    ..freeName = row.fact.ingredient.trim()
    ..form = NutrientForm.unknown
    ..compoundNameOnly = false
    ..labelForm = _labelForm(row.fact.form);

  /// Hàng con cùng chất là một phần của hàng tổng phía trên, nên cộng cả hai thì chất đó bị tính hai lần (đặc tả
  /// dsld-library, mục 6): mỗi tổng chỉ giữ một bên, tên và dạng của bên kia đưa vào chỗ dạng. Chất xơ theo luật riêng
  /// ([mapProduct]).
  static void _mergeNested(Map<DsldLabelRow, _MappedRow> mapped, ReferencePack pack) {
    // Từ dưới lên: hàng con của hàng con xét trước.
    for (final row in mapped.keys.toList().reversed) {
      final total = mapped[row]!;
      final id = _countedAs(total.line.nutrientId);
      if (id == null || id == 'fiber') continue;
      final nested = [
        for (final MapEntry(key: r, value: m) in mapped.entries)
          if (r.isUnder(row) && _countedAs(m.line.nutrientId) == id) r,
      ];
      if (nested.isEmpty) continue;
      final parts = [for (final r in nested) mapped[r]!];
      final stated = [
        for (final p in parts)
          if (_hasAmount(p.line)) p,
      ];
      if (_partsAreAmount(total, stated, pack)) {
        if (stated.length == 1) _addForms(stated.single, [total], pack);
        _dropFrom(mapped, row);
        continue;
      }
      _addForms(total, parts, pack);
      if (total.line.nutrientId == 'folate' && total.line.labelUnit == LabelUnit.ugDfe) {
        total.line.folicAcidUg = _folicAcidIn(stated, total.line.labelAmount!);
      }
      for (final r in nested) {
        _dropFrom(mapped, r);
      }
    }
  }

  /// Hàng [row] không phải lượng của chính chất: hàng vitamin, khoáng, hỗn hợp thì bỏ, hàng nhóm khác là chất khác.
  static void _dropFrom(Map<DsldLabelRow, _MappedRow> mapped, DsldLabelRow row) {
    final m = mapped[row]!;
    final category = _category(m.fact);
    if (_nutrientCategories.contains(category) || category == 'blend' || !_hasAmount(m.line)) {
      mapped.remove(row);
    } else {
      _toOtherSubstance(m);
    }
  }

  /// Lượng của chất nằm ở các hàng con [parts] (đều ghi lượng), không phải ở hàng tổng [total].
  static bool _partsAreAmount(_MappedRow total, List<_MappedRow> parts, ReferencePack pack) {
    if (parts.isEmpty) return false;
    if (!_hasAmount(total.line)) return true;
    if (_splitVitaminA(total.line, parts, pack)) return true;
    // Các đơn vị này chỉ dùng cho lượng của chính chất, không dùng cho khối lượng hợp chất.
    if (_activityUnits.contains(total.line.labelUnit)) return false;
    final addUp = _addUp(total.line, parts, pack);
    // "Folate 680 mcg" (thiếu chữ DFE) gồm "Folic Acid 400 mcg": hàng con nói rõ là axit folic.
    if (total.line.nutrientId == 'folate' && parts.every((p) => p.line.nutrientId == 'folicAcid')) return addUp;
    // "Magnesium 2000 mg" dạng "Magnesium Orotate" gồm "Magnesium 126 mg": tổng là khối lượng hợp chất.
    if (parts.length == 1 &&
        _isPlain(parts.single.fact) &&
        !_isPlain(total.fact) &&
        (total.line.isCompound || !_cover(total.line, parts, pack))) {
      return true;
    }
    // "Vitamin K2 Blend 180 mcg" gồm "Menaquinone-4 90 mcg" và "MenaQ7 90 mcg".
    if (addUp) return false;
    // Nhãn ghi % giá trị hằng ngày cạnh lượng của chất: ở hàng con (299037: "Magnesium 1000 mg" gồm "Magtein 72 mg 17%").
    if (!_isStated(total) && parts.any(_isStated)) return true;
    // Hàng con ghi tên của chính chất, hàng tổng ghi tên hợp chất.
    return parts.any((p) => p.namedBy.index < total.namedBy.index);
  }

  static const _activityUnits = {LabelUnit.iu, LabelUnit.ugDfe, LabelUnit.ugRae, LabelUnit.mgNe};

  /// Hàng chỉ ghi tên của chính chất, không ghi dạng.
  static bool _isPlain(DsldFact f) => f.form.trim().isEmpty && _hasOwnName(f);

  /// Tên hàng là tên của chính chất, không phải tên một dạng, hợp chất hay tên thương mại.
  static bool _hasOwnName(DsldFact f) => _ownNameRe.hasMatch(f.ingredient.trim().replaceFirst(_elementalRe, ''));

  static final _elementalRe = RegExp(r'^(?:elemental|trivalent) ', caseSensitive: false);

  /// Các hàng con [parts] cộng lại bằng đúng hàng tổng, sai không quá 5% vì nhãn làm tròn.
  static bool _addUp(EditableIngredient total, List<_MappedRow> parts, ReferencePack pack) =>
      _shares(total, parts, pack).any((s) => (s - 1).abs() <= 0.05);

  /// Các hàng con [parts] cộng lại ít nhất bằng hàng tổng.
  static bool _cover(EditableIngredient total, List<_MappedRow> parts, ReferencePack pack) =>
      _shares(total, parts, pack).any((s) => s >= 0.95);

  /// Các hàng con [parts] bằng mấy phần hàng tổng: theo con số trên nhãn, và theo đơn vị chuẩn của chất (tổng 133 mg
  /// vitamin E mà hàng con ghi 200 IU).
  static List<double> _shares(EditableIngredient total, List<_MappedRow> parts, ReferencePack pack) => [
    for (final amount in [_labelMass, (EditableIngredient l) => _standardAmount(l, pack)])
      if (amount(total) case final whole when whole > 0)
        [for (final p in parts) amount(p.line)].fold(0.0, (sum, a) => sum + a) / whole,
  ];

  /// Lượng ghi theo khối lượng, đổi ra µg; 0 khi ghi theo IU.
  static double _labelMass(EditableIngredient l) =>
      l.labelAmount! *
      switch (l.labelUnit!) {
        LabelUnit.g => 1000000,
        LabelUnit.mg || LabelUnit.mgNe => 1000,
        LabelUnit.ug || LabelUnit.ugRae || LabelUnit.ugDfe => 1,
        LabelUnit.iu => 0,
      };

  static double _standardAmount(EditableIngredient l, ReferencePack pack) {
    try {
      final converted = SupplementIngredientHelper.convertLine(
        pack,
        nutrientId: l.nutrientId,
        form: l.form,
        amount: l.labelAmount!,
        unit: l.labelUnit!,
        isCompound: l.isCompound,
      );
      return converted.amounts[_countedAs(l.nutrientId)] ?? 0;
    } on ArgumentError {
      return 0;
    }
  }

  /// "Vitamin A 5000 IU" gồm "Beta-Carotene 2500 IU" và "Vitamin A Palmitate 2500 IU": giữ hai hàng con, vì chỉ retinol
  /// tính vào giới hạn an toàn.
  static bool _splitVitaminA(EditableIngredient total, List<_MappedRow> parts, ReferencePack pack) {
    if (total.nutrientId != 'vitA' || total.form != NutrientForm.unknown || parts.length < 2) return false;
    const carotene = {NutrientForm.betaCarotene, NutrientForm.betaCaroteneMass};
    if (!parts.any((p) => carotene.contains(p.line.form))) return false;
    if (!_addUp(total, parts, pack)) return false;
    for (final p in parts) {
      // µg cộng đúng bằng tổng thì là µg vitamin A, không phải khối lượng beta-caroten.
      if (p.line.form == NutrientForm.betaCaroteneMass) p.line.form = NutrientForm.betaCarotene;
      if (p.line.form == NutrientForm.unknown && _retinolEsterRe.hasMatch(p.fact.ingredient)) {
        p.line.form = NutrientForm.retinol;
      }
    }
    return true;
  }

  static final _retinolEsterRe = RegExp('palmitate|acetate', caseSensitive: false);

  /// Lượng axit folic (µg) của các hàng con dưới hàng folate [dfe] µg DFE; null khi không có. Số ghi theo mg mà không
  /// nằm vừa trong tổng ("Folate 400 mcg DFE" gồm "Folic Acid 240 mg") là gõ nhầm đơn vị.
  static double? _folicAcidIn(List<_MappedRow> parts, double dfe) {
    var ug = 0.0;
    for (final p in parts) {
      if (p.line.nutrientId != 'folicAcid') continue;
      final amount = _labelMass(p.line);
      if (p.line.labelUnit == LabelUnit.ug || amount * 1.7 <= dfe * 1.05) ug += amount;
    }
    return ug > 0 ? ug : null;
  }

  /// Thêm tên và dạng của các hàng [others], cùng lượng với hàng [kept], vào chỗ dạng: "Folate" dạng
  /// "(6S)-5-Methyltetrahydrofolate". Chúng chỉ là một phần của lượng đó thì cách tính vẫn theo dạng cũ.
  static void _addForms(_MappedRow kept, List<_MappedRow> others, ReferencePack pack) {
    final line = kept.line;
    final texts = [?line.labelForm];
    for (final o in others) {
      if (_category(o.fact) == 'blend') continue;
      for (final text in [o.fact.ingredient.trim(), ...o.fact.form.split(', ')]) {
        if (text.isEmpty || (_ownNameRe.hasMatch(text) && !_ownNameWithFormRe.hasMatch(text))) continue;
        if (!texts.any((t) => t.toLowerCase().contains(text.toLowerCase()))) texts.add(text);
      }
    }
    final label = texts.join(', ');
    line.labelForm = _labelForm(label);
    if (line.form != NutrientForm.unknown) return;
    line.form = _formOf(kept.fact, line, label: label);
    final stated = [
      for (final o in others)
        if (_hasAmount(o.line)) o,
    ];
    if (stated.isNotEmpty && _hasAmount(line) && !_cover(line, stated, pack)) line.form = NutrientForm.unknown;
  }

  /// DSLD ghi tổng folate theo µg DFE rồi một dòng con axit folic (µg) là phần của tổng đó, vd. nhãn 77038 "Folate
  /// 1360 mcg DFE" và "Folic Acid 800 mcg" (rà soát an toàn dinh dưỡng 11/12/2026, mục 1). Giữ hai dòng thì folate bị
  /// tính hai lần (2.720 µg DFE, 1.600 µg axit folic). Như bộ đọc nhãn ảnh: bỏ dòng axit folic khi tổng DFE đủ chứa nó
  /// (1 µg axit folic = 1,7 µg DFE, chừa 5% cho làm tròn) và ghi lượng axit folic vào dòng folate.
  static void _foldFolicAcidIntoFolate(List<EditableIngredient> lines) {
    final folate = lines
        .where(
          (l) =>
              l.nutrientId == 'folate' &&
              l.labelUnit == LabelUnit.ugDfe &&
              l.form == NutrientForm.unknown &&
              (l.labelAmount ?? 0) > 0,
        )
        .firstOrNull;
    if (folate == null) return;
    final dfe = folate.labelAmount!;
    for (final l in [...lines]) {
      if (l.nutrientId != 'folicAcid') continue;
      final ug = switch (l.labelUnit) {
        LabelUnit.ug => l.labelAmount,
        LabelUnit.mg => l.labelAmount == null ? null : l.labelAmount! * 1000,
        _ => null,
      };
      if (ug == null || ug * 1.7 > dfe * 1.05) continue;
      lines.remove(l);
      if ((folate.folicAcidUg ?? 0) < ug) folate.folicAcidUg = ug;
    }
  }

  /// Như bộ đọc nhãn: dòng beta-caroten ghi µg nằm trong tổng vitamin A của dòng khác thì con số là µg vitamin A
  /// ([SupplementLabelParser.betaCaroteneWithinTotal]).
  static void _betaCaroteneOfTotal(List<EditableIngredient> lines) {
    final vitaminA = [
      for (final l in lines)
        if (l.nutrientId == 'vitA') (line: l, form: l.form, amount: l.labelAmount, unit: l.labelUnit),
    ];
    for (final l in vitaminA) {
      final ug = l.amount;
      if (l.form != NutrientForm.betaCaroteneMass || l.unit != LabelUnit.ug || ug == null) continue;
      final others = [
        for (final o in vitaminA)
          if (!identical(o.line, l.line)) (form: o.form, amount: o.amount, unit: o.unit),
      ];
      if (SupplementLabelParser.betaCaroteneWithinTotal(ug, others)) l.line.form = NutrientForm.betaCarotene;
    }
  }

  /// DSLD ghi "Folate 680 mcg DFE" và dạng ở trường riêng ("L-5-Methyltetrahydrofolate, Calcium Salt"): tên dòng không
  /// nói dạng nên bộ đọc nhãn để chưa rõ. Trường dạng nói methylfolate, không kèm axit folic, và nhãn không nhắc axit
  /// folic ở đâu ([folicAcidOnLabel]) thì không tính vào giới hạn axit folic, như dòng ghi dạng trong tên (chủ dự án duyệt 11/12/2026;
  /// 893 sản phẩm DSLD, thử trên S24 23/12/2026). Ghi theo khối lượng vẫn chưa rõ, giới hạn tính thận trọng.
  static void _methylFolateFromLabelForm(List<EditableIngredient> lines, {required bool folicAcidOnLabel}) {
    if (folicAcidOnLabel || lines.any((l) => l.nutrientId == 'folicAcid')) return;
    for (final l in lines) {
      final labelForm = l.labelForm;
      if (l.nutrientId == 'folate' &&
          l.labelUnit == LabelUnit.ugDfe &&
          l.form == NutrientForm.unknown &&
          l.folicAcidUg == null &&
          labelForm != null &&
          SupplementLabelParser.isMethylFolateOnly(labelForm)) {
        l.form = NutrientForm.naturalFolate;
      }
    }
  }

  /// "Folic acid" (không khớp "Quatrefolic", tên thương mại của 5-MTHF).
  static final _folicAcidRe = RegExp(r'\bfolic\s+acid\b');

  static String _nameKey(DsldFact f) => f.ingredient.trim().toLowerCase();

  static double? _toNumber(String raw) {
    final v = double.tryParse(raw.replaceAll(',', '.'));
    return (v != null && v.isFinite && v > 0) ? v : null;
  }

  /// Số viên của một hộp mới từ số lượng tịnh [quantity] [unit] của nhãn, khi đơn vị là viên (viên nén, viên nang, viên
  /// nang mềm) và đơn vị đếm gợi ý [countUnit] cũng là viên, hoặc khi hai đơn vị trùng (gói). Đơn vị đo (mL, g, oz, lb)
  /// hay chữ lạ thì null: để người dùng nhập.
  static double? boxCountFromNetContents(double? quantity, String? unit, CountUnit countUnit) {
    if (quantity == null || quantity <= 0 || unit == null) return null;
    final u = _leadUnit(unit.toLowerCase());
    if (u == null || u == CountUnit.g || u == CountUnit.ml || u == CountUnit.drop) return null;
    if (u == countUnit || (_pillUnits.contains(u) && _pillUnits.contains(countUnit))) return quantity;
    return null;
  }

  /// Đơn vị đếm theo chữ đứng đầu khẩu phần; null khi chữ đó không phải đơn vị đếm (thìa, ounce, `mg`, chữ lạ).
  static CountUnit? _leadUnit(String word) {
    final w = word.trim();
    if (w.isEmpty) return null;
    if (w.contains('softgel') || w.contains('soft gel') || w.contains('soft-gel') || w.contains('softsule')) {
      return CountUnit.softgel;
    }
    if (_measureWords.any((m) => RegExp('\\b$m').hasMatch(w))) return null;
    if (RegExp(r'tablet|caplet|gumm|lozenge|\bpill|wafer|chew').hasMatch(w)) return CountUnit.tablet;
    if (w.contains('cap')) return CountUnit.capsule;
    if (RegExp(r'packet|sachet|\bpack\b|stick').hasMatch(w)) return CountUnit.sachet;
    if (RegExp(r'^(?:g|grams?|gram)$').hasMatch(w)) return CountUnit.g;
    if (RegExp(r'^(?:ml|cc|milliliters?)$').hasMatch(w)) return CountUnit.ml;
    if (RegExp(r'^drops?$').hasMatch(w)) return CountUnit.drop;
    return null;
  }

  /// Tách các khẩu phần ghi cách nhau bằng `;` (không tách bên trong ngoặc), vd. `1 Capsule(s); 2 Capsule(s)`.
  static List<String> _servingParts(String lower) {
    final parts = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      if (ch == '[' || ch == '(') depth++;
      if ((ch == ']' || ch == ')') && depth > 0) depth--;
      if (ch == ';' && depth == 0) {
        parts.add(lower.substring(start, i).trim());
        start = i + 1;
      }
    }
    parts.add(lower.substring(start).trim());
    return [
      for (final p in parts)
        if (p.isNotEmpty) p,
    ];
  }

  /// Khẩu phần gợi ý từ `serving_size` của DSLD (đặc tả audit-fixes-2026-12, A6). Số đứng đầu mỗi phần là khẩu phần;
  /// chữ đứng đầu là đơn vị. Chỉ điền khi xác định được đúng một lượng cho một khẩu phần; không thì để người dùng nhập
  /// (lượng sai làm trừ kho sai).
  static (CountUnit, double?) _parseServing(String servingSize, String supplementForm) {
    final lower = servingSize.toLowerCase().trim();
    final fallbackUnit = _keywordUnit(lower, supplementForm.toLowerCase());
    final leads = <(CountUnit, double)>{};
    var measureLead = false;
    for (final part in _servingParts(lower)) {
      // Phần đứng đầu là thìa, muỗng, ounce mà ghi khoảng gam hay mL (vd. `0.25 tsp [1.25-2.5 g]; 2.5 g`): không biết
      // một khẩu phần là bao nhiêu, kể cả khi phần khác ghi một số.
      if (_measureLead(part)) {
        if (_gramRangeRe.hasMatch(part)) return (CountUnit.g, null);
        if (_mlRangeRe.hasMatch(part)) return (CountUnit.ml, null);
      }
      final m = _leadRe.firstMatch(part);
      if (m == null) continue;
      final amount = _toNumber(m.group(1)!);
      final word = m.group(2)!.trim();
      if (amount == null) continue;
      if (_milligramRe.hasMatch(word)) {
        leads.add((CountUnit.g, amount / 1000));
        continue;
      }
      final unit = _leadUnit(word);
      if (unit != null) {
        leads.add((unit, amount));
      } else if (_isMeasureWord(word)) {
        measureLead = true;
        // Thìa, muỗng, ounce: khối lượng hay thể tích ghi trong chính phần này là một cách ghi của khẩu phần.
        final grams = _singleAmount(part, _gramsRe, _gramRangeRe);
        final ml = grams == null ? _singleAmount(part, _mlRe, _mlRangeRe) : null;
        if (grams != null) leads.add((CountUnit.g, grams));
        if (ml != null) leads.add((CountUnit.ml, ml));
      }
    }
    if (leads.length == 1) {
      final (unit, amount) = leads.single;
      // Viên nén, viên nang, viên nang mềm: giữ loại viên theo dạng bào chế (vd. dạng "Softgel" ghi "1 Capsule(s)").
      if (_pillUnits.contains(unit) && _pillUnits.contains(fallbackUnit)) return (fallbackUnit, amount);
      return (unit, amount);
    }
    if (leads.length > 1) return (leads.first.$1, null);
    // Bột, nước mà số đứng đầu không phải gam hay mL: số đó đếm lần xịt, lần bơm, lọ (`8 Spray(s)`). Chỉ lấy lượng ghi
    // kèm khi là lượng của cả khẩu phần, không phải của một lần xịt (`.16 mL/spray`) hay của ấm trà pha ra.
    final counted = fallbackUnit == CountUnit.g || fallbackUnit == CountUnit.ml;
    if (counted && !measureLead && (_servingParts(lower).length > 1 || _notServingAmountRe.hasMatch(lower))) {
      return (fallbackUnit, null);
    }
    if (measureLead || counted || _spoonRe.hasMatch(lower)) {
      final grams = _singleAmount(lower, _gramsRe, _gramRangeRe);
      if (grams != null) return (CountUnit.g, grams);
      final ml = _singleAmount(lower, _mlRe, _mlRangeRe);
      if (ml != null) return (CountUnit.ml, ml);
      return (fallbackUnit, null);
    }
    final m = _servingNumRe.firstMatch(lower);
    return (fallbackUnit, (m == null ? null : _toNumber(m.group(1)!)) ?? 1.0);
  }

  static bool _isMeasureWord(String word) => _measureWords.any((w) => RegExp('\\b$w').hasMatch(word));

  /// Phần khẩu phần đứng đầu là thìa, muỗng hay ounce (không phải đơn vị đếm, gam, mL).
  static bool _measureLead(String part) {
    final m = _leadRe.firstMatch(part);
    return m != null && _isMeasureWord(m.group(2)!.trim());
  }

  /// Lượng duy nhất theo [re] trong chuỗi; null khi không có, có nhiều số khác nhau, hoặc có khoảng (vd. `6-18 g`).
  static double? _singleAmount(String lower, RegExp re, RegExp rangeRe) {
    if (rangeRe.hasMatch(lower)) return null;
    final values = {for (final m in re.allMatches(lower)) ?_toNumber(m.group(1)!)};
    return values.length == 1 ? values.single : null;
  }

  /// Đơn vị theo từ khóa ở bất kỳ đâu trong khẩu phần và dạng bào chế; chỉ dùng khi chữ đứng đầu không cho biết.
  static CountUnit _keywordUnit(String lower, String form) {
    final text = '$lower $form';
    if (text.contains('softgel')) return CountUnit.softgel;
    if (text.contains('capsule') || text.contains('veggie cap')) return CountUnit.capsule;
    if (text.contains('packet') || text.contains('sachet')) return CountUnit.sachet;
    if (text.contains('gram') || text.contains('powder') || text.contains('scoop')) return CountUnit.g;
    if (text.contains('ml') || text.contains('liquid')) return CountUnit.ml;
    if (text.contains('drop')) return CountUnit.drop;
    return CountUnit.tablet;
  }

  static String _category(DsldFact f) => f.category.trim().toLowerCase();

  /// Axit folic và folate là một chất khi xét nhãn đã ghi riêng lượng của chất đó chưa.
  static String? _countedAs(String? nutrientId) => nutrientId == 'folicAcid' ? 'folate' : nutrientId;

  /// Nhóm mà NIH DSLD xếp hàng của chính vi chất. Hàng nhóm khác là chất khác, hợp chất hay hỗn hợp có tên vi chất.
  static const _nutrientCategories = {'vitamin', 'mineral', 'fiber', 'sugar'};

  /// Dòng xác nhận của hàng [f]. [brands]: xét cả tên thương mại ([_mapBrand]).
  static _MappedRow? _mapFact(DsldFact f, ReferencePack pack, {bool brands = true}) {
    final ing = f.ingredient.trim();
    if (ing.isEmpty) return null;
    final cat = _category(f);
    // Bỏ qua dòng tiêu đề nhóm / calo / đường tổng nếu không phải vi chất cần theo dõi,
    // nhưng giữ vitamin, mineral, hoặc các chất có số lượng rõ ràng.
    // `%` là phần trăm giá trị hằng ngày, không phải lượng: bỏ cả lượng và đơn vị.
    final isPercent = f.unit.trim() == '%';
    final rawAmount = double.tryParse(f.amount.trim().replaceAll(',', '.'));
    final amount = (!isPercent && rawAmount != null && rawAmount.isFinite && rawAmount >= 0) ? rawAmount : null;
    // Đơn vị lạ để trống cho người dùng chọn theo nhãn, không lấy đơn vị chuẩn của chất.
    var unit = isPercent ? null : LabelUnitText.parse(f.unit);

    // Tận dụng SupplementLabelParser để ánh xạ tên chất + dạng. DSLD ghi `;` thay dấu phẩy trong tên ("Chondroitin
    // Sulfate; Sodium", "Vitamin E; Natural"): bộ đọc nhãn tách hàng ở đó, nên bỏ đi. Ở tên hỗn hợp thì `;` ngăn các
    // chất, không phải một tên.
    // "Vitamin H" là biotin (NIH DSLD xếp vậy, xem 26/12/2026). Chỉ nhận ở chữ gõ sẵn: trên ảnh, đó là "Vitamin K" đọc sai.
    final name = (cat == 'blend' ? ing : ing.replaceAll(';', ' ')).replaceFirst(_vitaminHRe, 'Biotin');
    var fakeLine = '$name ${f.amount} ${f.unit}'.trim();
    var p = SupplementLabelParser.parseLines([fakeLine]).firstOrNull;
    // DSLD ghi nhầm đơn vị DFE cho chất khác (vd. 228111 "Vitamin D 50 mcg DFE", 36 sản phẩm): chữ "DFE" làm bộ đọc
    // nhãn xếp dòng thành folate, vitamin D mất khỏi giới hạn. Tên dòng là chất khác thì theo tên, đơn vị để trống cho
    // người dùng chọn theo nhãn (thử trên S24 23/12/2026).
    if (p?.nutrientId == 'folate' && unit == LabelUnit.ugDfe) {
      final withoutUnit = '$name ${f.amount}';
      final byName = SupplementLabelParser.parseLines([withoutUnit]).firstOrNull;
      if (byName != null && byName.nutrientId != null && _countedAs(byName.nutrientId) != 'folate') {
        fakeLine = withoutUnit;
        p = byName;
        unit = null;
      }
    }
    // Hàng mà DSLD không xếp vào vitamin, khoáng thì tên phải đúng chữ: "Calcium" gõ sai vẫn nhận ở nhóm khoáng, còn cây
    // thuốc có tên gần giống thì là chất khác.
    final ofNutrientCategory = _nutrientCategories.contains(cat);
    if (p?.nutrientId case final id? when !ofNutrientCategory && !SupplementLabelParser.namesExactly(fakeLine, id)) {
      p = null;
    }
    final nutrientId =
        (p != null && p.nutrientId != null && (pack.nutrients.containsKey(p.nutrientId) || isAddedSugar(p.nutrientId)))
        ? p.nutrientId
        : null;

    if (nutrientId == null && (cat == 'blend' || amount == null || unit == null)) {
      return null;
    }
    if (nutrientId == null && brands && unit != LabelUnit.g) {
      if (_mapBrand(f, pack) case final row?) return row;
    }

    // Tên dòng là tên hợp chất ("Magnesium Oxide 500 mg") thì như nhãn đọc từ ảnh: dòng cần kiểm, và tên đó hiện ở chỗ
    // dạng trên nhãn; trường dạng của DSLD khi ấy thường trống hay chỉ là tên chất ("Zinc") (kiểm toán 24/12/2026, D04).
    final compoundNameOnly = p != null && p.compoundNameOnly;
    // Hàng nhóm khác có tên chất cũng cần kiểm và hiện tên trên nhãn, vì lượng có thể là của cả hợp chất hay hỗn hợp
    // ("Phosphatidylcholine", "EFA Fiber Blend"). Hợp chất có tỷ lệ trong gói thì đã tính theo tỷ lệ.
    final partOfOther =
        nutrientId != null &&
        !ofNutrientCategory &&
        p!.compoundKind == CompoundKind.elemental &&
        (compoundNameOnly ||
            (cat == 'blend' && nutrientId == 'fiber') ||
            !SupplementLabelParser.isOnlyNutrientName(ing, nutrientId));
    final formName = nutrientId != null && SupplementLabelParser.isFormName(name, nutrientId);
    // Hàng "Beta-Carotene": tên dòng cũng là dạng của vitamin A.
    final nameIsForm =
        compoundNameOnly || p?.form == NutrientForm.betaCarotene || p?.form == NutrientForm.betaCaroteneMass;
    final line = EditableIngredient(
      nutrientId: nutrientId,
      freeName: nutrientId == null ? ing : null,
      form: p?.form ?? NutrientForm.unknown,
      labelAmount: amount,
      labelUnit: unit,
      isCompound: p != null && p.compoundKind != CompoundKind.elemental,
      origin: IngredientOrigin.barcode,
      confirmed: false,
      compoundNameOnly: compoundNameOnly || partOfOther,
      labelForm: partOfOther && !compoundNameOnly
          ? _labelForm(ing)
          : (nameIsForm ? p?.labelForm : null) ??
                (formName || _vitaminHRe.hasMatch(ing) ? _nameAndForm(ing, f.form) : _labelForm(f.form)),
    );
    line.form = _formOf(f, line, label: f.form.trim());
    // "Calcium Folinate" ở nhóm khoáng: muối canxi của một dạng folate.
    final saltOfForm = formName && ofNutrientCategory && pack.nutrients[nutrientId]?.group != cat;
    // "Choline Bitartrate", "VitaCholine": muối của choline.
    final salt = nutrientId == 'choline' && !_hasOwnName(f);
    return (
      fact: f,
      line: line,
      namedBy: partOfOther
          ? _NamedBy.other
          : saltOfForm || salt || compoundNameOnly || line.isCompound
          ? _NamedBy.compound
          : formName
          ? _NamedBy.formName
          : _NamedBy.nutrient,
    );
  }

  static final _vitaminHRe = RegExp(r'^vitamin h\b', caseSensitive: false);

  /// Tên mà luật nhãn Mỹ dùng cho chính vi chất ở cột tên (21 CFR 101.9(c)(8)(iv), 101.36(b)(2)(i)).
  static final _ownNameRe = RegExp(
    r'^(?:vitamin (?:[a-e]|k|b-?\d{1,2}|d-?[23]|k-?[12])|thiamine?|riboflavin|niacin|folate|folic acid|biotin|'
    'pantothenic acid|choline|calcium|iron|magnesium|zinc|selenium|copper|iodine|phosphorus|potassium|manganese|'
    r'molybdenum|chromium|sodium|chloride|fluoride|iodide|boron|nickel|vanadium)$',
    caseSensitive: false,
  );

  /// Tên của chính chất mà cũng nói dạng, nên giữ ở chữ dạng hiện cho người dùng.
  static final _ownNameWithFormRe = RegExp(r'^(?:vitamin (?:d-?[23]|k-?[12])|folic acid)$', caseSensitive: false);

  /// Hàng vitamin hay khoáng mà bộ đọc không biết tên (tên thương mại, tên lạ), nhưng trường dạng của DSLD ghi rõ là chất
  /// gì. Nhãn in "Vitamin C (as PureWay-C) 250 mg" thì DSLD ghi hàng "PureWay-C 250 mg" dạng "Vitamin C": đọc như hàng
  /// "Vitamin C" và hiện tên thương mại ở chỗ dạng. Null khi không chắc:
  /// - hàng không có nhóm giá trị hằng ngày: thường là khối lượng nguyên liệu;
  /// - các dạng nêu từ hai chất ("Calcium, Phosphorus"), hay chất của nhóm khác (hàng khoáng "Cobalt" dạng "Vitamin B12");
  /// - trường dạng không có tên của chính chất mà còn thành phần lạ, hay tên hàng là nửa kia của hợp chất ("Sulfur" dạng
  ///   "Magnesium Sulfate").
  static _MappedRow? _mapBrand(DsldFact f, ReferencePack pack) {
    final category = _category(f);
    if ((category != 'vitamin' && category != 'mineral') || f.dvGroup.trim().isEmpty) return null;
    if (_knownOtherRe.hasMatch(f.ingredient)) return null;
    final parts = [
      for (final p in f.form.split(','))
        if (p.trim().isNotEmpty) p.trim(),
    ];
    final ids = [for (final p in parts) SupplementLabelParser.nutrientNamed(p)];
    final nutrientId = ids.nonNulls.toSet().singleOrNull;
    if (nutrientId == null || pack.nutrients[nutrientId]?.group != category) return null;
    final own = parts.where(_ownNameRe.hasMatch).firstOrNull;
    if (own == null && (ids.contains(null) || parts.any((p) => _otherHalf(f.ingredient, p)))) return null;
    final readAs = own ?? parts.first;
    final row = _mapFact(
      DsldFact(
        ingredient: readAs,
        category: f.category,
        amount: f.amount,
        unit: f.unit,
        dvGroup: f.dvGroup,
        form: parts.where((p) => p != readAs).join(', '),
      ),
      pack,
      brands: false,
    );
    if (row == null || _countedAs(row.line.nutrientId) != _countedAs(nutrientId)) return null;
    row.line.labelForm = _nameAndForm(
      f.ingredient.trim(),
      parts.where((p) => !_ownNameRe.hasMatch(p) || _ownNameWithFormRe.hasMatch(p)).join(', '),
    );
    return (fact: f, line: row.line, namedBy: own != null ? _NamedBy.brand : _NamedBy.compound);
  }

  /// Tên đã nói rõ là chất khác, không phải tên thương mại.
  static final _knownOtherRe = RegExp('tocopher|tocotrien|nicotinamid|niacinamid', caseSensitive: false);

  /// [name] là phần còn lại của hợp chất [compound]: "Sulfur" của "Magnesium Sulfate", "Silicon" của "Calcium Silicate".
  static bool _otherHalf(String name, String compound) {
    final stem = RegExp('[a-z]{4}').firstMatch(name.toLowerCase())?[0];
    return stem != null && compound.toLowerCase().split(RegExp('[^a-z]+')).skip(1).any((w) => w.contains(stem));
  }

  /// Tên trên nhãn [name] kèm dạng [form] của DSLD: "Coenzyme B12, Dibencozide"; dạng đã có tên đó thì chỉ ghi dạng.
  static String? _nameAndForm(String name, String form) =>
      _labelForm(form.toLowerCase().contains(name.toLowerCase()) ? form : [name, if (form.isNotEmpty) form].join(', '));

  /// Chất mà app dùng dạng: vitamin A, E, folate (phần vào giới hạn an toàn, hệ số đổi IU và DFE), canxi (lời nhắc uống
  /// canxi carbonat cùng bữa), sắt (tên dạng ở nguồn của chất). Chất khác thì dạng chỉ là chữ để xem. Tên dòng phải là
  /// tên chất: "Quatrefolic" không phải axit folic dù trường dạng ghi vậy (đặc tả dsld-library, mục 5).
  static final _formMatters = {
    'vitA': RegExp(r'\bvitamin a\b', caseSensitive: false),
    'vitE': RegExp(r'\bvitamin e\b', caseSensitive: false),
    'folate': RegExp(r'\b(?:folate|vitamin b-?9|folacin)\b', caseSensitive: false),
    'calcium': RegExp(r'\bcalcium\b', caseSensitive: false),
    'iron': RegExp(r'\biron\b', caseSensitive: false),
  };

  /// Dạng để tính của dòng [line], đọc từ hàng [f], mà nhãn ghi dạng [label]. DSLD ghi dạng ở trường riêng, nên đọc lại
  /// cả dòng như nhãn in, vd. "Vitamin A (as Beta-Carotene) 7500 mcg RAE", bằng chính bộ đọc nhãn: cùng một nhãn thì mã
  /// vạch và ảnh cho cùng dạng (kiểm toán 24/12/2026, D02). Chỉ lấy dạng, và chỉ khi dòng vẫn đọc ra đúng chất, lượng,
  /// đơn vị; không thì dạng chưa rõ, tính giới hạn thận trọng.
  static String _formOf(DsldFact f, EditableIngredient line, {required String label}) {
    final name = f.ingredient.trim();
    if (line.form != NutrientForm.unknown || label.isEmpty) return line.form;
    if (!(_formMatters[line.nutrientId]?.hasMatch(name) ?? false)) return line.form;
    final form = SupplementLabelParser.parseLines(['$name (as $label) ${f.amount} ${f.unit}'])
        .where(
          (l) =>
              _countedAs(l.nutrientId) == _countedAs(line.nutrientId) &&
              l.amount == line.labelAmount &&
              l.unit == line.labelUnit &&
              (l.compoundKind != CompoundKind.elemental) == line.isCompound,
        )
        .firstOrNull
        ?.form;
    // Methylfolate còn phải xét cả nhãn, xem [_methylFolateFromLabelForm].
    return form == null || form == NutrientForm.naturalFolate ? NutrientForm.unknown : form;
  }

  /// Dạng trên nhãn từ DSLD, đúng chữ để xem; rỗng thì null, dài quá thì cắt như ô "Dạng trên nhãn".
  static String? _labelForm(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    return t.length > labelFormMaxLength ? t.substring(0, labelFormMaxLength).trimRight() : t;
  }
}
